-- AlgaeUtils module
-- Shared utilities for algae operations (parsing, calculations, visual effects)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Coral = require(script.Parent.Coral)
local AlgaeText = require(script.Parent.AlgaeText)

local AlgaeUtils = {}

-- Parse algae tier from algae name (e.g., "GreenAlgae2" -> 2)
function AlgaeUtils.parseAlgaeTier(algaeName: string): number
	local tier = string.match(algaeName, "Algae(%d+)$")
	if tier then
		return tonumber(tier) or 1
	end
	return 1 -- Default to tier 1 if parsing fails
end

-- Calculate algae amount based on tier multiplier: ((tier+1)/2)x, floored
-- Tier 1 = 1x, Tier 2 = 1.5x, Tier 3 = 2x, Tier 4 = 2.5x, Tier 5 = 3x
function AlgaeUtils.calcRawTieredAlgae(tier: number): number
	return math.floor((tier + 1) / 2)
end

-- Get algae height from Coral object (for compatibility with existing code)
function AlgaeUtils.getAlgaeHeight(algaePart: BasePart): number
	local coral = Coral.getCoralForAlgaePart(algaePart)
	-- Convert coralHeight to physical height for compatibility
	-- Formula: 2.4 - (6 - coralHeight) * 0.4
	-- When coralHeight = 6: 2.4 - (6-6)*0.4 = 2.4 (max height)
	-- When coralHeight = 0: return 0 (special case)
	if coral.coralHeight <= 0 then
		return 0
	end
	return 2.4 - (6 - coral.coralHeight) * 0.4
end

-- Decrease algae height after harvest (uses Coral object)
function AlgaeUtils.decreaseAlgaeHeight(algaePart: BasePart): ()
	local coral = Coral.getCoralForAlgaePart(algaePart)
	coral:decreaseHeight()
end

