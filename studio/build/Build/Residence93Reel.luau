--!strict
-- Build and playback use the same cassette, hinge and panel dimensions.
type Api = typeof(require(game.ReplicatedStorage.DalbitShared.Residence93Reel))
return require(
	if script
		then require("../KitForward").shared(script.Name)
		else "../../services/ReplicatedStorage/DalbitShared/Residence93Reel"
) :: Api
