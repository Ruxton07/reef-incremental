-- GuiManager module
-- Centralized GUI update system
-- Provides updateGuis() function that can be called to refresh all GUIs

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")

local GuiManager = {}

--[[
	Format a number with comma separators (e.g., 1000000 -> "1,000,000")
]]
local function formatNumberWithCommas(num: number): string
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

-- Track current stats (cached from last StatsUpdate event)
local currentStats: {
	Algae: number,
	Essence: number,
	BagCapacity: number,
} = {
	Algae = 0,
	Essence = 0,
	BagCapacity = 50,
}

-- Cache GUI references for direct updates
local playerGui = player:WaitForChild("PlayerGui")
local main = playerGui:WaitForChild("Main")
local statsContainer = main:WaitForChild("Stats") :: Frame

-- Update stats cache when StatsUpdate event is received
statsUpdateEvent.OnClientEvent:Connect(function(payload: { Algae: number, Essence: number, BagCapacity: number? })
	if payload then
		currentStats.Algae = payload.Algae or 0
		currentStats.Essence = payload.Essence or 0
		currentStats.BagCapacity = payload.BagCapacity or 50
		
		-- Update GUIs immediately when stats are received
		GuiManager.updateGuis()
	end
end)

--[[
	Update all GUIs with current stats
	This function can be called manually to refresh all GUIs
	It directly updates all GUI elements with the cached stats
]]
function GuiManager.updateGuis(): ()
	-- Update Stats GUI (Algae and Essence)
	if statsContainer and statsContainer.Parent then
		local algaeContainer = statsContainer:FindFirstChild("AlgaeContainer")
		local essenceContainer = statsContainer:FindFirstChild("EssenceContainer")
		
		if algaeContainer then
			local algaeText = algaeContainer:FindFirstChild("algae")
			if algaeText and algaeText:IsA("TextLabel") then
				algaeText.Text = string.format("Algae: %s / %s", formatNumberWithCommas(currentStats.Algae), formatNumberWithCommas(currentStats.BagCapacity))
			end
		end
		
		if essenceContainer then
			local essenceText = essenceContainer:FindFirstChild("essence")
			if essenceText and essenceText:IsA("TextLabel") then
				essenceText.Text = string.format("Essence: %s", formatNumberWithCommas(currentStats.Essence))
			end
		end
	end
end

--[[
	Get current stats (for use by other modules)
]]
function GuiManager.getCurrentStats(): { Algae: number, Essence: number, BagCapacity: number }
	return currentStats
end

return GuiManager
