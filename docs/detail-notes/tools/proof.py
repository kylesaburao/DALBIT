import sys, json, os, xml.etree.ElementTree as ET
rbx, proj = sys.argv[1], sys.argv[2]
root_dir = os.path.dirname(os.path.abspath(proj))
RC = {"0": "Legacy", "1": "Server", "2": "Client", "3": "Plugin"}
def ck(b):
    s = 0
    for c in b: s = (s * 31 + c) % 1000000007
    return len(b), s
# mirror path per name path, from the project
mirror = {}
def walk(node, path):
    for k, v in node.items():
        if k.startswith("$"): continue
        p = path + [k]
        if "$path" in v: mirror[".".join(p)] = v["$path"]
        walk(v, p)
walk(json.load(open(proj))["tree"], [])
rows = []
def props(it):
    d = {}
    pe = it.find("Properties")
    for c in pe: d[c.get("name")] = c
    return d
def visit(it, path):
    pr = props(it)
    name = pr["Name"].text if "Name" in pr else None
    cls = it.get("class")
    p = path if cls == "DataModel" else path + [name]
    if cls in ("Script", "LocalScript", "ModuleScript"):
        src = (pr["Source"].text or "").encode("utf-8")
        n, s = ck(src)
        rc = RC.get(pr["RunContext"].text) if "RunContext" in pr else "-"
        dis = pr["Disabled"].text if "Disabled" in pr else None
        en = "-" if cls == "ModuleScript" else ("false" if dis == "true" else "true")
        key = ".".join(p)
        mp = mirror.get(key)
        mn, ms = ck(open(os.path.join(root_dir, mp), "rb").read())
        rows.append((key, cls, rc, en, n, s, mp, "ok" if (n, s) == (mn, ms) else f"MISMATCH {mn} {ms}"))
    for c in it.findall("Item"): visit(c, p)
t = ET.parse(rbx).getroot()
for it in t.findall("Item"): visit(it, [])
other = sorted(set(mirror) - {r[0] for r in rows})
print("| Instance | Class | RunContext | Enabled | Length | Checksum | Mirror | vs mirror |")
print("|---|---|---|---|---|---|---|---|")
for r in rows: print("| " + " | ".join(map(str, r)) + " |")
print("rows", len(rows), "project file nodes", len(mirror), "unbuilt", other)
