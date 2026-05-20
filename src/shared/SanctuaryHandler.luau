-- SanctuaryHandler module
-- Handles collision detection for sanctuary bases

local SanctuaryHandler = {}

-- Get sanctuary hitbox part by sanctuary name
-- The hitbox should be a BasePart in the sanctuary model (e.g., "BaseHitbox")
function SanctuaryHandler.getSanctuaryHitbox(sanctuaryName: string): BasePart?
	local Workspace = game:GetService("Workspace")
	local sanctuariesFolder = Workspace:FindFirstChild("Sanctuaries")
	if not sanctuariesFolder then
		return nil
	end
	
	local sanctuary = sanctuariesFolder:FindFirstChild(sanctuaryName)
	if not sanctuary then
		return nil
	end
	
	-- Look for a hitbox part (could be named "BaseHitbox", "Hitbox", etc.)
	local hitbox = sanctuary:FindFirstChild("BaseHitbox")
	if not hitbox then
		hitbox = sanctuary:FindFirstChild("Hitbox")
	end
	
	if hitbox and hitbox:IsA("BasePart") then
		return hitbox
	end
	
	return nil
end

-- Check if player character's HumanoidRootPart is within the sanctuary hitbox
function SanctuaryHandler.isPlayerOnBase(character: Model, sanctuaryName: string): boolean
	if not character or not sanctuaryName then
		return false
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return false
	end
	
	-- Get the hitbox for this sanctuary
	local hitbox = SanctuaryHandler.getSanctuaryHitbox(sanctuaryName)
	if not hitbox then
		return false
	end
	
	-- Method 1: Use GetPartsInPart for reliable collision detection
	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {character}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	
	-- Check if HumanoidRootPart overlaps with the hitbox
	local overlapping = workspace:GetPartsInPart(humanoidRootPart, overlapParams)
			for _, part in ipairs(overlapping) do
		if part == hitbox then
					return true
				end
			end
	
	-- Method 2: Fallback to bounding box check if GetPartsInPart doesn't work
	local humanoidPosition = humanoidRootPart.Position
	local hitboxCFrame = hitbox.CFrame
	local hitboxSize = hitbox.Size
	
	-- Convert player position to hitbox's local space
	local localPosition = hitboxCFrame:PointToObjectSpace(humanoidPosition)
	
	-- Check if position is within hitbox bounds (with small tolerance)
	if math.abs(localPosition.X) <= (hitboxSize.X / 2) + 0.1
		and math.abs(localPosition.Y) <= (hitboxSize.Y / 2) + 0.1
		and math.abs(localPosition.Z) <= (hitboxSize.Z / 2) + 0.1 then
		return true
	end
	
	return false
end

-- Get sanctuary base part by sanctuary name (kept for backwards compatibility)
function SanctuaryHandler.getSanctuaryBase(sanctuaryName: string): BasePart?
	local Workspace = game:GetService("Workspace")
	local sanctuariesFolder = Workspace:FindFirstChild("Sanctuaries")
	if not sanctuariesFolder then
		return nil
	end
	
	local sanctuary = sanctuariesFolder:FindFirstChild(sanctuaryName)
	if not sanctuary then
		return nil
	end
	
	local base = sanctuary:FindFirstChild("Base")
	if base and base:IsA("BasePart") then
		return base
	end
	
	return nil
end

-- Get all sanctuary names from the Sanctuaries folder
function SanctuaryHandler.getAllSanctuaryNames(): { string }
	local Workspace = game:GetService("Workspace")
	local sanctuariesFolder = Workspace:FindFirstChild("Sanctuaries")
	if not sanctuariesFolder then
		return {}
	end
	
	local sanctuaryNames = {}
	for _, child in ipairs(sanctuariesFolder:GetChildren()) do
		if child:IsA("Model") or child:IsA("Folder") then
			table.insert(sanctuaryNames, child.Name)
		end
	end
	
	return sanctuaryNames
end

return SanctuaryHandler

