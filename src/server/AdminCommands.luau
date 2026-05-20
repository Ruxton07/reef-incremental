-- AdminCommands module
-- Handles admin-only chat commands prefixed with semicolon (;)
-- Commands:
--   ;modifysave <PlayerName> <FieldName> <Value>
--     Modifies a player's save data field (cannot modify dict types like BubbleSlots)
--     Use "me" as PlayerName to target yourself
--   ;setbubble <PlayerName> <SlotNumber> <FishName>
--     Sets a fish in a bubble slot (e.g., ;setbubble me 1 BrickFish)
--     Use "me" as PlayerName to target yourself

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dictionary = require(ReplicatedStorage.Shared.Dictionary)
local SaveDataManager = require(script.Parent.SaveDataManager)

local AdminCommands = {}

-- Check if a player is an admin
local function isAdmin(player: Player): boolean
	local playerName = player.Name
	local admins = Dictionary.Permissions.Admins
	print("[AdminCommands] Checking if " .. playerName .. " is admin. Admins list:", admins)
	for _, adminName in ipairs(admins) do
		if adminName == playerName then
			print("[AdminCommands] " .. playerName .. " is an admin")
			return true
		end
	end
	print("[AdminCommands] " .. playerName .. " is NOT an admin")
	return false
end

-- Check if a field is a dict/table type
local function isDictType(fieldName: string, saveData: any): boolean
	-- Explicitly check for BubbleSlots
	if fieldName == "BubbleSlots" then
		return true
	end
	
	-- Check if the field value is a table
	local fieldValue = saveData[fieldName]
	if fieldValue ~= nil and type(fieldValue) == "table" then
		return true
	end
	
	return false
end

-- Parse command and parameters from chat message
local function parseCommand(message: string): (string?, { string })
	-- Remove semicolon prefix
	local commandText = string.sub(message, 2)
	
	-- Split by spaces
	local parts = {}
	for part in string.gmatch(commandText, "%S+") do
		table.insert(parts, part)
	end
	
	if #parts == 0 then
		return nil, {}
	end
	
	local command = parts[1]
	table.remove(parts, 1) -- Remove command from parts, leaving only parameters
	
	return command, parts
end

-- Handle modifysave command
local function handleModifySave(player: Player, params: { string }): string
	if #params < 3 then
		return "Usage: ;modifysave <PlayerName> <FieldName> <Value>"
	end
	
	local targetPlayerName = params[1]
	local fieldName = params[2]
	
	-- Handle "me" shorthand - use the player who ran the command
	if string.lower(targetPlayerName) == "me" then
		targetPlayerName = player.Name
	end
	
	-- Join all remaining parameters as the value (handles values with spaces)
	-- If no value provided, valueStr will be empty string
	local valueStr = #params >= 3 and table.concat(params, " ", 3) or ""
	
	-- Find target player
	local targetPlayer: Player? = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Name == targetPlayerName then
			targetPlayer = p
			break
		end
	end
	
	if not targetPlayer then
		return "Player '" .. targetPlayerName .. "' not found"
	end
	
	-- Get target player's save data
	local saveData = SaveDataManager.getSaveData(targetPlayer)
	if not saveData then
		return "Failed to get save data for player: " .. targetPlayerName
	end
	
	-- Check if field exists
	if saveData[fieldName] == nil then
		return "Field '" .. fieldName .. "' does not exist in save data"
	end
	
	-- Check if field is a dict type
	if isDictType(fieldName, saveData) then
		warn("[AdminCommands] Attempted to modify dict type field: " .. fieldName)
		return "Cannot modify dict type fields (like BubbleSlots). Field '" .. fieldName .. "' is a table/dict."
	end
	
	-- Parse value based on field type
	local currentValue = saveData[fieldName]
	local newValue: any
	
	if type(currentValue) == "number" then
		local numValue = tonumber(valueStr)
		if numValue == nil then
			return "Invalid number value: " .. valueStr
		end
		newValue = numValue
	elseif type(currentValue) == "string" then
		newValue = valueStr
	elseif type(currentValue) == "boolean" then
		local lowerStr = string.lower(valueStr)
		if lowerStr == "true" or lowerStr == "1" then
			newValue = true
		elseif lowerStr == "false" or lowerStr == "0" then
			newValue = false
		else
			return "Invalid boolean value: " .. valueStr .. " (use true/false or 1/0)"
		end
	else
		return "Unsupported field type: " .. type(currentValue)
	end
	
	-- Modify the save data
	saveData[fieldName] = newValue
	
	-- Save the profile
	SaveDataManager.saveProfile(targetPlayer)
	
	-- Send stats update to client so GUI reflects changes immediately
	SaveDataManager.sendStatsUpdate(targetPlayer)
	
	return string.format(
		"Modified %s's %s from %s to %s",
		targetPlayerName,
		fieldName,
		tostring(currentValue),
		tostring(newValue)
	)
end

