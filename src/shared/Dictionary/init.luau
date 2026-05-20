-- Dictionary module
-- Main dictionary module that exports all submodules for backend configuration data

local Dictionary = {
	Fish = require(script.FishDict),
	Tool = require(script.ToolDict),
	Algae = require(script.AlgaeDict),
	Token = require(script.TokenDict),
	FishFollow = require(script.FishFollowDict),
	Bag = require(script.BagDict),
	Permissions = require(script.PermissionsDict),
}

table.freeze(Dictionary)

return Dictionary

