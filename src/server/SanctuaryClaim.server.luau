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
	
	-- Validate player is actually on the base (check if HumanoidRootPart is in hitbox)
	if not SanctuaryHandler.isPlayerOnBase(character, sanctuaryName) then
		return false, "Player not on sanctuary base"
	end
	
	-- Claim the sanctuary
	local claimResult = sanctuary:claim(player)
	-- claim() returns {boolean, string?}, so we need to unpack it
	local success, errMsg = claimResult[1], claimResult[2]
	if success then
		return true, nil
	else
		return false, errMsg or "Failed to claim sanctuary"
	end
end
