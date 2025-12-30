-- Server-side handler for sanctuary claiming
-- Uses SanctuaryManager and SanctuaryHandler modules

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ClaimSanctuaryFunction = Remotes:WaitForChild("ClaimSanctuary") :: RemoteFunction

local SanctuaryHandler = require(ReplicatedStorage.Shared.SanctuaryHandler)
local SanctuaryManager = require(script.Parent.SanctuaryManager)

-- Handle sanctuary claim requests
ClaimSanctuaryFunction.OnServerInvoke = function(player: Player, sanctuaryName: string): (boolean, string?)
	-- Ensure player exists and has a character
	local character = player.Character
	if not character then
		return false, "Player has no character"
	end
	
	-- Validate sanctuary name
	if typeof(sanctuaryName) ~= "string" or sanctuaryName == "" then
		return false, "Invalid sanctuary name"
	end
	
	-- Get the sanctuary
	local sanctuary = SanctuaryManager.get(sanctuaryName)
	if not sanctuary then
		return false, "Sanctuary not found"
	end
	
	-- Check if already claimed
	if sanctuary:isClaimed() then
		return false, "Sanctuary already claimed"
	end
	
	-- Validate player is actually on the base
	local base = SanctuaryHandler.getSanctuaryBase(sanctuaryName)
	if not base then
		return false, "Sanctuary base not found"
	end
	
	if not SanctuaryHandler.isPlayerOnBase(character, base) then
		return false, "Player not on sanctuary base"
	end
	
	-- Claim the sanctuary
	local success = sanctuary:claim(player)
	if success then
		return true, nil
	else
		return false, "Failed to claim sanctuary"
	end
end
