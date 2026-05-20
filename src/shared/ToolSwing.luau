-- ToolSwing module
-- Utility module for tool swing animations
-- Used by Tool OOP class for swing animation logic

local TweenService = game:GetService("TweenService")
local Dictionary = require(script.Parent.Dictionary)

local ToolSwing = {}

--[[
	Perform a swing animation on a tool
	This is a utility function that handles the animation only
	The caller is responsible for harvest logic
	
	Parameters:
		tool: The Tool instance to animate
		toolName: Name of the tool (e.g., "StudWand") to get config from Dictionary
		originalGrip: The original grip CFrame to return to
		onComplete: Optional callback when swing animation completes
]]
function ToolSwing.swing(tool: Tool, toolName: string, originalGrip: CFrame, onComplete: (() -> ())?): ()
	local toolData = Dictionary.Tool[toolName]
	if not toolData then
		if onComplete then
			onComplete()
		end
			return
		end
	
	local swungGrip = originalGrip * CFrame.Angles(math.rad(toolData.SwingAngle), 0, 0)
	-- Use Quart easing with Out direction for faster acceleration at start of swing
	local swingSpeed = toolData.SwingSpeed
		local tweenInfo = TweenInfo.new(
		swingSpeed / 2,
		Enum.EasingStyle.Quart,
			Enum.EasingDirection.Out
		)
		local tween1 = TweenService:Create(tool, tweenInfo, { Grip = swungGrip })
		tween1:Play()
		tween1.Completed:Connect(function()
		-- Use Quart easing with Out direction for faster acceleration when coming back
			local tweenInfo2 = TweenInfo.new(
			swingSpeed / 2,
			Enum.EasingStyle.Quart,
			Enum.EasingDirection.Out
			)
			local tween2 = TweenService:Create(tool, tweenInfo2, { Grip = originalGrip })
			tween2:Play()
			tween2.Completed:Connect(function()
			if onComplete then
				onComplete()
			end
		end)
	end)
end

return ToolSwing
