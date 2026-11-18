#!/usr/bin/env python3
"""The offline before/after check for code that builds geometry: builds every root the live snapshot sums cover on
build_mock_test's mock of the Roblox API, and prints per root what Snapshot says of it.

Roots, in build order, in one luau run:
  Building   Build.building (the mock's own build), rows without model rows, as studio/snapshots/building.sums
  Slice      Build.slice into an unparented Folder, rows without model rows, as studio/snapshots/vertical-slice.sums
  Context    Context.build (skyline, own tower, taxis) into a Folder, model rows, as studio/snapshots/context.sums
  District   District.build (with Shophouse, Shops, Traffic, DistrictSound) into a Folder, model rows
  GroundHall Build.GroundHall.build (the G elevator hall in GUST's ground hall), model rows in its frame
             (Kit.GroundHall), with a Model's PivotTo moving its parts as in Roblox; a tree without the module builds
             none (an older ref)
Per root it prints the last line of Snapshot.take (the whole snapshot's count and checksum), Snapshot.rows (the shape
of the .sums files) and a digest line. Snapshot's lines carry only parts, lights and audio, without names or
hierarchy; the digest covers what they leave out: one line per descendant with its path below the root, its class,
every property the mock records (Parent aside), its attributes, its tags and whether a script has a source (not the
source itself, so a migrated script template is no DIFF), the lines sorted and hashed with SHA-1. The digest is
stricter than behaviour: a constructor that starts or stops setting a property to its default is a digest-only DIFF.

With --ref <gitref> it also builds the same roots from that ref's sources (git archive of studio/ into a temporary
folder; the mock and this harness stay the working tree's), prints SAME or DIFF per root, the first differing Snapshot
and digest lines of each DIFF ("-" only in the ref, "+" only in the working tree), and exits nonzero on any DIFF.
The last line is "DONE <n> same, <m> diff" (or "DONE built <n> roots" without --ref). Run it from the repo root, in
the background with a log; usage: mock_snapshot.py [--ref GITREF].
"""
import argparse
import hashlib
import os
import subprocess
import sys
import tarfile
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(HERE, "tests"))
import build_mock_test as bmt  # noqa: E402

TEMPLATE = ".client.luau"
LUAU_FLAGS = ["-O2"]  # the district is about a hundred thousand parts
SHOW_LINES = 20  # differing lines printed per section of a DIFF root

ROOT_MARK = "=== ROOT "
TAKE_MARK = "--- TAKE"
ROWS_MARK = "--- ROWS"
LINES_MARK = "--- LINES"
DIGEST_MARK = "--- DIGEST"
END_MARK = "--- END"

