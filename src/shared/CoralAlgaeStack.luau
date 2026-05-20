-- CoralAlgaeStack module
-- OOP class for managing a stack of AlgaeText billboards above an algae part
-- Uses metatables for object-oriented programming

local AlgaeText = require(script.Parent.AlgaeText)

export type CoralAlgaeStack = {
	algaePart: BasePart,
	stack: { AlgaeText.AlgaeText }, -- Array of AlgaeText objects (ordered by position)
	
	-- Methods
	getLowestAvailablePosition: (self: CoralAlgaeStack) -> number,
	addAlgaeText: (self: CoralAlgaeStack, algaeText: AlgaeText.AlgaeText) -> (),
	removeExpired: (self: CoralAlgaeStack) -> (),
	destroy: (self: CoralAlgaeStack) -> (),
}

type CoralAlgaeStackClass = {
	new: (algaePart: BasePart) -> CoralAlgaeStack,
	_getStackForAlgaePart: (algaePart: BasePart) -> CoralAlgaeStack,
	_stacks: { [BasePart]: CoralAlgaeStack },
}

local CoralAlgaeStack = {} :: CoralAlgaeStackClass
CoralAlgaeStack.__index = CoralAlgaeStack
CoralAlgaeStack._stacks = {} -- Map of algaePart -> CoralAlgaeStack

-- Create a new CoralAlgaeStack instance
function CoralAlgaeStack.new(algaePart: BasePart): CoralAlgaeStack
	local self = setmetatable({
		algaePart = algaePart,
		stack = {},
	}, CoralAlgaeStack)
	
	return (self :: any) :: CoralAlgaeStack
end

-- Get or create the stack for a specific algae part
function CoralAlgaeStack._getStackForAlgaePart(algaePart: BasePart): CoralAlgaeStack
	if not CoralAlgaeStack._stacks[algaePart] then
		CoralAlgaeStack._stacks[algaePart] = CoralAlgaeStack.new(algaePart)
	end
	return CoralAlgaeStack._stacks[algaePart]
end

-- Get the lowest available position in the stack
-- Returns the position number (0, 1, 2, etc.)
function CoralAlgaeStack:getLowestAvailablePosition(): number
	-- Remove expired items first
	self:removeExpired()
	
	-- Find the lowest available position
	-- Since positions don't move down when items expire, we need to find gaps
	local usedPositions: { [number]: boolean } = {}
	for _, algaeText in ipairs(self.stack) do
		if not algaeText.expired then
			usedPositions[algaeText.position] = true
		end
	end
	
	-- Find the first unused position (starting from 0)
	local position = 0
	while usedPositions[position] do
		position = position + 1
	end
	
	return position
end

-- Add an AlgaeText to the stack
function CoralAlgaeStack:addAlgaeText(algaeText: AlgaeText.AlgaeText): ()
	table.insert(self.stack, algaeText)
end

-- Remove expired AlgaeText objects from the stack array
function CoralAlgaeStack:removeExpired(): ()
	for i = #self.stack, 1, -1 do
		if self.stack[i].expired then
			table.remove(self.stack, i)
		end
	end
end

-- Destroy the stack and all its AlgaeText objects
function CoralAlgaeStack:destroy(): ()
	for _, algaeText in ipairs(self.stack) do
		algaeText:destroy()
	end
	self.stack = {}
	CoralAlgaeStack._stacks[self.algaePart] = nil
end

-- Export the getter function
CoralAlgaeStack.getStackForAlgaePart = CoralAlgaeStack._getStackForAlgaePart

return CoralAlgaeStack

