--!strict
-- The player DJ's audio, started: MixEngine builds this client's copy of the two decks of the venue it is bound to while that
-- venue's state exists and keeps it in sync (see MixEngine). The script runs for the client's life; its scope is never cleaned.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixAudio. Mirror of studio/player/client/MixAudio.client.luau
-- in the project folder.
local MixEngine = require(script.Parent.MixEngine)
local Scope = require(script.Parent.Parent.DalbitShared.Scope)

MixEngine.start(Scope.new())
