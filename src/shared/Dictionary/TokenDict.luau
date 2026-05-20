-- Dictionary.Token submodule
-- Stores configuration data for collectible ability tokens

local Token = {}

Token.BombToken = {
	Duration = 15, -- Seconds the token stays in the world before expiring
	CollectionRadius = 6, -- How close the player must be to collect the token
	EffectRadius = 14, -- Radius used to find nearby algae when the token pops
	CollectAmountPerAlgae = 1, -- Amount collected from each nearby algae part
	HeightOffset = 1.25, -- Visual offset above the spawn position
}

table.freeze(Token)

return Token
