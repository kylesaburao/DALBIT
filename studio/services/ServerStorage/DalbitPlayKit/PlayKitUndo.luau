--!strict
-- The PlayKit's undo registry (brief 70 item 2): every side effect a kit tool makes in Play is recorded here before it
-- is made, and PlayKit.close() undoes them all, newest first. Data-driven and kept in the place (each record a Folder
-- in the run's undo folder, PlayKitRun), since every execute_luau call gets a fresh require. Server only: a client
-- can't write to ServerStorage, so a tool changes client-visible state from the server through something that
-- replicates (an attribute on the Player, an instance in its PlayerGui) and records that here.
--   PlayKitUndo.record(kind, data)     records one side effect, reading its old value now, so call it just before the
--                                      change. kind is a PlayKitNames.UndoKind; data is { target: Instance, field:
--                                      string? }:
--                                        Attribute: restore target's attribute `field` to its current value (nil when
--                                                   it has none);
--                                        Property:  restore target's property `field` to its current value (an
--                                                   Instance value is kept by reference);
--                                        Destroy:   destroy target (an instance the tool made; no field).
--                                      The same kind, target and field recorded again is skipped, so the first (oldest)
--                                      value wins and a repeated call is safe. Errors when no run is open
--                                      (PlayKit.open first), on an invalid record (PlayKitUndoRules.validate), or when an
--                                      old value can't be held (an attribute takes no table).
--   PlayKitUndo.runAll() -> Tally      applies every record newest first, each under its own pcall, and removes them:
--                                      { done, failed } (PlayKitUndoRules.tally); a Destroy whose target is already gone
--                                      counts done. With no run open it returns { done = 0, failed = {} }.
-- Test: the rules are tests/playkit_undo_rules.luau's; this glue has none offline. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitUndo. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitUndo.luau.

local PlayKitNames = require("./PlayKitNames")
local PlayKitRun = require("./PlayKitRun")
local PlayKitUndoRules = require("./PlayKitUndoRules")

export type Data = { target: Instance, field: string? }
type Stored = { record: PlayKitUndoRules.Record<Instance>, folder: Folder }

local Attr = PlayKitNames.Attr
local Ref = PlayKitNames.Ref
local UndoKind = PlayKitNames.UndoKind
local Act = PlayKitUndoRules.Act
-- a record's label when its target is gone
local GONE = "(gone)"

local PlayKitUndo = {}

local function refValue(folder: Folder, name: string): Instance?
	local ref = folder:FindFirstChild(name)
	if ref ~= nil and ref:IsA("ObjectValue") then
		return ref.Value
	end
	return nil
end

local function addRef(folder: Folder, name: string, value: Instance)
	local ref = Instance.new("ObjectValue")
	ref.Name = name
	ref.Value = value
	ref.Parent = folder
end

-- one stored record, nil for a child that is not one; a Destroy whose target has left the tree is gone (target nil)
local function readOne(child: Instance): Stored?
	if not child:IsA("Folder") then
		return nil
	end
	local seq, stored = child:GetAttribute(Attr.Seq), child:GetAttribute(Attr.Kind)
	if type(seq) ~= "number" or type(stored) ~= "string" then
		return nil
	end
	local read: PlayKitNames.UndoKind? = PlayKitUndoRules.kindOf(stored)
	if read == nil then
		return nil
	end
	local kind: PlayKitNames.UndoKind = read
	local field = child:GetAttribute(Attr.Field)
	local target = refValue(child, Ref.Target)
	if kind == UndoKind.Destroy and target ~= nil and target.Parent == nil then
		target = nil
	end
	local record: PlayKitUndoRules.Record<Instance> = {
		seq = seq,
		kind = kind,
		field = if type(field) == "string" then field else nil,
		target = target,
	}
	return { record = record, folder = child }
end

local function readAll(undo: Folder): { Stored }
	local out: { Stored } = {}
	for _, child in undo:GetChildren() do
		local stored = readOne(child)
		if stored ~= nil then
			table.insert(out, stored)
		end
	end
	return out
end

