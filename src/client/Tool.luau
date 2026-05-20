-- Tool module
-- OOP class for tools using metatables
-- Handles tool state (CanSwing, CanHarvest) and uses ToolSwing as a utility

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ToolSwing = require(ReplicatedStorage.Shared.ToolSwing)
local Dictionary = require(ReplicatedStorage.Shared.Dictionary)
local AlgaeUtils = require(ReplicatedStorage.Shared.AlgaeUtils)
local Packet = require(ReplicatedStorage.Shared.Packet)

export type Tool = {
	toolInstance: any, -- Roblox Tool instance (using any to avoid type conflict)
	toolName: string,
	canSwing: boolean,
	canHarvest: boolean,
	
	-- Methods
	update: (self: Tool, playerAlgae: number, playerBagCapacity: number) -> (),
	destroy: (self: Tool) -> (),
}

type ToolClass = {
	new: (toolInstance: any, toolName: string) -> Tool, -- Roblox Tool instance (using any to avoid type conflict)
}

local ToolModule = {} :: ToolClass
ToolModule.__index = ToolModule

local player = Players.LocalPlayer

-- Track player's algae and bag capacity (updated from StatsUpdate events)
local playerAlgae: number = 0
local playerBagCapacity: number = 50

-- Set up StatsUpdate listener to track player algae and bag capacity
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
statsUpdateEvent.OnClientEvent:Connect(function(payload: { Algae: number, Essence: number, BagCapacity: number? })
	if payload then
		playerAlgae = payload.Algae or 0
		playerBagCapacity = payload.BagCapacity or 50
	end
end)

-- Create a new Tool instance
function ToolModule.new(toolInstance: any, toolName: string): Tool
	local self = setmetatable({
		toolInstance = toolInstance,
		toolName = toolName,
		canSwing = true, -- Tool can always swing (animation)
		canHarvest = true, -- Tool can harvest (depends on bag capacity)
	}, ToolModule)
	
	-- Set up tool swing animation using ToolSwing utility
	local originalGrip = toolInstance.Grip
	local isSwinging = false
	local holding = false
	
	local function swingOnce()
		-- Tool can always swing (animation), regardless of bag capacity or algae presence
		if isSwinging then
			return
		end
		isSwinging = true
		
		-- Start swing animation immediately (before checking for algae/harvest)
		-- This ensures the tool always swings when activated
		ToolSwing.swing(toolInstance, toolName, originalGrip, function()
			isSwinging = false
		end)
		
		-- After starting the swing, check if we can harvest (separate from swing animation)
		local character = player.Character
		if character then
			-- Find the closest algae the player is standing in
			local closestAlgae = AlgaeUtils.findClosestAlgaePlayerIsIn(character)
			if closestAlgae then
				-- Check if player has bag space before harvesting
				-- Only harvest if bag is not at max capacity (canHarvest check)
				if self.canHarvest and playerAlgae < playerBagCapacity then
					-- Parse tier and calculate amount with multiplier
					local algaeTier = AlgaeUtils.parseAlgaeTier(closestAlgae.Name)
					print("[Harvest] ========== Tool Harvesting ==========")
					print("[Harvest] Algae name:", closestAlgae.Name)
					print("[Harvest] Parsed tier:", algaeTier)
					
					-- Calculate tier multiplier: ((tier+1)/2)x
					-- Tier 1 = 1x, Tier 2 = 1.5x, Tier 3 = 2x, Tier 4 = 2.5x, Tier 5 = 3x
					local tierMultiplier = (algaeTier + 1) / 2
					print("[Harvest] Tier multiplier (before floor):", tierMultiplier, "((tier+1)/2)")
					
					-- Apply tool harvest multiplier
					local toolData = Dictionary.Tool[toolName]
					if toolData then
						print("[Harvest] Tool:", toolName, "RawHarvest:", toolData.RawHarvest)
						-- Multiply tier multiplier by tool multiplier, then floor
						local algaeAmount = math.floor(tierMultiplier * toolData.RawHarvest)
						print("[Harvest] Calculated amount:", algaeAmount, "(tierMultiplier:", tierMultiplier, "* tool RawHarvest:", toolData.RawHarvest, "then floored)")
						
						-- Calculate actual amount that can be collected (respecting bag capacity)
						local actualAlgaeToCollect = math.min(algaeAmount, playerBagCapacity - playerAlgae)
						print("[Harvest] Actual amount to collect (respecting bag capacity):", actualAlgaeToCollect, "out of", algaeAmount)
						
						-- Send harvest packet with actual amount that can be collected
						local harvestEvent = remotes:WaitForChild("HarvestPacket")
						local packet = Packet.new(actualAlgaeToCollect, 0)
						harvestEvent:FireServer(packet)
						print("[Harvest] Sent harvest packet with:", actualAlgaeToCollect, "algae")
						
						-- Decrease algae height
						AlgaeUtils.decreaseAlgaeHeight(closestAlgae)
						
						-- Show algae text billboard with actual amount collected
						AlgaeUtils.showAlgaeText(closestAlgae, actualAlgaeToCollect)
						print("[Harvest] =====================================")
					end
				end
				-- If bag is full or no algae, tool still swings but doesn't harvest
			end
		end
	end
	
	local function startHoldLoop()
		task.spawn(function()
			while holding and self.toolInstance.Parent do
				swingOnce()
				local toolData = Dictionary.Tool[toolName]
				if toolData then
					task.wait(toolData.SwingSpeed)
				else
					task.wait(0.5)
				end
			end
		end)
	end
	
	toolInstance.Activated:Connect(function()
		-- Tool can always swing (canSwing is always true)
		holding = true
		startHoldLoop()
	end)
	
	toolInstance.Deactivated:Connect(function()
		holding = false
	end)
	
	return (self :: any) :: Tool
end

-- Update tool state (CanSwing, CanHarvest)
function ToolModule:update(playerAlgae: number, playerBagCapacity: number): ()
	-- Tool can always swing (animation), even when bag is full
	self.canSwing = true
	
	-- Tool can harvest only if bag is not at max capacity
	self.canHarvest = playerAlgae < playerBagCapacity
end

-- Destroy the tool (cleanup)
function ToolModule:destroy(): ()
	-- Cleanup if needed
end

return ToolModule

