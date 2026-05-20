-- Coral module
-- OOP class for coral squares (algae parts) in reefs
-- Uses metatables for object-oriented programming

local CoralAlgaeStack = require(script.Parent.CoralAlgaeStack)

export type Coral = {
	algaePart: BasePart, -- The physical algae part in workspace
	coralHeight: number, -- Logical height of the coral (default 6)
	harvestable: boolean, -- Whether the coral can be harvested (false when coralHeight <= 0)
	stack: CoralAlgaeStack.CoralAlgaeStack, -- The stack for AlgaeText billboards
	_regenerationActive: boolean, -- Whether regeneration loop is active
	
	-- Methods
	setCoralHeight: (self: Coral, newHeight: number) -> (),
	decreaseHeight: (self: Coral) -> (),
	getStack: (self: Coral) -> CoralAlgaeStack.CoralAlgaeStack,
	destroy: (self: Coral) -> (),
}

type CoralClass = {
	new: (algaePart: BasePart) -> Coral,
	getCoralForAlgaePart: (algaePart: BasePart) -> Coral,
	_corals: { [BasePart]: Coral },
}

local Coral = {} :: CoralClass
Coral.__index = Coral
Coral._corals = {} -- Map of algaePart -> Coral

-- Default coral height
local DEFAULT_CORAL_HEIGHT = 6
local REGENERATION_INTERVAL = 3 -- Seconds between regeneration
local REGENERATION_AMOUNT = 1 -- Amount of coralHeight to regen each interval

-- Formula to convert coralHeight to physical height: 2.4 - (6 - coralHeight) * 0.4
-- When coralHeight = 6: 2.4 - (6-6)*0.4 = 2.4 - 0 = 2.4 (initial height)
-- When coralHeight = 0: return 0 (special case)
-- Each increment of coralHeight changes physical height by 0.4
local function coralHeightToPhysicalHeight(coralHeight: number): number
	return coralHeight <= 0 and 0 or 2.4 - (6 - coralHeight) * 0.4
end

-- Create a new Coral instance
function Coral.new(algaePart: BasePart): Coral
	local stack = CoralAlgaeStack.getStackForAlgaePart(algaePart)
	
	local self = setmetatable({
		algaePart = algaePart,
		coralHeight = DEFAULT_CORAL_HEIGHT,
		harvestable = true,
		stack = stack,
		_regenerationActive = true,
	}, Coral)
	
	-- Initialize physical height based on default coralHeight
	self:setCoralHeight(DEFAULT_CORAL_HEIGHT)
	
	-- Start regeneration loop
	self:_startRegeneration()
	
	return (self :: any) :: Coral
end

-- Set the coral height (updates both logical and physical height)
function Coral:setCoralHeight(newHeight: number): ()
	self.coralHeight = math.max(0, newHeight)
	
	-- Update harvestable state
	self.harvestable = self.coralHeight > 0
	
	-- Get current size and position before changing
	local currentSize = self.algaePart.Size
	local oldPhysicalHeight = currentSize.Y
	local currentPosition = self.algaePart.Position
	
	-- Calculate new physical height using the formula
	local physicalHeight = coralHeightToPhysicalHeight(self.coralHeight)
	
	-- Update size
	self.algaePart.Size = Vector3.new(currentSize.X, physicalHeight, currentSize.Z)
	
	-- Adjust position to keep bottom flush with ground
	-- When a part's size changes, it shrinks/expands around its center
	-- To keep the bottom at the same Y level, we need to move the part down by half the height difference
	local heightDifference = oldPhysicalHeight - physicalHeight
	local newPosition = Vector3.new(
		currentPosition.X,
		currentPosition.Y - (heightDifference / 2), -- Move down by half the height difference to keep bottom flush
		currentPosition.Z
	)
	self.algaePart.Position = newPosition
	
	-- Hide part and decal when height is 0
	self.algaePart.Transparency = physicalHeight <= 0 and 1 or 0
	
	-- Hide/show Decal when coralHeight is 0 or physicalHeight is 0
	local decal = self.algaePart:FindFirstChild("Decal")
	if decal and decal:IsA("Decal") then
		-- Hide decal when coralHeight is 0 (or physicalHeight is 0)
		local shouldHide = self.coralHeight <= 0 or physicalHeight <= 0
		decal.Transparency = shouldHide and 1 or 0
	end
end

-- Decrease the coral height by 1 (called when harvested)
function Coral:decreaseHeight(): ()
	self:setCoralHeight(self.coralHeight - 1)
end

-- Get the coral's AlgaeText stack
function Coral:getStack(): CoralAlgaeStack.CoralAlgaeStack
	return self.stack
end

-- Start regeneration loop (private method)
function Coral:_startRegeneration(): ()
	self._regenerationActive = true
	
	-- Start regeneration loop in a separate task
	task.spawn(function()
		while self._regenerationActive do
			task.wait(REGENERATION_INTERVAL)
			
			-- Only continue if regeneration is still active and coral still exists
			if not self._regenerationActive then
				break
			end
			
			-- Only regen if not at max height
			if self.coralHeight < DEFAULT_CORAL_HEIGHT then
				self:setCoralHeight(self.coralHeight + REGENERATION_AMOUNT)
			end
		end
	end)
end

-- Destroy the coral (cleanup)
function Coral:destroy(): ()
	-- Stop regeneration
	self._regenerationActive = false
	
	self.stack:destroy()
	Coral._corals[self.algaePart] = nil
end

-- Get or create the Coral for a specific algae part
function Coral.getCoralForAlgaePart(algaePart: BasePart): Coral
	if not Coral._corals[algaePart] then
		Coral._corals[algaePart] = Coral.new(algaePart)
	end
	return Coral._corals[algaePart]
end

return Coral