# The harness build_mock_test.luau hands the mock to once Build.building is built (its EXTRA argument): ctx is the
# mock's context table, SRC a chunk returning { sources = { [module] = source }, templates = { name } } for
# ServerStorage.DalbitContext, laid out as district_counts.luau lays it out.
HARNESS = r"""
local ctx, SRC = ...
local env, m, req = ctx.env, ctx.methods, ctx.requireModule
local args = assert(loadstring(SRC))()
local new = env.Instance.new

-- A fresh tree as Studio's ServerStorage holds it, DalbitBuild beside DalbitContext: Kit reads ContextPlan from its
-- sibling DalbitContext when it loads (the street lift floor), and the mock's own Building was built
-- before any DalbitContext existed, so every root, the Building among them, is built from this tree's new instances
-- (require caches per instance).
local tree = new("Folder")
tree.Name = "Tree"
local kit = m.Clone(ctx.kit)
kit.Parent = tree
local Snapshot = req(kit.Snapshot)
local dc = new("Folder")
dc.Name = "DalbitContext"
dc.Parent = tree
for name, src in args.sources do
	local mod = new("ModuleScript")
	mod.Name = name
	rawset(mod, "__source", src)
	mod.Parent = dc
end
for name, src in args.templates do
	local s = new("Script")
	s.Name = name
	rawset(s, "__source", src)
	s.Parent = dc
end

-- ReplicatedStorage.DalbitSound.StreetSoundNames, which DistrictSound and Context read
local soundFolder = new("Folder")
soundFolder.Name = "DalbitSound"
soundFolder.Parent = m.GetService(env.game, "ReplicatedStorage")
local soundNames = new("ModuleScript")
soundNames.Name = "StreetSoundNames"
rawset(soundNames, "__source", args.streetSoundNames)
soundNames.Parent = soundFolder

-- What Snapshot reads that the mock leaves out: Roblox's own defaults for the properties a constructor leaves unset
-- (engine defaults, not game values), a part's Orientation from its CFrame (Roblox's YXZ angles in degrees) and a
-- NumberRange's Min and Max. Read-only, and wrapped round the mock's own lookup once the Building is built; the
-- digest reads the recorded properties, not these.
local Inst = getmetatable(ctx.root)
local mockIndex = Inst.__index
local WHITE = env.Color3.new(1, 1, 1)
local LIGHT_RANGE = { PointLight = 8, SpotLight = 16, SurfaceLight = 16 }
local function isLight(o)
	return LIGHT_RANGE[o.ClassName] ~= nil
end
local function orientation(o)
	local c = o.CFrame
	local d = 180 / math.pi
	local s = math.clamp(-c.rz.Y, -1, 1)
	if math.abs(s) > 0.99999 then
		return env.Vector3.new(math.asin(s) * d, math.atan2(-c.rx.Z, c.rx.X) * d, 0)
	end
	return env.Vector3.new(math.asin(s) * d, math.atan2(c.rz.X, c.rz.Z) * d, math.atan2(c.rx.Y, c.ry.Y) * d)
end
local function falseFor(test)
	return function(o)
		if test(o) then
			return false
		end
		return nil
	end
end
local function audioPlayer(o)
	return o.ClassName == "AudioPlayer"
end
local READS = {
	Orientation = function(o)
		return ctx.BASEPART[o.ClassName] and orientation(o) or nil
	end,
	UsePartColor = falseFor(function(o)
		return o.ClassName == "UnionOperation"
	end),
	Color = function(o)
		return isLight(o) and WHITE or nil
	end,
	Brightness = function(o)
		return isLight(o) and 1 or nil
	end,
	Range = function(o)
		return LIGHT_RANGE[o.ClassName]
	end,
	Angle = function(o)
		return isLight(o) and 90 or nil
	end,
	Face = function(o)
		return isLight(o) and ctx.Enum.NormalId.Front or nil
	end,
	Shadows = falseFor(isLight),
	Volume = function(o)
		return (o.ClassName == "AudioPlayer" or o.ClassName == "AudioFader") and 1 or nil
	end,
	Looping = falseFor(audioPlayer),
	AutoPlay = falseFor(audioPlayer),
	Asset = function(o)
		return audioPlayer(o) and "" or nil
	end,
}
Inst.__index = function(o, k)
	local props = rawget(o, "__props")
	local v = props[k]
	if k == "DistanceAttenuationBounds" and type(v) == "table" and v.Min == nil then
		return { Min = v[1], Max = v[2] }
	end
	local read = READS[k]
	if v == nil and read ~= nil then
		local r = read(o)
		if r ~= nil then
			return r
		end
	end
	return mockIndex(o, k)
end

local function num(v)
	local s = string.format("%.3f", v)
	return s == "-0.000" and "0.000" or s
end
local function relPath(root, o)
	local names = {}
	local a = o
	while a ~= nil and a ~= root do
		table.insert(names, 1, a.Name)
		a = a.Parent
	end
	if a == nil then
		return "@" .. m.GetFullName(o)
	end
	return table.concat(names, "/")
end
local value
local function sortedPairs(t, root, depth)
	local keys = {}
	for k in t do
		if k ~= "__kind" then
			table.insert(keys, tostring(k))
		end
	end
	table.sort(keys)
	local out = {}
	for _, k in keys do
		local v = t[k]
		if v == nil then
			v = t[tonumber(k)]
		end
		table.insert(out, k .. "=" .. value(v, root, depth + 1))
	end
	return table.concat(out, ",")
end
value = function(v, root, depth)
	local mt = type(v) == "table" and getmetatable(v) or nil
	if mt ~= nil and mt ~= Inst and mt.__tostring ~= nil then
		return tostring(v) -- an Enum item stands for its path (the mock's typeof can't tell one)
	end
	local kind = env.typeof(v)
	if kind == "number" then
		return num(v)
	elseif kind == "string" or kind == "boolean" or kind == "nil" then
		return kind .. ":" .. tostring(v)
	elseif kind == "Instance" then
		return "ref:" .. relPath(root, v)
	elseif kind == "Vector3" or kind == "Vector2" then
		return kind .. "(" .. num(v.X) .. "," .. num(v.Y) .. (kind == "Vector3" and ("," .. num(v.Z)) or "") .. ")"
	elseif kind == "CFrame" then
		return "CFrame(" .. value(v.p, root, depth) .. value(v.rx, root, depth) .. value(v.ry, root, depth)
			.. value(v.rz, root, depth) .. ")"
	elseif kind == "Color3" then
		return "Color3(" .. num(v.R) .. "," .. num(v.G) .. "," .. num(v.B) .. ")"
	end
	if type(v) == "table" and depth < 6 then
		return kind .. "{" .. sortedPairs(v, root, depth) .. "}"
	end
	return kind .. ":" .. tostring(v)
end

local function digestLine(root, d)
	local props = {}
	for k, v in rawget(d, "__props") do
		if k ~= "Parent" then
			props[k] = v
		end
	end
	local tags = m.GetTags(d)
	table.sort(tags)
	local src = rawget(d, "__source") -- a script's presence, not its text: the gates and suites check the code
	return relPath(root, d) .. " | " .. d.ClassName .. " | props " .. sortedPairs(props, root, 0)
		.. " | attr " .. sortedPairs(m.GetAttributes(d), root, 0) .. " | tags " .. table.concat(tags, ",")
		.. " | src " .. (src ~= nil and "yes" or "-")
end

local function report(name, root, modelRows, t0, frame)
	local lines = Snapshot.lines(root, frame)
	local take = Snapshot.take(root, frame)
	local digest = {}
	for _, d in m.GetDescendants(root) do
		table.insert(digest, digestLine(root, d))
	end
	table.sort(digest)
	print("=== ROOT " .. name .. " " .. string.format("%.1f", os.clock() - t0))
	print("--- TAKE\n" .. string.match(take, "(count %d+ checksum %d+)\n$"))
	print("--- ROWS\n" .. Snapshot.rows(root, modelRows, frame) .. "--- LINES")
	print(table.concat(lines, "\n"))
	print("--- DIGEST")
	print(table.concat(digest, "\n"))
	print("--- END")
end

local function built(name, fn, folder)
	local ok, r = xpcall(fn, debug.traceback, folder)
	if not ok then
		error("mock_snapshot: " .. name .. ": " .. tostring(r))
	end
	return r
end

local Build = req(kit.Build)
local t = os.clock()
local building = new("Folder")
building.Name = "Building"
built("Build.building", Build.building, building)
report("Building", building, false, t)
t = os.clock()
local slice = new("Folder")
slice.Name = "Slice"
built("Build.slice", Build.slice, slice)
report("Slice", slice, false, t)
t = os.clock()
local context = new("Folder")
context.Name = "DalbitContext"
built("Context.build", req(m.FindFirstChild(dc, "Context")).build, context)
report("Context", context, true, t)
t = os.clock()
local district = new("Folder")
district.Name = "District"
built("District.build", req(m.FindFirstChild(dc, "District")).build, district)
report("District", district, true, t)
local hallModule = m.FindFirstChild(kit.Build, "GroundHall")
if hallModule ~= nil then
	-- a Model's PivotTo moves every part under it, as in Roblox (the mock's only sets its pivot), for the hall alone
	local getPivot, pivotTo = m.GetPivot, m.PivotTo
	m.PivotTo = function(o, c)
		if o.ClassName == "Model" then
			local delta = c * getPivot(o):Inverse()
			for _, d in m.GetDescendants(o) do
				if ctx.BASEPART[d.ClassName] then
					d.CFrame = delta * d.CFrame
				end
			end
		end
		pivotTo(o, c)
	end
	t = os.clock()
	local dalbit = new("Folder")
	dalbit.Name = "Dalbit"
	local hall = built("GroundHall.build", req(hallModule).build, dalbit)
	m.PivotTo = pivotTo
	report("GroundHall", hall, true, t, req(kit.Kit).GroundHall)
end
"""


