-- Server-only SanctuaryManager module
-- Stores sanctuary state in memory using metatables


export type Sanctuary = {
	SanctuaryName: string,
	Owner: Player?,
	BasePart: BasePart?,
	OwnerText: TextLabel?,
	
	-- Methods
	claim: (self: Sanctuary, player: Player) -> boolean,
	isClaimed: (self: Sanctuary) -> boolean,
	getOwner: (self: Sanctuary) -> Player?,
	updateUI: (self: Sanctuary) -> (),
}

type SanctuaryClass = {
	new: (sanctuaryName: string) -> Sanctuary?,
	get: (sanctuaryName: string) -> Sanctuary?,
	getAll: () -> { [string]: Sanctuary },
	_store: { [string]: Sanctuary },
}

local Sanctuary = {} :: SanctuaryClass
Sanctuary.__index = Sanctuary
Sanctuary._store = {}

-- Create a new Sanctuary instance
function Sanctuary.new(sanctuaryName: string): Sanctuary?
	local Workspace = game:GetService("Workspace")
	local sanctuariesFolder = Workspace:WaitForChild("Sanctuaries", 10)
	if not sanctuariesFolder then
		warn("Sanctuaries folder not found in Workspace")
		return nil
	end
	
	local sanctuaryModel = sanctuariesFolder:WaitForChild(sanctuaryName, 10)
	if not sanctuaryModel then
		warn("Sanctuary model not found: " .. sanctuaryName)
		return nil
	end
	
	local base = sanctuaryModel:WaitForChild("base", 10)
	if not base or not base:IsA("BasePart") then
		warn("Base part not found in sanctuary: " .. sanctuaryName)
		return nil
	end
	
	local baseUI = base:WaitForChild("BaseUI", 10)
	if not baseUI then
		warn("BaseUI not found in base for sanctuary: " .. sanctuaryName)
		return nil
	end
	
	local ownerText = baseUI:WaitForChild("SanctuaryOwner", 10)
	if not ownerText or not ownerText:IsA("TextLabel") then
		warn("SanctuaryOwner TextLabel not found in BaseUI for sanctuary: " .. sanctuaryName)
		return nil
	end
	
	local self = setmetatable({
		SanctuaryName = sanctuaryName,
		Owner = nil,
		BasePart = base,
		OwnerText = ownerText,
	}, Sanctuary)
	
	-- Initialize UI
	self:updateUI()
	
	return (self :: any) :: Sanctuary
end

-- Get Sanctuary for a sanctuary name (or create if doesn't exist)
function Sanctuary.get(sanctuaryName: string): Sanctuary?
	if not Sanctuary._store[sanctuaryName] then
		local newSanctuary = Sanctuary.new(sanctuaryName)
		if newSanctuary then
			Sanctuary._store[sanctuaryName] = newSanctuary
		else
			return nil
		end
	end
	return Sanctuary._store[sanctuaryName]
end

-- Get all sanctuaries
function Sanctuary.getAll(): { [string]: Sanctuary }
	return Sanctuary._store
end

-- Check if sanctuary is claimed
function Sanctuary:isClaimed(): boolean
	return self.Owner ~= nil
end

-- Get the owner of the sanctuary
function Sanctuary:getOwner(): Player?
	return self.Owner
end

-- Claim the sanctuary for a player
function Sanctuary:claim(player: Player): { boolean | string? }
	if self:isClaimed() then
		return {false, "Sanctuary already claimed"}
	end
	
	self.Owner = player
	self:updateUI()
	return {true, nil}
end

-- Update the UI to reflect current state
function Sanctuary:updateUI(): ()
	if not self.OwnerText then
		return
	end
	
	if self.Owner then
		self.OwnerText.Text = self.Owner.Name
	else
		self.OwnerText.Text = "Unclaimed"
	end
end

return Sanctuary

