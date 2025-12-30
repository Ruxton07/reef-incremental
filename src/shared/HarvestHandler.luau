-- HarvestHandler module
-- Checks if the player's character is touching any coral/algae parts in the reef

local HarvestHandler = {}

-- Check if any part of the character is touching a coral/algae in the reef
function HarvestHandler.isPlayerTouchingCoral(character: Model): (boolean, BasePart?)
	if not character then
        warn("No character provided, cannot Harvest")
		return false
	end

	local Workspace = game:GetService("Workspace")
	local reefsFolder = Workspace:FindFirstChild("Reefs")
	if not reefsFolder then
        warn("No Reefs folder found in Workspace, cannot Harvest")
		return false
	end

	-- Get all reef parts (corals and algae) from all reefs
	local reefParts = {}
	for _, reef in ipairs(reefsFolder:GetChildren()) do
		if reef:IsA("Folder") or reef:IsA("Model") then
			-- Get all BaseParts from the reef (excluding ReefHitbox)
			for _, descendant in ipairs(reef:GetDescendants()) do
				if descendant:IsA("BasePart") and descendant.Name ~= "ReefHitbox" then
					table.insert(reefParts, descendant)
				end
			end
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
