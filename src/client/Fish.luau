-- Fish module
-- Creates Fish objects using metatables for object-oriented programming

local Bubble = require(script.Parent.Bubble)

export type Bubble = Bubble.Bubble
export type FishState = "idle" | "migrating" | "harvesting" | "cooldown" | "collecting" | "returning" | "converting"

export type Fish = {
	model: Model,
	fishType: string,
	targetPosition: Vector3?,
	relativeRadius: number?,
	relativeTheta: number?,
	relativeYOffset: number?,

	-- Timing fields for position updates:
	-- nextStillSpotUpdate: Timestamp for when fish should get next target position (with random 3-7s offset to stagger fish movements)
	nextStillSpotUpdate: number,

	-- Rotation tween fields:
	-- targetRotationCFrame: Target CFrame the fish should rotate towards
	-- rotationStartTime: Timestamp when current rotation tween started (used to calculate interpolation progress)
	-- rotationStartCFrame: CFrame the fish had when rotation tween started (used as start point for interpolation)
	targetRotationCFrame: CFrame?,
	rotationStartTime: number?,
	rotationStartCFrame: CFrame?,
    
	basePosition: Vector3?, -- Stable base position for bobbing (set when fish reaches destination)
	
	-- State fields:
	-- state: Current state of the fish (idle, migrating, harvesting, cooldown, collecting, returning, converting)
	-- stateStartTime: Timestamp when current state started
	-- stateEndTime: Timestamp when current state should end
	-- targetAlgae: The algae part the fish is migrating to/harvesting from
	-- approachDirection: The direction vector the fish was swimming from when it reached the algae (for 45-degree angle positioning)
	state: FishState,
	stateStartTime: number?,
	stateEndTime: number?,
	targetAlgae: BasePart?,
	approachDirection: Vector3?,
	
	-- Algae conversion fields:
	-- storedAlgae: Amount of algae stored by the fish (for conversion to essence)
	-- bubble: The bubble associated with this fish
	storedAlgae: number,
	bubble: Bubble?,
	
	-- Methods
	update: (self: Fish, deltaTime: number, currentTime: number, humanoidRootPart: BasePart, isPlayerMoving: boolean, wasPlayerMoving: boolean, getRandomCylinderPositionRelativeToPlayer: () -> (Vector3?, number?, number?, number?), getPositionFromCylindrical: (Vector3, number, number, number) -> Vector3, getAlgaeHeight: (BasePart) -> number, FISH_SPEED: number, ROTATION_TWEEN_DURATION: number, STILL_SPOT_UPDATE_INTERVAL: number) -> (),
	setState: (self: Fish, newState: FishState, currentTime: number, duration: number?) -> (),
	destroy: (self: Fish) -> (),
}

type FishClass = {
	new: (model: Model, fishType: string, initialPosition: Vector3?, initialRadius: number?, initialTheta: number?, initialYOffset: number?, currentTime: number, bubble: Bubble?) -> Fish,
}

local Fish = {} :: FishClass
Fish.__index = Fish

-- Bobbing animation constants
local BOB_AMPLITUDE: number = 1  -- How much to bob up and down (in studs)
local BOB_SPEED: number = 0.5 -- Speed of bobbing (radians per second) - slower for smoother motion

-- Create a new Fish instance
function Fish.new(model: Model, fishType: string, initialPosition: Vector3?, initialRadius: number?, initialTheta: number?, initialYOffset: number?, currentTime: number, bubble: Bubble?): Fish
	-- Calculate random offset for first update
    -- 5 - 2 + 4*math.random() = 3 + 4*math.random() gives 3 to 7
	local randomOffset = 4 * math.random() -- 0 to 4
	local firstUpdateDelay = 3 + randomOffset -- 3 to 7 seconds
	
	local self = setmetatable({
		model = model,
		fishType = fishType,
		targetPosition = initialPosition,
		relativeRadius = initialRadius,
		relativeTheta = initialTheta,
		relativeYOffset = initialYOffset,
		nextStillSpotUpdate = currentTime + firstUpdateDelay,
		targetRotationCFrame = nil,
		rotationStartTime = nil,
		rotationStartCFrame = nil,
		basePosition = nil, -- Will be set when fish reaches destination
		state = "idle" :: FishState,
		stateStartTime = nil,
		stateEndTime = nil,
		targetAlgae = nil,
		approachDirection = nil,
		storedAlgae = 0,
		bubble = bubble,
	}, Fish)
	
	return (self :: any) :: Fish
