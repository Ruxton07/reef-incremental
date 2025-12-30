-- Auto-equip a tool when the character spawns
-- Place a tool in StarterPack and it will be automatically equipped

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local character = script.Parent

-- Wait a frame for backpack to be ready
task.wait(0.1)

-- Find and equip the first tool in the player's backpack
local backpack = player:WaitForChild("Backpack")
local tools = backpack:GetChildren()

if #tools > 0 then
	local tool = tools[1]
	if tool:IsA("Tool") then
		tool.Parent = character
		-- Tool is equipped but not activated - player will activate it manually
	end
end
