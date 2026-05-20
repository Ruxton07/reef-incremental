-- BagDict module
-- Stores bag-related constants (capacities, etc.)

local BagDict = {}

-- Bag capacities
BagDict.PaperBag = {
	Capacity = 50,
}

table.freeze(BagDict)

return BagDict

