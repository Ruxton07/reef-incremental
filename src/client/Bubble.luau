-- Bubble module
-- Creates Bubble objects using metatables for object-oriented programming

export type Bubble = {
	model: BasePart | Model, -- The bubble model in workspace
	level: number,
	
	-- Methods
	destroy: (self: Bubble) -> (),
}

type BubbleClass = {
	new: (model: BasePart | Model, level: number?) -> Bubble,
}

local Bubble = {} :: BubbleClass
Bubble.__index = Bubble

-- Create a new Bubble instance
function Bubble.new(model: BasePart | Model, level: number?): Bubble
	local self = setmetatable({
		model = model,
		level = level or 1,
	}, Bubble)
	
	return (self :: any) :: Bubble
end

-- Destroy the bubble (cleanup if needed)
function Bubble:destroy(): ()
	-- Bubble is just a wrapper, don't destroy the actual model
	-- This is here for consistency with other objects
end

return Bubble