-- the current value of the record's attribute or property (a property name is only known at run time)
local function currentValue(kind: PlayKitNames.UndoKind, target: Instance, field: string): any
	if kind == UndoKind.Attribute then
		return target:GetAttribute(field)
	end
	local dynamic: any = target
	return dynamic[field]
end

local function storeOld(folder: Folder, old: any)
	folder:SetAttribute(Attr.HadOld, old ~= nil)
	if old == nil then
		return
	end
	if typeof(old) == "Instance" then
		addRef(folder, Ref.OldRef, old)
		return
	end
	local ok, err = pcall(function()
		folder:SetAttribute(Attr.Old, old)
	end)
	if not ok then
		error("PlayKitUndo: can't hold an old value of type " .. typeof(old) .. ": " .. tostring(err), 3)
	end
end

function PlayKitUndo.record(kind: PlayKitNames.UndoKind, data: Data)
	local valid, why = PlayKitUndoRules.validate(kind, data.field)
	if not valid then
		error("PlayKitUndo: " .. tostring(why), 2)
	end
	local run = PlayKitRun.get()
	if run == nil then
		error("PlayKitUndo: no run is open; call PlayKit.open() first", 2)
	end
	local undo = PlayKitRun.undoFolder(run)
	local records: { PlayKitUndoRules.Record<Instance> } = {}
	for _, stored in readAll(undo) do
		table.insert(records, stored.record)
	end
	if PlayKitUndoRules.isRecorded(records, kind, data.target, data.field) then
		return
	end
	local seq = PlayKitUndoRules.nextSeq(records)
	local folder = Instance.new("Folder")
	folder.Name = tostring(seq)
	folder:SetAttribute(Attr.Seq, seq)
	folder:SetAttribute(Attr.Kind, kind)
	addRef(folder, Ref.Target, data.target)
	local field = data.field
	if field ~= nil then
		folder:SetAttribute(Attr.Field, field)
		storeOld(folder, currentValue(kind, data.target, field))
	end
	folder.Parent = undo
end

local function oldValue(folder: Folder): any
	if folder:GetAttribute(Attr.HadOld) ~= true then
		return nil
	end
	local ref = refValue(folder, Ref.OldRef)
	if ref ~= nil then
		return ref
	end
	return folder:GetAttribute(Attr.Old)
end

local function apply(step: PlayKitUndoRules.Step<Instance>, folder: Folder)
	local record, target = step.record, step.record.target
	if step.act == Act.Gone or target == nil then
		return
	elseif step.act == Act.Destroy then
		target:Destroy()
		return
	end
	local field = assert(record.field, "a restore record has a field")
	local old = oldValue(folder)
	if record.kind == UndoKind.Attribute then
		target:SetAttribute(field, old)
	else
		local dynamic: any = target
		dynamic[field] = old
	end
end

local function label(record: PlayKitUndoRules.Record<Instance>): string
	local target = record.target
	local what = if record.field ~= nil then record.field elseif target ~= nil then target:GetFullName() else GONE
	return record.kind .. " " .. what
end

function PlayKitUndo.runAll(): PlayKitUndoRules.Tally
	local run = PlayKitRun.get()
	if run == nil then
		return { done = 0, failed = {} }
	end
	local undo = PlayKitRun.undoFolder(run)
	local folders: { [PlayKitUndoRules.Record<Instance>]: Folder } = {}
	local records: { PlayKitUndoRules.Record<Instance> } = {}
	for _, stored in readAll(undo) do
		folders[stored.record] = stored.folder
		table.insert(records, stored.record)
	end
	local outcomes: { PlayKitUndoRules.Outcome } = {}
	for _, step in PlayKitUndoRules.plan(records) do
		local folder = folders[step.record]
		local ok, err = pcall(function()
			apply(step, folder)
		end)
		table.insert(outcomes, { label = label(step.record), ok = ok, err = if ok then nil else tostring(err) })
		folder:Destroy()
	end
	return PlayKitUndoRules.tally(outcomes)
end

return table.freeze(PlayKitUndo)
