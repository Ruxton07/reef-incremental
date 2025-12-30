-- ToolSwing module
-- Usage: In a LocalScript under a Tool:
--   local ToolSwing = require(game.ReplicatedStorage.Shared.ToolSwing)
--   ToolSwing.init(script.Parent)

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HarvestHandler = require(ReplicatedStorage.Shared.HarvestHandler)
local Packet = require(ReplicatedStorage.Shared.Packet)

local ToolSwing = {}

-- Configuration
local SWING_SPEED = 0.5  -- Duration of swing in seconds
local SWING_ANGLE = 90    -- Degrees to rotate

function ToolSwing.init(tool: Tool): ()
	-- Validate input
	if not tool:IsA("Tool") then
		error("ToolSwing.init expects a Tool object")
	end

	-- Store the original grip
	local originalGrip = tool.Grip

	-- Track if currently swinging to prevent overlap
	local isSwinging = false
	local holding = false

	local function swingOnce()
		if isSwinging then
			return
		end
		isSwinging = true
		print("swing start")

		local player = Players.LocalPlayer
		if player and player.Character then
			local isTouching, _reefPart = HarvestHandler.isPlayerTouchingCoral(player.Character)
			if isTouching then
				print("harvesting")
				local remotes = ReplicatedStorage:WaitForChild("Remotes")
				local harvestEvent = remotes:WaitForChild("HarvestPacket")
				local packet = Packet.new(2, 1)
				harvestEvent:FireServer(packet)
			end
		end

		local swungGrip = originalGrip * CFrame.Angles(math.rad(SWING_ANGLE), 0, 0)
		-- Use Quart easing with Out direction for faster acceleration at start of swing
		local tweenInfo = TweenInfo.new(
			SWING_SPEED / 2,
			Enum.EasingStyle.Quart,
			Enum.EasingDirection.Out
		)
		local tween1 = TweenService:Create(tool, tweenInfo, { Grip = swungGrip })
		tween1:Play()
		tween1.Completed:Connect(function()
			-- Use Quart easing with Out direction for faster acceleration when coming back
			local tweenInfo2 = TweenInfo.new(
				SWING_SPEED / 2,
				Enum.EasingStyle.Quart,
				Enum.EasingDirection.Out
			)
			local tween2 = TweenService:Create(tool, tweenInfo2, { Grip = originalGrip })
			tween2:Play()
			tween2.Completed:Connect(function()
				isSwinging = false
			end)
		end)
	end

	local function startHoldLoop()
		task.spawn(function()
			while holding do
				swingOnce()
				task.wait(SWING_SPEED)
			end
		end)
	end

	tool.Activated:Connect(function()
		holding = true
		startHoldLoop()
	end)

	tool.Deactivated:Connect(function()
		holding = false
	end)
end

return ToolSwing
