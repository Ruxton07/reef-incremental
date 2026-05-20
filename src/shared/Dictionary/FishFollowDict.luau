-- Dictionary.FishFollow submodule
-- Stores configuration data for fish following behavior

local FishFollow = {}

FishFollow.RadiusMin = 2 -- Minimum radius in studs
FishFollow.RadiusMax = 8 -- Maximum radius in studs
FishFollow.ZMin = -1 -- Minimum Z offset
FishFollow.ZMax = 1 -- Maximum Z offset
FishFollow.RotationTweenDuration = 0.25 -- Duration for rotation tween in seconds
FishFollow.StillSpotUpdateInterval = 5 -- Update spot every 5 seconds when still
FishFollow.MovementCheckInterval = 0.1 -- Check movement every 0.1 seconds

table.freeze(FishFollow)

return FishFollow