-- Handle setbubble command
local function handleSetBubble(player: Player, params: { string }): string
	if #params < 3 then
		return "Usage: ;setbubble <PlayerName> <SlotNumber> <FishName> [Level]"
	end
	
	local targetPlayerName = params[1]
	local slotNumberStr = params[2]
	local fishName = params[3]
	local levelStr = params[4] -- Optional level parameter
	
	-- Handle "me" shorthand - use the player who ran the command
	if string.lower(targetPlayerName) == "me" then
		targetPlayerName = player.Name
	end
	
	-- Parse slot number
	local slotNumber = tonumber(slotNumberStr)
	if not slotNumber or slotNumber < 1 or slotNumber ~= math.floor(slotNumber) then
		return "Invalid slot number. Must be a positive integer."
	end
	
	-- Validate fish name exists in Dictionary
	if not Dictionary.Fish[fishName] then
		-- Build list of available fish names
		local availableFish = {}
		for fishKey, _ in pairs(Dictionary.Fish) do
			table.insert(availableFish, fishKey)
		end
		return "Invalid fish name: " .. fishName .. ". Available fish: " .. table.concat(availableFish, ", ")
	end
	
	-- Find target player
	local targetPlayer: Player? = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Name == targetPlayerName then
			targetPlayer = p
			break
		end
	end
	
	if not targetPlayer then
		return "Player '" .. targetPlayerName .. "' not found"
	end
	
	-- Get target player's save data
	local saveData = SaveDataManager.getSaveData(targetPlayer)
	if not saveData then
		return "Failed to get save data for player: " .. targetPlayerName
	end
	
	-- Check if slot is unlocked
	local bubblesUnlocked = saveData.BubblesUnlocked or 2
	if slotNumber > bubblesUnlocked then
		return string.format("Slot %d is not unlocked. Player has %d bubbles unlocked.", slotNumber, bubblesUnlocked)
	end
	
	-- Get current bubble slot data (if any)
	local currentSlotData = saveData.BubbleSlots[slotNumber]
	local currentLevel = 1 -- Default level
	
	-- If level is provided, use it; otherwise keep the same level or default to 1
	if levelStr then
		local newLevel = tonumber(levelStr)
		if not newLevel or newLevel < 1 or newLevel ~= math.floor(newLevel) then
			return "Invalid level. Must be a positive integer."
		end
		currentLevel = newLevel
	elseif currentSlotData and currentSlotData.Level then
		-- Keep the same level if slot already has data
		currentLevel = currentSlotData.Level
	end
	
	-- Get current fish name for display
	local currentFish = "empty"
	if currentSlotData and currentSlotData.Fish then
		currentFish = currentSlotData.Fish
	end
	
	-- Set the bubble slot data
	saveData.BubbleSlots[slotNumber] = {
		Fish = fishName,
		Level = currentLevel,
	}
	
	-- Save the profile
	SaveDataManager.saveProfile(targetPlayer)
	
	-- Send stats update to client so GUI reflects changes immediately
	SaveDataManager.sendStatsUpdate(targetPlayer)
	
	local oldLevelStr = currentSlotData and ("Lv." .. tostring(currentSlotData.Level)) or "empty"
	local newLevelStr = "Lv." .. tostring(currentLevel)
	return string.format(
		"Set %s's bubble slot %d from %s (%s) to %s (%s)",
		targetPlayerName,
		slotNumber,
		currentFish,
		oldLevelStr,
		fishName,
		newLevelStr
	)
end

-- Process a chat command
local function processCommand(player: Player, message: string): string?
	print("[AdminCommands] processCommand called for player: " .. player.Name .. ", message: " .. message)
	-- Check if message starts with semicolon
	if string.sub(message, 1, 1) ~= ";" then
		print("[AdminCommands] Message does not start with semicolon, ignoring")
		return nil
	end
	
	-- Check if player is admin
	if not isAdmin(player) then
		print("[AdminCommands] Player is not admin, ignoring command")
		return nil -- Silently ignore non-admin commands
	end
	
	-- Parse command
	local command, params = parseCommand(message)
	print("[AdminCommands] Parsed command: " .. tostring(command) .. ", params:", params)
	if not command then
		return "Invalid command format"
	end
	
	-- Handle different commands
	if command == "modifysave" then
		print("[AdminCommands] Handling modifysave command")
		local result = handleModifySave(player, params)
		print("[AdminCommands] modifysave result: " .. tostring(result))
		return result
	elseif command == "setbubble" then
		print("[AdminCommands] Handling setbubble command")
		local result = handleSetBubble(player, params)
		print("[AdminCommands] setbubble result: " .. tostring(result))
		return result
	else
		return "Unknown command: " .. command
	end
end

-- Get RemoteEvent for sending responses (defined in default.project.json)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local adminChatResponseEvent = remotes:WaitForChild("AdminChatResponse") :: RemoteEvent

-- Function to handle a player's chat message
local function onPlayerChatted(player: Player, message: string)
	print("[AdminCommands] Player " .. player.Name .. " chatted: " .. message)
	
	-- Only process admin commands
	if not isAdmin(player) then
		print("[AdminCommands] Player is not admin, skipping")
		return
	end
	
	print("[AdminCommands] Processing command for admin: " .. player.Name .. ", message: " .. message)
	local commandResult = processCommand(player, message)
	
	if commandResult then
		print("[AdminCommands] Command result: " .. commandResult)
		print("[AdminCommands] Sending response to player: " .. player.Name)
		-- Send response back to player via RemoteEvent
		adminChatResponseEvent:FireClient(player, commandResult)
		print("[AdminCommands] Response sent!")
	else
		print("[AdminCommands] No command result (commandResult is nil)")
	end
end

-- Listen to chat messages directly on the server using Player.Chatted
print("[AdminCommands] Setting up chat listeners...")

-- Connect to existing players
for _, player in ipairs(Players:GetPlayers()) do
	print("[AdminCommands] Connecting chat listener for existing player: " .. player.Name)
	player.Chatted:Connect(function(message: string)
		onPlayerChatted(player, message)
	end)
end

-- Connect to new players when they join
Players.PlayerAdded:Connect(function(player: Player)
	print("[AdminCommands] Player added, connecting chat listener: " .. player.Name)
	player.Chatted:Connect(function(message: string)
		onPlayerChatted(player, message)
	end)
end)

print("[AdminCommands] Chat listeners set up!")

return AdminCommands
