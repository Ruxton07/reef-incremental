-- Server-side handler for harvest requests
-- Handles harvesting algae and converting it to essence
-- Uses SaveDataManager for all persistent data (Algae, Essence, etc.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local HarvestEvent = Remotes:WaitForChild("HarvestPacket")
local StatsUpdateEvent = Remotes:WaitForChild("StatsUpdate")

local HarvestHandler = require(ReplicatedStorage.Shared.HarvestHandler)
local SaveDataManager = require(script.Parent.SaveDataManager)
local PacketModule = require(ReplicatedStorage.Shared.Packet)
local Dictionary = require(ReplicatedStorage.Shared.Dictionary)

type Packet = PacketModule.Packet

-- Simple validation helper
local function isValidNumber(n: any): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < 1e9
end

HarvestEvent.OnServerEvent:Connect(function(player: Player, packet: Packet): ()
	-- Ensure player exists and has a character
	local character = player.Character
	if not character then
		return
	end
	-- Packet validation
    if not (typeof(packet) == "table"
        and isValidNumber(packet.Algae)
        and isValidNumber(packet.Essence)) then
        return
    end

	-- Check if this is a conversion packet (negative algae OR positive essence) - don't require coral touch
	local isConversionPacket = packet.Algae < 0 or packet.Essence > 0
	
	-- Check if this is a refund packet (positive algae, zero essence)
	-- Refunds happen when conversion stops (player walks off sanctuary or toggles conversion off)
	-- We allow refunds without coral touch since they're returning algae that was already collected
	local isRefundPacket = packet.Algae > 0 and packet.Essence == 0
	
	-- For non-conversion and non-refund packets, check physical contact with coral before awarding
	-- Normal harvesting requires touching coral, but conversion/refund packets don't
	if not isConversionPacket and not isRefundPacket then
		local touching = HarvestHandler.isPlayerTouchingCoral(character)
		if not touching then
			return
		end
    end

	-- TODO: Further validate packet?

	-- Get player's save data (persistent data from ProfileService)
	local saveData = SaveDataManager.getSaveData(player)
	if not saveData then
		-- Profile not loaded yet - ignore the packet
		warn("[Harvest] Received harvest packet for player " .. player.Name .. " but profile not loaded")
		return
	end
	
	-- Handle Algae changes (persistent, saved to DataStore)
	local algaeDelta = packet.Algae
	if algaeDelta ~= 0 then
		local currentAlgae = saveData.Algae or 0
		
		-- Get bag capacity to enforce limits
		local bagName = saveData.EquippedBag or "PaperBag"
		local bagData = Dictionary.Bag[bagName]
		local bagCapacity = bagData and bagData.Capacity or 50 -- Default to 50 if bag not found
		
		local newAlgae = currentAlgae + algaeDelta
		
		-- Prevent negative algae (can't go below 0)
		if newAlgae < 0 then
			newAlgae = 0
			algaeDelta = -currentAlgae -- Clamp to actual change applied
		end
		
		-- Enforce bag capacity limit (only when adding algae, not removing)
		if algaeDelta > 0 and newAlgae > bagCapacity then
			newAlgae = bagCapacity
			algaeDelta = bagCapacity - currentAlgae -- Clamp to actual change applied
		end
		
		saveData.Algae = newAlgae
	end
	
	-- Handle Essence changes (persistent, saved to DataStore)
	local essenceDelta = packet.Essence
	if essenceDelta ~= 0 then
		saveData.Essence = math.max(0, (saveData.Essence or 0) + essenceDelta)
	end
	
	-- Manually save if data changed (important persistent data)
	-- Auto-save will also handle this, but manual save ensures it's saved immediately
	if algaeDelta ~= 0 or essenceDelta ~= 0 then
		SaveDataManager.saveProfile(player)
	end
	
	-- Send updated stats to client
	SaveDataManager.sendStatsUpdate(player)
end)
