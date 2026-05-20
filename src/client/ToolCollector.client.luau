-- ToolCollector client script
-- Template script to be placed as a LocalScript under each Tool
-- Initializes the tool's functionality using the Tool OOP class
-- 
-- Usage:
--   1. Copy this script into each Tool in StarterPack
--   2. The tool name should match a key in Dictionary.Tool (e.g., "StudWand")
--   3. Disable the script in Studio to prevent it from running during testing

print("[ToolCollector] Script started")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
print("[ToolCollector] Got player:", player.Name)

-- Get the Tool module from workspace
-- Adjust this path based on your project structure
-- This assumes the Tool module is in: StarterPlayer.StarterPlayerScripts.Client.Tool
print("[ToolCollector] Attempting to require Tool module...")
local ToolModule = require(game.StarterPlayer.StarterPlayerScripts.Client.Tool)
print("[ToolCollector] Tool module required successfully")


-- Get the tool instance (script parent)
local tool = script.Parent
print("[ToolCollector] Tool parent:", tool, "Type:", typeof(tool))
if not tool:IsA("Tool") then
	warn("[ToolCollector] Script parent is not a Tool: " .. tostring(tool))
	return
end

-- Get the tool name from the tool's Name property
-- This should match a key in Dictionary.Tool (e.g., "StudWand")
local toolName = tool.Name
print("[ToolCollector] Tool name:", toolName)

-- Track Tool instance and stats
local toolObj: any? = nil
local playerAlgae: number = 0
local playerBagCapacity: number = 50

-- Set up StatsUpdate listener to track player algae and bag capacity
print("[ToolCollector] Setting up StatsUpdate listener...")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
statsUpdateEvent.OnClientEvent:Connect(function(payload: { Algae: number, Essence: number, BagCapacity: number? })
	print("[ToolCollector] StatsUpdate received:", payload)
	if payload then
		playerAlgae = payload.Algae or 0
		playerBagCapacity = payload.BagCapacity or 50
		print("[ToolCollector] Updated stats - algae:", playerAlgae, "capacity:", playerBagCapacity)
		-- Update tool state when stats change
		if toolObj then
			toolObj:update(playerAlgae, playerBagCapacity)
		else
			print("[ToolCollector] No toolObj to update")
		end
	end
end)
print("[ToolCollector] StatsUpdate listener set up")

-- Initialize tool when equipped
local function initializeTool()
	print("[ToolCollector] initializeTool called")
	local character = player.Character
	if not character then
		print("[ToolCollector] No character found")
		return
	end
	
	print("[ToolCollector] Character found:", character.Name)
	print("[ToolCollector] Tool parent:", tool.Parent, "Expected:", character)
	
	-- Only initialize if tool is equipped (parented to character)
	if tool.Parent ~= character then
		print("[ToolCollector] Tool not equipped yet, parent is:", tool.Parent)
		return
	end
	
	print("[ToolCollector] Tool is equipped, creating Tool instance...")
	-- Create Tool instance
	toolObj = ToolModule.new(tool, toolName)
	print("[ToolCollector] Tool instance created:", toolObj)
	
	-- Update tool state immediately
	if toolObj then
		print("[ToolCollector] Updating tool state, algae:", playerAlgae, "capacity:", playerBagCapacity)
		toolObj:update(playerAlgae, playerBagCapacity)
	end
end

-- Wait for character to spawn, then initialize tool
print("[ToolCollector] Setting up CharacterAdded listener...")
player.CharacterAdded:Connect(function(character)
	print("[ToolCollector] CharacterAdded event fired:", character.Name)
	task.wait(0.1) -- Wait for tool to potentially be equipped
	initializeTool()
end)

-- If character already exists, try to initialize immediately
if player.Character then
	print("[ToolCollector] Character already exists:", player.Character.Name)
	task.wait(0.1)
	initializeTool()
else
	print("[ToolCollector] No character yet, waiting for CharacterAdded")
end

-- Monitor tool parent changes to initialize when equipped
print("[ToolCollector] Setting up AncestryChanged listener to detect when tool is equipped...")
tool.AncestryChanged:Connect(function()
	print("[ToolCollector] Tool AncestryChanged! New parent:", tool.Parent)
	local character = player.Character
	if character and tool.Parent == character and not toolObj then
		print("[ToolCollector] Tool was equipped! Initializing...")
		initializeTool()
	elseif tool.Parent ~= character and toolObj then
		print("[ToolCollector] Tool was unequipped! Cleaning up...")
		toolObj:destroy()
		toolObj = nil
	end
end)

-- Update tool state periodically
print("[ToolCollector] Setting up Heartbeat listener...")
RunService.Heartbeat:Connect(function()
	local character = player.Character
	if not character then
		-- No character, clean up
		if toolObj then
			print("[ToolCollector] No character, cleaning up")
			toolObj:destroy()
			toolObj = nil
		end
		return
	end
	
	-- Check if tool is equipped, if not try to initialize
	if tool.Parent == character then
		-- Tool is equipped
		if not toolObj then
			-- Tool is equipped but not initialized, initialize it now
			print("[ToolCollector] Tool is equipped but not initialized, initializing now...")
			initializeTool()
		end
		
		-- Update tool state (canSwing, canHarvest)
		if toolObj then
			toolObj:update(playerAlgae, playerBagCapacity)
		end
	else
		-- Tool is not equipped, clean up if we had an instance
		if toolObj then
			print("[ToolCollector] Tool unequipped, cleaning up. Tool parent:", tool.Parent)
			toolObj:destroy()
			toolObj = nil
		end
	end
end)
print("[ToolCollector] All listeners set up, toolObj:", toolObj, "tool.Parent:", tool.Parent)