end

-- Update fish position and rotation
function Fish:update(deltaTime: number, currentTime: number, humanoidRootPart: BasePart, isPlayerMoving: boolean, wasPlayerMoving: boolean, getRandomCylinderPositionRelativeToPlayer: () -> (Vector3?, number?, number?, number?), getPositionFromCylindrical: (Vector3, number, number, number) -> Vector3, getAlgaeHeight: (BasePart) -> number, FISH_SPEED: number, ROTATION_TWEEN_DURATION: number, STILL_SPOT_UPDATE_INTERVAL: number): ()
	if not self.model.Parent then
		return -- Fish was removed
	end
	
	-- Handle migrating and harvesting states
	if self.state == "migrating" then
		-- Fish is migrating to algae - move towards targetAlgae
		if self.targetAlgae and self.targetAlgae.Parent then
			local algaePosition = self.targetAlgae.Position
			-- Get current algae height and position fish at that height above algae
			local algaeHeight = getAlgaeHeight(self.targetAlgae)
			local targetPos = algaePosition + Vector3.new(0, algaeHeight, 0)
			
			local currentCFrame = self.model:GetPivot()
			local currentPosition = currentCFrame.Position
			local direction = (targetPos - currentPosition)
			local distance = direction.Magnitude
			
			if distance > 0.1 then
				-- Move towards algae
				local moveDistance = math.min(FISH_SPEED * deltaTime, distance)
				local newPosition = currentPosition + direction.Unit * moveDistance
				
				-- Face towards target
				local lookDirection = direction.Unit
				local targetCFrame = CFrame.lookAt(newPosition, newPosition + lookDirection) * CFrame.Angles(0, math.rad(90), 0)
				self.model:PivotTo(targetCFrame)
			end
			-- Note: Transition to harvesting is handled by FishManager when distance <= 0.1
		end
		return -- Skip normal movement logic when migrating
	elseif self.state == "harvesting" then
		-- Fish is harvesting - position offset from algae center at 45-degree angle
		if self.targetAlgae and self.targetAlgae.Parent then
			local algaePosition = self.targetAlgae.Position
			
			-- Get current algae height
			local algaeHeight = getAlgaeHeight(self.targetAlgae)
			
			-- Calculate horizontal offset based on approach direction
			-- For 45-degree angle: horizontal offset equals vertical offset (tan(45) = 1)
			-- But we'll use a smaller multiplier to reduce the offset
			local OFFSET_MULTIPLIER = 0.5 -- Reduce offset to half the height
			local horizontalOffset: Vector3
			if self.approachDirection then
				-- Normalize the horizontal direction and scale to match algae height (reduced)
				local horizontalDir = Vector3.new(self.approachDirection.X, 0, self.approachDirection.Z)
				if horizontalDir.Magnitude > 0 then
					horizontalOffset = horizontalDir.Unit * (algaeHeight * OFFSET_MULTIPLIER) -- Reduced horizontal offset
				else
					-- Fallback: use a default direction if approach direction is invalid
					horizontalOffset = Vector3.new(algaeHeight * OFFSET_MULTIPLIER, 0, 0)
				end
			else
				-- Fallback: use a default direction if approach direction wasn't set
				horizontalOffset = Vector3.new(algaeHeight * OFFSET_MULTIPLIER, 0, 0)
			end
			
			-- Position fish at algae height above algae center, offset horizontally
			local harvestPosition = algaePosition + Vector3.new(0, algaeHeight, 0) + horizontalOffset
			
			-- Calculate direction from fish to algae (for 45-degree angle look)
			local lookDirection = (algaePosition - harvestPosition).Unit
			
			-- Face towards the algae at 45-degree angle (with rotation tween)
			local targetCFrame = CFrame.lookAt(harvestPosition, harvestPosition + lookDirection) * CFrame.Angles(0, math.rad(90), 0)
			
			-- Use rotation tween system for smooth rotation
			local currentCFrame = self.model:GetPivot()
			local isTweenActive = self.targetRotationCFrame ~= nil and self.rotationStartTime ~= nil and self.rotationStartCFrame ~= nil
			
			if not isTweenActive or self.targetRotationCFrame ~= targetCFrame then
				-- Start new rotation tween
				self.targetRotationCFrame = targetCFrame
				self.rotationStartTime = currentTime
				self.rotationStartCFrame = currentCFrame
			end
			
			-- Interpolate rotation
			if self.targetRotationCFrame and self.rotationStartTime and self.rotationStartCFrame then
				local elapsed = currentTime - self.rotationStartTime
				if elapsed < ROTATION_TWEEN_DURATION then
					local progress = elapsed / ROTATION_TWEEN_DURATION
					-- Use smooth easing
					local easedProgress = progress * progress * (3 - 2 * progress) -- Smoothstep
					local interpolatedCFrame = self.rotationStartCFrame:Lerp(self.targetRotationCFrame, easedProgress)
					self.model:PivotTo(interpolatedCFrame)
				else
					-- Tween complete
					self.model:PivotTo(self.targetRotationCFrame)
					self.targetRotationCFrame = nil
					self.rotationStartTime = nil
					self.rotationStartCFrame = nil
				end
			end
		end
		return -- Skip normal movement logic when harvesting
	elseif self.state == "collecting" then
		-- Fish is flying to player's HumanoidRootPart to collect algae
		local targetPos = humanoidRootPart.Position
		
		local currentCFrame = self.model:GetPivot()
		local currentPosition = currentCFrame.Position
		local direction = (targetPos - currentPosition)
		local distance = direction.Magnitude
		
		if distance > 0.5 then
			-- Move towards player
			local moveDistance = math.min(FISH_SPEED * deltaTime, distance)
			local newPosition = currentPosition + direction.Unit * moveDistance
			
			-- Face towards target
			local lookDirection = direction.Unit
			local targetCFrame = CFrame.lookAt(newPosition, newPosition + lookDirection) * CFrame.Angles(0, math.rad(90), 0)
			self.model:PivotTo(targetCFrame)
		end
		-- Note: Transition to returning is handled by FishManager when distance <= 0.5
		return -- Skip normal movement logic when collecting
	elseif self.state == "returning" then
		-- Fish is swimming back to its bubble
		if self.bubble then
			local bubbleModel = self.bubble.model
			local bubblePosition: Vector3
			if bubbleModel:IsA("BasePart") then
				bubblePosition = bubbleModel.Position
			elseif bubbleModel:IsA("Model") then
				bubblePosition = bubbleModel:GetPivot().Position
			else
				-- Invalid bubble, go back to idle
				self:setState("idle", currentTime, nil)
				return
			end
			
			local currentCFrame = self.model:GetPivot()
			local currentPosition = currentCFrame.Position
			local direction = (bubblePosition - currentPosition)
			local distance = direction.Magnitude
			
			if distance > 0.5 then
				-- Move towards bubble
				local moveDistance = math.min(FISH_SPEED * deltaTime, distance)
				local newPosition = currentPosition + direction.Unit * moveDistance
				
				-- Face towards target
				local lookDirection = direction.Unit
				local targetCFrame = CFrame.lookAt(newPosition, newPosition + lookDirection) * CFrame.Angles(0, math.rad(90), 0)
				self.model:PivotTo(targetCFrame)
			end
			-- Note: Transition to converting is handled by FishManager when distance <= 0.5
		else
			-- No bubble, go back to idle
			self:setState("idle", currentTime, nil)
		end
		return -- Skip normal movement logic when returning
	elseif self.state == "converting" then
		-- Fish is at bubble, spinning around Y axis for 3 seconds
		if self.bubble then
			local bubbleModel = self.bubble.model
			local bubblePosition: Vector3
			if bubbleModel:IsA("BasePart") then
				bubblePosition = bubbleModel.Position
			elseif bubbleModel:IsA("Model") then
				bubblePosition = bubbleModel:GetPivot().Position
			else
				-- Invalid bubble, go back to idle
				self:setState("idle", currentTime, nil)
				return
			end
			
			-- Rotate around Y axis (spin in XZ plane)
			-- Calculate rotation based on elapsed time since state started
			if self.stateStartTime then
				local elapsed = currentTime - self.stateStartTime
				local spinSpeed = 2 * math.pi -- One full rotation per second
				local yRotation = elapsed * spinSpeed
				
				-- Create rotation around Y axis
				local spinRotation = CFrame.Angles(0, yRotation, 0)
				
				-- Combine with original rotation (preserve the 90-degree correction)
				local baseRotation = CFrame.Angles(0, math.rad(90), 0)
				local finalRotation = spinRotation * baseRotation
				
				-- Apply position and rotation
				self.model:PivotTo(CFrame.new(bubblePosition) * finalRotation)
			else
				-- Fallback: just position at bubble
				self.model:PivotTo(CFrame.new(bubblePosition) * CFrame.Angles(0, math.rad(90), 0))
			end
		else
			-- No bubble, go back to idle
			self:setState("idle", currentTime, nil)
		end
		return -- Skip normal movement logic when converting
	end
	
	-- Get or update target position (for idle state)
	local targetPosition: Vector3?
	if isPlayerMoving then
		-- When player starts moving, set basePosition to current position (including bobbing) to prevent jerking
		if not wasPlayerMoving and self.basePosition then
			-- Player just started moving - capture current position (including bobbing offset)
			local currentCFrame = self.model:GetPivot()
			self.basePosition = currentCFrame.Position
		end
		
		-- When moving, maintain the relative position (radius, theta, y) with respect to player
		-- This prevents jerking by keeping the same relative position
		if self.relativeRadius and self.relativeTheta and self.relativeYOffset then
			targetPosition = getPositionFromCylindrical(
				humanoidRootPart.Position,
				self.relativeRadius,
				self.relativeTheta,
				self.relativeYOffset
			)
		else
			-- Fallback: generate new position and store relative coordinates
			local pos, radius, theta, yOffset = getRandomCylinderPositionRelativeToPlayer()
			targetPosition = pos
			self.relativeRadius = radius
			self.relativeTheta = theta
			self.relativeYOffset = yOffset
		end
	else
		-- When still, update target at random intervals (5 +/- 2*random seconds)
		if currentTime >= self.nextStillSpotUpdate then
			local pos, radius, theta, yOffset = getRandomCylinderPositionRelativeToPlayer()
			targetPosition = pos
			self.relativeRadius = radius
			self.relativeTheta = theta
			self.relativeYOffset = yOffset
			
			-- Clear base position so it gets reset when fish reaches new destination
			self.basePosition = nil
			
			-- Calculate next update time with random offset (5 +/- 2*random, so 3 to 7 seconds)
			local randomOffset = 4 * math.random() -- 0 to 4
			local nextUpdateDelay = 3 + randomOffset -- 3 to 7 seconds
			self.nextStillSpotUpdate = currentTime + nextUpdateDelay
		else
			-- Use existing target position, but only recalculate if fish hasn't reached destination yet
			-- If fish is at destination (has basePosition), lock targetPosition to basePosition to prevent jitter
			if self.basePosition then
				-- Fish is at destination - lock target to base position (no recalculation)
				-- This prevents targetPosition from drifting due to cylindrical coordinate recalculation
				targetPosition = self.basePosition
			elseif self.relativeRadius and self.relativeTheta and self.relativeYOffset then
				-- Fish is still moving - recalculate target from relative coordinates
				targetPosition = getPositionFromCylindrical(
					humanoidRootPart.Position,
					self.relativeRadius,
					self.relativeTheta,
					self.relativeYOffset
				)
			else
				targetPosition = self.targetPosition
			end
		end
	end
	
	if targetPosition then
		-- Move fish towards target position
		local currentCFrame = self.model:GetPivot()
		local currentPositionRaw = currentCFrame.Position
		
		-- If fish is at destination (has basePosition), use basePosition for distance check
		-- This prevents bobbing from interfering with the distance calculation
		local currentPosition = self.basePosition or currentPositionRaw
		
		-- Check distance to target
		local direction = (targetPosition - currentPosition)
		local distance = direction.Magnitude
		
		if distance > 0.1 then
			-- Fish is moving to target - normal movement logic
			if self.basePosition then
				-- Clear base position when starting to move to new target
				self.basePosition = nil
			end
			-- Move fish towards target
			local moveDistance = math.min(FISH_SPEED * deltaTime, distance)
			local newPosition = currentPosition + direction.Unit * moveDistance
			
			-- Make fish look towards the target position with smooth rotation
			local lookDirection = direction.Unit
			if lookDirection.Magnitude > 0 then
				local baseCFrame = CFrame.lookAt(newPosition, newPosition + lookDirection)
				-- Apply a 90-degree rotation around Y axis to correct the fish's forward direction
				-- The fish model's forward is along X axis instead of -Z axis
				local targetCFrame = baseCFrame * CFrame.Angles(0, math.rad(90), 0)
				
				-- Check if we need to start a new rotation tween
				local isTweenActive = self.targetRotationCFrame ~= nil and self.rotationStartTime ~= nil and self.rotationStartCFrame ~= nil
				local needsNewTween = false
				
				if not isTweenActive then
					-- No tween active, check if we should start one
					local currentLook = currentCFrame.LookVector
					local targetLook = targetCFrame.LookVector
					-- Only start a tween if the direction has changed significantly (increased threshold)
					if (currentLook - targetLook).Magnitude > 0.1 then
						needsNewTween = true
					end
				else
					-- Tween is active, check if target has changed significantly
					local currentTargetLook = self.targetRotationCFrame.LookVector
					local newTargetLook = targetCFrame.LookVector
					-- Only restart if the direction has changed significantly (increased threshold)
					if (currentTargetLook - newTargetLook).Magnitude > 0.15 then
						needsNewTween = true
					else
						-- Smoothly update the target rotation without restarting
						-- This allows the tween to adapt to gradual direction changes
						self.targetRotationCFrame = targetCFrame
					end
				end
				
				if needsNewTween then
					-- Start new rotation tween
					self.targetRotationCFrame = targetCFrame
					self.rotationStartTime = currentTime
					self.rotationStartCFrame = currentCFrame
				end
				
				-- Interpolate rotation if tween is active
				if self.targetRotationCFrame and self.rotationStartTime and self.rotationStartCFrame then
					local elapsed = currentTime - self.rotationStartTime
					local progress = math.min(elapsed / ROTATION_TWEEN_DURATION, 1)
					
					-- Use smooth easing (ease in-out)
					local easedProgress = progress < 0.5 
						and 2 * progress * progress 
						or 1 - math.pow(-2 * progress + 2, 2) / 2
					
					-- Interpolate between start and target CFrame
					local interpolatedCFrame = self.rotationStartCFrame:Lerp(self.targetRotationCFrame, easedProgress)
					-- Update position while maintaining interpolated rotation
					-- Move the interpolated CFrame to the new position
					local finalCFrame = interpolatedCFrame + (newPosition - interpolatedCFrame.Position)
					self.model:PivotTo(finalCFrame)
					
					-- Clear tween data when complete
					if progress >= 1 then
						self.targetRotationCFrame = nil
						self.rotationStartTime = nil
						self.rotationStartCFrame = nil
					end
				else
					-- No tween active, smoothly rotate towards target using a simple lerp
					local currentLook = currentCFrame.LookVector
					local targetLook = targetCFrame.LookVector
					-- Only rotate if there's a meaningful difference
					if (currentLook - targetLook).Magnitude > 0.01 then
						-- Use a small lerp factor for smooth following without tween
						local smoothFactor = math.min(deltaTime * 5, 1) -- Rotate at 5x speed
						local smoothedCFrame = currentCFrame:Lerp(targetCFrame, smoothFactor)
						self.model:PivotTo(smoothedCFrame + (newPosition - smoothedCFrame.Position))
					else
						-- Very close, just set it directly
						self.model:PivotTo(targetCFrame + (newPosition - targetCFrame.Position))
					end
				end
			end
		else
			-- Fish has reached destination - apply bobbing and rotation
			-- Store stable base position when first reaching destination
			if not self.basePosition then
				-- Set basePosition to targetPosition (the unbobbed destination position)
				-- This ensures basePosition is stable and doesn't include any bobbing offset
				self.basePosition = targetPosition
			end
			
			local playerForward = humanoidRootPart.CFrame.LookVector
			
			-- Calculate bobbing offset using sine wave (smooth vertical motion)
			-- No phase offset needed - fish reach destinations at different times, so they naturally bob at different phases
			local bobOffset = math.sin(currentTime * BOB_SPEED) * BOB_AMPLITUDE
			
			-- Use stored base position for rotation calculations to prevent jitter
			local basePosition = self.basePosition
			
			if playerForward.Magnitude > 0 then
				-- Create a CFrame that faces the player's forward direction (using base position)
				local baseCFrame = CFrame.lookAt(basePosition, basePosition + playerForward)
				-- Apply a 90-degree rotation around Y axis to correct the fish's forward direction
				local targetCFrame = baseCFrame * CFrame.Angles(0, math.rad(90), 0)
				
				-- Check if we need to start a new rotation tween
				-- Compare LookVectors to see if target direction has changed
				local needsNewTween = false
				if not self.targetRotationCFrame then
					needsNewTween = true
				else
					local currentTargetLook = self.targetRotationCFrame.LookVector
					local newTargetLook = targetCFrame.LookVector
					-- If the look direction has changed significantly, start a new tween
					if (currentTargetLook - newTargetLook).Magnitude > 0.01 then
						needsNewTween = true
					end
				end
				
				if needsNewTween then
					-- Start new rotation tween
					self.targetRotationCFrame = targetCFrame
					self.rotationStartTime = currentTime
					self.rotationStartCFrame = currentCFrame
				end
				
				-- Interpolate rotation if tween is active
				if self.targetRotationCFrame and self.rotationStartTime and self.rotationStartCFrame then
					local elapsed = currentTime - self.rotationStartTime
					local progress = math.min(elapsed / ROTATION_TWEEN_DURATION, 1)
					
					-- Use smooth easing (ease in-out)
					local easedProgress = progress < 0.5 
						and 2 * progress * progress 
						or 1 - math.pow(-2 * progress + 2, 2) / 2
					
					-- Interpolate between start and target CFrame
					local interpolatedCFrame = self.rotationStartCFrame:Lerp(self.targetRotationCFrame, easedProgress)
					-- Apply bobbing only to Y position, preserving rotation
					local bobbedPosition = basePosition + Vector3.new(0, bobOffset, 0)
					local finalCFrame = CFrame.new(bobbedPosition) * (interpolatedCFrame - interpolatedCFrame.Position)
					self.model:PivotTo(finalCFrame)
					
					-- Clear tween data when complete
					if progress >= 1 then
						self.targetRotationCFrame = nil
						self.rotationStartTime = nil
						self.rotationStartCFrame = nil
					end
				else
					-- No tween active, apply bobbing to current rotation (Y axis only)
					local bobbedPosition = basePosition + Vector3.new(0, bobOffset, 0)
					local finalCFrame = CFrame.new(bobbedPosition) * (currentCFrame - currentCFrame.Position)
					self.model:PivotTo(finalCFrame)
				end
			else
				-- No player forward, just apply bobbing to Y position
				local bobbedPosition = basePosition + Vector3.new(0, bobOffset, 0)
				local finalCFrame = CFrame.new(bobbedPosition) * (currentCFrame - currentCFrame.Position)
				self.model:PivotTo(finalCFrame)
			end
		end
		
		-- Update stored target position
		self.targetPosition = targetPosition
	end
end

-- Set the fish's state
-- newState: The new state to transition to
-- currentTime: Current timestamp
-- duration: Optional duration for the state (if nil, state persists until manually changed)
function Fish:setState(newState: FishState, currentTime: number, duration: number?): ()
	local oldState = self.state
	self.state = newState
	self.stateStartTime = currentTime
	if duration then
		self.stateEndTime = currentTime + duration
	else
		self.stateEndTime = nil
	end
	
	-- Print state change
	local durationText = duration and (" for " .. duration .. "s") or ""
	print("Fish state changed: " .. oldState .. " -> " .. newState .. durationText)
end

-- Cleanup function
function Fish:destroy(): ()
	-- Clear any references
	self.model = nil
	self.targetPosition = nil
	self.targetRotationCFrame = nil
	self.rotationStartCFrame = nil
end

return Fish