def context_args(repo):
    """The harness's SRC chunk: studio/context's modules and client templates from repo."""
    sources, templates = [], []
    for name in sorted(os.listdir(os.path.join(repo, "studio", "context"))):
        if not name.endswith(".luau"):
            continue
        with open(os.path.join(repo, "studio", "context", name), encoding="utf-8") as f:
            text = bmt.long_string(f.read())
        if name.endswith(TEMPLATE):
            templates.append("[ %s ] = %s," % (bmt.long_string(name[: -len(TEMPLATE)]), text))
        else:
            sources.append("[ %s ] = %s," % (bmt.long_string(name[: -len(".luau")]), text))
    return "return { sources = {\n%s\n}, templates = {\n%s\n}, %s }" % (
        "\n".join(sources), "\n".join(templates), bmt.street_sound_names_arg(repo))


def build(repo):
    """Run the harness on repo's sources: {root: {"seconds", "take", "rows", "lines", "digest"}} in build order."""
    chunk = bmt.bundle({"harness": HARNESS, "gate": context_args(repo)}, repo=repo)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "mock_snapshot_bundle.luau")
        with open(path, "w", encoding="utf-8") as f:
            f.write(chunk)
        r = subprocess.run(["luau", *LUAU_FLAGS, path], capture_output=True, text=True)
    if r.returncode != 0:
        sys.stderr.write(r.stdout[-4000:] + r.stderr[-4000:])
        raise SystemExit("mock_snapshot: the build of %s failed (luau exit %d)" % (repo, r.returncode))
    roots, cur, section = {}, None, None
    for line in r.stdout.splitlines():
        if line.startswith(ROOT_MARK):
            name, seconds = line[len(ROOT_MARK):].split(" ")
            cur = roots.setdefault(name, {"seconds": float(seconds), "take": [], "rows": [], "lines": [],
                                          "digest": []})
        elif line in (TAKE_MARK, ROWS_MARK, LINES_MARK, DIGEST_MARK):
            section = line[len("--- "):].lower()
        elif line == END_MARK:
            section = None
        elif cur is not None and section is not None and line != "":
            cur[section].append(line)
        elif line != "":
            print(line)  # the mock's own output
    return roots


