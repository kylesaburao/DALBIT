--!strict
-- Starts the host desk (brief 29: party seating, JOIN MY TABLE and private-room booking; HostDesk's header) once per
-- server. Script at ServerScriptService.DalbitNpcs.HostDeskRun. Mirror of studio/npc/HostDeskRun.server.luau in the
-- project folder.
require(script.Parent:WaitForChild("HostDesk")).start()
