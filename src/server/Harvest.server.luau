-- Server-side handler for harvest requests

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local HarvestEvent = Remotes:WaitForChild("HarvestPacket")

local HarvestHandler = require(ReplicatedStorage.Shared.HarvestHandler)
local UserData = require(script.Parent.UserData)
local PacketModule = require(ReplicatedStorage.Shared.Packet)

type Packet = PacketModule.Packet

-- Initialize player data on join
Players.PlayerAdded:Connect(function(player: Player): ()
	UserData.init(player)
end)

-- Simple validation helper (currently unused but available for future validation)
local function isValidNumber(n: any): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < 1e9
end

HarvestEvent.OnServerEvent:Connect(function(player: Player, packet: Packet): ()
	-- Ensure player exists and has a character
	local character = player.Character
	if not character then
		return
	end

	-- Check physical contact with coral before awarding
	local touching = HarvestHandler.isPlayerTouchingCoral(character)
	if not touching then
		return
	end

    if not (typeof(packet) == "table"
        and isValidNumber(packet.Algae)
        and isValidNumber(packet.Essence)) then
        return
    end

	-- TODO: Further validate packet?

	-- Apply to server-backed user data
	UserData.addHarvest(player, packet.Algae, packet.Essence)
end)
