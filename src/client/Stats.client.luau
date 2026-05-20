-- Simple HUD for showing Algae and Essence
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local main = player:WaitForChild("PlayerGui"):WaitForChild("Main")
main.ResetOnSpawn = false
main.IgnoreGuiInset = true

type StatsPayload = {
	Algae: number,
	Essence: number,
	BagCapacity: number?,
}

local container = main.Stats :: Frame

--[[
	Format a number with comma separators (e.g., 1000000 -> "1,000,000")
]]
local function formatNum(num: number): string
	local formatted = tostring(num)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return formatted
end

local function updateStats(payload: StatsPayload)
	if not payload then return end
	local algaeValue = payload.Algae or 0
	local bagCapacity = payload.BagCapacity or 50 -- Default to 50 if not provided
	container.AlgaeContainer.algae.Text = string.format("Algae: %s / %s", formatNum(algaeValue), formatNum(bagCapacity))
	local essenceValue = payload.Essence or 0
	container.EssenceContainer.essence.Text = string.format("Essence: %s", formatNum(essenceValue))
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")

-- Initialize GUI with default values on load
updateStats({ Algae = 0, Essence = 0, BagCapacity = 50 })

statsUpdateEvent.OnClientEvent:Connect(function(payload: StatsPayload)
	updateStats(payload)
end)