def digest_line(root):
    text = "".join(line + "\n" for line in root["digest"])
    return "digest count %d sha1 %s" % (len(root["digest"]), hashlib.sha1(text.encode("utf-8")).hexdigest())


def print_root(name, root, label=""):
    print("== %s%s (built in %.1f s of luau CPU)" % (name, label, root["seconds"]))
    print(root["take"][0])
    for line in root["rows"]:
        print(line)
    print(digest_line(root))


def differing(ref, cur):
    """The lines only in ref ("-") and only in cur ("+"), as multisets, in sorted order."""
    a, b = sorted(ref), sorted(cur)
    out, i, j = [], 0, 0
    while i < len(a) or j < len(b):
        if j >= len(b) or (i < len(a) and a[i] < b[j]):
            out.append("- " + a[i])
            i += 1
        elif i >= len(a) or b[j] < a[i]:
            out.append("+ " + b[j])
            j += 1
        else:
            i += 1
            j += 1
    return out


def export(ref, dest):
    """studio/ at ref, extracted into dest (the repo's own history, read through git archive)."""
    archive = subprocess.run(["git", "-C", REPO, "archive", "--format=tar", ref, "studio"], capture_output=True)
    if archive.returncode != 0:
        raise SystemExit("mock_snapshot: git archive %s: %s" % (ref, archive.stderr.decode(errors="replace")))
    path = os.path.join(dest, "studio.tar")
    with open(path, "wb") as f:
        f.write(archive.stdout)
    with tarfile.open(path) as tar:
        tar.extractall(dest)


def main():
    ap = argparse.ArgumentParser(description="Build the snapshot roots on the mock and print their Snapshot rows "
                                             "(see the module docstring).")
    ap.add_argument("--ref", metavar="GITREF", help="also build from GITREF's sources and compare: SAME or DIFF")
    args = ap.parse_args()
    t0 = time.time()
    cur = build(REPO)
    print("working tree built in %.0f s" % (time.time() - t0), flush=True)
    if args.ref is None:
        for name, root in cur.items():
            print_root(name, root)
        print("DONE built %d roots" % len(cur))
        return 0
    with tempfile.TemporaryDirectory() as tmp:
        export(args.ref, tmp)
        t1 = time.time()
        ref = build(tmp)
        print("%s built in %.0f s" % (args.ref, time.time() - t1), flush=True)
    same = diff = 0
    for name in list(dict.fromkeys(list(ref) + list(cur))):
        a, b = ref.get(name), cur.get(name)
        if a is None or b is None:
            print("DIFF %s: built only from %s" % (name, args.ref if b is None else "the working tree"))
            diff += 1
            continue
        changed = [(s, differing(a[s], b[s])) for s in ("take", "rows", "lines", "digest")]
        if not any(d for _, d in changed):
            print("SAME %s" % name)
            print_root(name, b, " (both)")
            same += 1
            continue
        diff += 1
        print("DIFF %s" % name)
        print_root(name, a, " at " + args.ref)
        print_root(name, b, " in the working tree")
        for section in ("lines", "digest"):
            lines = dict(changed)[section]
            if lines:
                print("  %s: %d differing, the first %d:" % (section, len(lines), min(SHOW_LINES, len(lines))))
                for line in lines[:SHOW_LINES]:
                    print("    " + line)
    print("DONE %d same, %d diff" % (same, diff))
    return 1 if diff else 0


if __name__ == "__main__":
    sys.exit(main())
