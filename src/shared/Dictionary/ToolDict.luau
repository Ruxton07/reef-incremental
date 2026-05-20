-- Dictionary.Tool submodule
-- Stores configuration data for tools

local Tool = {}

-- StudWand configuration
Tool.StudWand = {
	SwingSpeed = 0.5, -- Duration of swing in seconds
	SwingAngle = 90, -- Degrees to rotate
	RawHarvest = 2, -- Raw harvest amount (for tier 1)
}

table.freeze(Tool)

return Tool

