-- Dictionary.Fish submodule
-- Stores configuration data for fish types

local Fish = {}

-- BrickFish configuration
Fish.BrickFish = {
	HarvestAmount = 1, -- Amount of algae collected per harvest (will be multiplied by tier multiplier)
	MoveSpeed = 15, -- Studs per second for fish movement
	RawCollectAmount = 1, -- Amount of algae each fish collects when harvesting (before tier multiplier)
	RawConvertAmount = 5, -- Amount of essence each fish collects when converting (before tier multiplier)
	HarvestingDuration = 4, -- Seconds fish spends harvesting
	CooldownDuration = 3, -- Seconds fish spends on cooldown after harvesting
	ConversionDuration = 1, -- Seconds fish spins at bubble before converting (used for rotation tween)
	AbilityToken = {
		TokenType = "BombToken",
		SpawnChance = 0.5, -- 50% chance to spawn when BrickFish completes a harvest
	},
}

table.freeze(Fish)

return Fish