-- Create and animate an algae text billboard (with stacking support)
function AlgaeUtils.showAlgaeText(algaePart: BasePart, amount: number): ()
	print("[AlgaeUtils] showAlgaeText called with amount:", amount, "for algae:", algaePart.Name)
	
	-- Get the template from ReplicatedStorage
	local vfxFolder = ReplicatedStorage:FindFirstChild("VFX")
	if not vfxFolder then
		warn("[AlgaeUtils] VFX folder not found in ReplicatedStorage")
		return
	end
	
	local template = vfxFolder:FindFirstChild("AlgaeText")
	if not template or not template:IsA("BillboardGui") then
		warn("[AlgaeUtils] AlgaeText template not found in ReplicatedStorage.VFX")
		return
	end
	
	-- Get or create the Coral for this algae part
	local coral = Coral.getCoralForAlgaePart(algaePart)
	local stack = coral:getStack()
	
	-- Get the lowest available position in the stack
	local position = stack:getLowestAvailablePosition()
	print("[AlgaeUtils] Got stack position:", position)
	
	-- Calculate the vertical offset: position 0 = 4 studs, position 1 = 8 studs, etc.
	local STACK_OFFSET_BASE = 4 -- Base offset for position 0
	local STACK_OFFSET_INCREMENT = 4 -- Each position adds this many studs
	local studsOffset = STACK_OFFSET_BASE + (position * STACK_OFFSET_INCREMENT)
	
	-- Clone the template
	local algaeBillboard = template:Clone()
	print("[AlgaeUtils] Cloned template, setting text...")
	
	-- Set the text to show the amount BEFORE parenting to ensure it's set correctly
	local textLabel = algaeBillboard:FindFirstChild("TextLabel")
	if textLabel and textLabel:IsA("TextLabel") then
		local textToShow = "+" .. tostring(amount)
		print("[AlgaeUtils] Setting TextLabel.Text to:", textToShow, "amount parameter:", amount)
		textLabel.Text = textToShow
		print("[AlgaeUtils] TextLabel.Text after setting:", textLabel.Text)
		print("[AlgaeUtils] Verifying textLabel exists and is valid:", textLabel, "Type:", typeof(textLabel))
	else
		warn("[AlgaeUtils] TextLabel not found in AlgaeText template. Children:", table.concat((function()
			local children = {}
			for _, child in ipairs(algaeBillboard:GetChildren()) do
				table.insert(children, child.Name .. " (" .. typeof(child) .. ")")
			end
			return children
		end)(), ", "))
	end
	
	-- Parent the billboard to the algae part with the calculated offset
	algaeBillboard.Adornee = algaePart
	algaeBillboard.StudsOffset = Vector3.new(0, studsOffset, 0)
	algaeBillboard.Parent = algaePart
	
	-- Create AlgaeText object and add it to the stack
	local algaeTextObj = AlgaeText.new(algaeBillboard, position)
	stack:addAlgaeText(algaeTextObj)
	
	-- Start with small size for pop effect
	local originalSize = algaeBillboard.Size
	algaeBillboard.Size = UDim2.new(0, 0, 0, 0)
	
	-- Create tween for size (pop into existence) - slower animation
	local sizeTween = TweenService:Create(
		algaeBillboard,
		TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = originalSize }
	)
	
	-- Create tween for size pop-out (reverse of pop-in) after a delay
	if textLabel then
		-- Start size tween immediately (pop effect)
		sizeTween:Play()
		
		-- Wait 2 seconds before tweening out (non-blocking)
		task.spawn(function()
			task.wait(2)
			
			-- Tween size back to 0 (reverse pop effect)
			local sizeTweenOut = TweenService:Create(
				algaeBillboard,
				TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In),
				{ Size = UDim2.new(0, 0, 0, 0) }
			)
			
			-- Start size tween out
			sizeTweenOut:Play()
			
			-- Clean up after size tween out completes
			sizeTweenOut.Completed:Connect(function()
				-- Mark as expired and destroy (this also removes it from the stack's active tracking)
				algaeTextObj:destroy()
			end)
		end)
	else
		-- If no text label, just do size tweens and clean up
		sizeTween:Play()
		sizeTween.Completed:Connect(function()
			task.spawn(function()
				task.wait(2)
				
				-- Tween size back to 0 (reverse pop effect)
				local sizeTweenOut = TweenService:Create(
					algaeBillboard,
					TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In),
					{ Size = UDim2.new(0, 0, 0, 0) }
				)
				
				sizeTweenOut:Play()
				sizeTweenOut.Completed:Connect(function()
					-- Mark as expired and destroy
					algaeTextObj:destroy()
				end)
			end)
		end)
	end
end

-- Find the closest algae part that the player is standing in
function AlgaeUtils.findClosestAlgaePlayerIsIn(character: Model): BasePart?
	if not character then
		return nil
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return nil
	end
	
	local reefsFolder = Workspace:FindFirstChild("Reefs")
	if not reefsFolder then
		return nil
	end
	
	-- Find all algae parts the player is touching
	local touchedAlgae: { BasePart } = {}
	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {character}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	
	-- Check each character part for overlapping algae
	for _, characterPart in ipairs(character:GetDescendants()) do
		if characterPart:IsA("BasePart") then
			local overlapping = workspace:GetPartsInPart(characterPart, overlapParams)
			for _, touchedPart in ipairs(overlapping) do
				if touchedPart:IsA("BasePart") then
					-- Check if it's an algae part (matches pattern <color>Algae<number>)
					local name = touchedPart.Name
					local match = string.match(name, "^%w+Algae%d+$")
					if match then
						-- Check if it's in a reef
						local parent = touchedPart.Parent
						while parent do
							if parent == reefsFolder then
								table.insert(touchedAlgae, touchedPart)
								break
							end
							parent = parent.Parent
						end
					end
				end
			end
		end
	end
	
	if #touchedAlgae == 0 then
		return nil
	end
	
	-- Find the closest algae to the player's HumanoidRootPart
	local closestAlgae: BasePart? = nil
	local closestDistance: number = math.huge
	local playerPosition = humanoidRootPart.Position
	
	for _, algae in ipairs(touchedAlgae) do
		local distance = (algae.Position - playerPosition).Magnitude
		if distance < closestDistance then
			closestDistance = distance
			closestAlgae = algae
		end
	end
	
	return closestAlgae
end

return AlgaeUtils

