-- HarvestHandler module
-- Checks if the player's character is touching any coral parts in the reef folder

local HarvestHandler = {}

-- Get the reef folder from Workspace
local function getReef(): Folder | Model | nil
	local Workspace = game:GetService("Workspace")
	local reef = Workspace:FindFirstChild("reef") or Workspace:FindFirstChild("Reef")
	if not reef then
		for _, child in ipairs(Workspace:GetChildren()) do
			if string.lower(child.Name) == "reef" then
				return child
			end
		end
	end
	return reef
end

-- Check if any part of the character is touching a coral in the reef
function HarvestHandler.isPlayerTouchingCoral(character: Model): (boolean, BasePart?)
	if not character then
        warn("No character provided, cannot Harvest")
		return false
	end

	local reef = getReef()
	if not reef then
        warn("No reef found in Workspace, cannot Harvest")
		return false
	end

	-- Get all reef parts (corals)
	local reefParts = {}
	for _, descendant in ipairs(reef:GetDescendants()) do
		if descendant:IsA("BasePart") then
			table.insert(reefParts, descendant)
		end
	end

	if #reefParts == 0 then
        warn("No reef parts found, cannot Harvest")
		return false
	end

	-- Check if any character part is touching any reef part
	-- Use GetPartsInPart with OverlapParams for reliable collision detection
	local overlapParams = OverlapParams.new()
	overlapParams.FilterDescendantsInstances = {character}
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	
	for _, characterPart in ipairs(character:GetDescendants()) do
		if characterPart:IsA("BasePart") then
			-- Get parts overlapping this character part
			local overlapping = workspace:GetPartsInPart(characterPart, overlapParams)
			for _, touchedPart in ipairs(overlapping) do
				-- Check if the touched part is in the reef
				for _, reefPart in ipairs(reefParts) do
					if touchedPart == reefPart then
						return true, reefPart
					end
				end
			end
		end
	end

	return false
end

return HarvestHandler
