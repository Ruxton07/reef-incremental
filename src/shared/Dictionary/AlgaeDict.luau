-- Dictionary.Algae submodule
-- Stores configuration data for algae

local Algae = {}

Algae.InitialHeight = 2 -- Initial height of algae in studs
Algae.HeightDecrease = 0.33 -- Height decrease per harvest in studs
Algae.CollectionRadius = 25 -- Radius in studs for fish to search for algae

table.freeze(Algae)

return Algae

