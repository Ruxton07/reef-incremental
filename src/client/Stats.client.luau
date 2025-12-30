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
}

local container = main.Stats :: Frame

local function updateStats(payload: StatsPayload)
	if not payload then return end
	container.AlgaeContainer.algae.Text = string.format("Algae: %d", payload.Algae or 0)
	local essenceValue = payload.Essence or 0
	container.EssenceContainer.essence.Text = string.format("Essence: %d", essenceValue)
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")

statsUpdateEvent.OnClientEvent:Connect(function(payload: StatsPayload)
	updateStats(payload)
end)
