-- SanctuaryHandler module
-- Handles collision detection for sanctuary bases

local SanctuaryHandler = {}

-- Check if player character is touching a specific base part
function SanctuaryHandler.isPlayerOnBase(character: Model, basePart: BasePart): boolean
	if not character or not basePart then
		return false
	end
	
	-- R15 leg part names
	local legPartNames = {
		"LeftUpperLeg",
		"LeftLowerLeg",
		"LeftFoot",
		"RightUpperLeg",
		"RightLowerLeg",
		"RightFoot",
	}
	
	-- Use GetPartsInPart to check if player's leg parts are touching the base
	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {character}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	
	-- Check each leg part
	for _, partName in ipairs(legPartNames) do
		local legPart = character:FindFirstChild(partName)
		if legPart and legPart:IsA("BasePart") then
			local overlapping = workspace:GetPartsInPart(legPart, overlapParams)
			for _, part in ipairs(overlapping) do
				if part == basePart then
					return true
				end
			end
		end
	end
	
	return false
end

-- Get sanctuary base part by sanctuary name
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
	
	local base = sanctuary:FindFirstChild("base")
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

