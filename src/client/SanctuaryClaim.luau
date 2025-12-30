-- Client-side SanctuaryClaim module
-- Handles player input and sanctuary claiming requests

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SanctuaryHandler = require(ReplicatedStorage.Shared.SanctuaryHandler)
local FishManager = require(script.Parent.FishManager)

local SanctuaryClaim = {}

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local claimSanctuaryFunction = remotes:WaitForChild("ClaimSanctuary") :: RemoteFunction

-- Store the connection so we can disconnect it later
local inputConnection: RBXScriptConnection? = nil

-- Check if player is standing on a sanctuary base
function SanctuaryClaim.isPlayerOnAnyBase(): (boolean, string?)
	local character = player.Character
	if not character then
		warn("Character not found for player when trying to claim sanctuary")
		return false, nil
	end
	
	-- Check all sanctuaries dynamically
	local sanctuaryNames = SanctuaryHandler.getAllSanctuaryNames()
	print(sanctuaryNames)
	for _, sanctuaryName in ipairs(sanctuaryNames) do
		local base = SanctuaryHandler.getSanctuaryBase(sanctuaryName)
		if base then
			local isOnBase = SanctuaryHandler.isPlayerOnBase(character, base)
			if isOnBase then
				return true, sanctuaryName
			end
		end
	end
	
	return false, nil
end

-- Attempt to claim a sanctuary
function SanctuaryClaim.claimSanctuary(sanctuaryName: string): (boolean, string?)
	local success, result, err = pcall(function()
		return claimSanctuaryFunction:InvokeServer(sanctuaryName)
	end)
	
	if success then
		-- pcall succeeded: result is the boolean, err is the error string (or nil)
		return result, err
	else
		-- pcall failed: result contains the error message
		return false, tostring(result)
	end
end

-- Initialize the module (sets up input handling)
function SanctuaryClaim.init(): ()
	-- Only create connection if one doesn't already exist
	if inputConnection then
		warn("SanctuaryClaim.init() called but connection already exists")
		return
	end
	
	inputConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		
		-- Check if E key was pressed
		if input.KeyCode == Enum.KeyCode.E then
			local isOnBase, sanctuaryName = SanctuaryClaim.isPlayerOnAnyBase()
			if isOnBase and sanctuaryName then
				local success, err = SanctuaryClaim.claimSanctuary(sanctuaryName)
				if success then
					print("Successfully claimed sanctuary: " .. sanctuaryName)
					FishManager.spawnAllFish(sanctuaryName)
					SanctuaryClaim.shutdown()
				else
					warn("Failed to claim sanctuary: " .. sanctuaryName .. ". Error: " .. tostring(err))
				end
			end
		end
	end)
end

function SanctuaryClaim.shutdown(): ()
	if inputConnection then
		inputConnection:Disconnect()
		inputConnection = nil
	else
		warn("SanctuaryClaim.shutdown() called but connection doesn't exist")
	end
end

return SanctuaryClaim

