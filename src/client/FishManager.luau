-- Client-side FishManager module
-- Handles fish spawning and management for the local player
-- Fish are client-side only for performance (each player only sees their own fish)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Fish = require(script.Parent.Fish)
local TokenManager = require(script.Parent.TokenManager)
local Packet = require(ReplicatedStorage.Shared.Packet)
local Sanctuary = require(script.Parent.Sanctuary)
local Bubble = require(script.Parent.Bubble)
local SanctuaryHandler = require(ReplicatedStorage.Shared.SanctuaryHandler)
local AlgaeUtils = require(ReplicatedStorage.Shared.AlgaeUtils)
local Dictionary = require(ReplicatedStorage.Shared.Dictionary)

local FishManager = {}

-- Track all spawned fish as Fish objects
local spawnedFish: { Fish.Fish } = {}

-- Track the player's sanctuary
local playerSanctuary: Sanctuary.Sanctuary? = nil

-- Track player's current algae count and bag capacity (updated from StatsUpdate events)
local playerAlgae: number = 0
local playerBagCapacity: number = 50 -- Default to 50

-- Track player's BubbleSlots (updated from StatsUpdate events)
type BubbleSlotData = {
	Fish: string,
	Level: number,
}
local playerBubbleSlots: { [number]: BubbleSlotData } = {}

-- Set up StatsUpdate listener to track player algae, bag capacity, and BubbleSlots
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
statsUpdateEvent.OnClientEvent:Connect(function(payload: { Algae: number, Essence: number, BagCapacity: number?, BubbleSlots: { [number]: BubbleSlotData }? })
	if payload then
		playerAlgae = payload.Algae or 0
		playerBagCapacity = payload.BagCapacity or 50
		playerBubbleSlots = payload.BubbleSlots or {}
	end
end)

-- Follow system state
local followConnection: RBXScriptConnection? = nil
local player: Player = Players.LocalPlayer
local lastPlayerPosition: Vector3? = nil
local isPlayerMoving: boolean = false
local movementCheckTime: number = 0

-- Check if player is in a reef (using ReefHitbox)
local function isPlayerInReef(): boolean
	local character = player.Character
	if not character then
		return false
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return false
	end
	
	-- Find the Reefs folder
	local reefsFolder = Workspace:FindFirstChild("Reefs")
	if not reefsFolder then
		return false
	end
	
	-- Check each reef folder for a ReefHitbox
	for _, reef in ipairs(reefsFolder:GetChildren()) do
		if reef:IsA("Folder") or reef:IsA("Model") then
			local reefHitbox = reef:FindFirstChild("ReefHitbox")
			if reefHitbox and reefHitbox:IsA("BasePart") then
				-- Method 1: Try GetPartsInPart for reliable collision detection
				local overlapParams = OverlapParams.new()
				overlapParams.FilterDescendantsInstances = {character}
				overlapParams.FilterType = Enum.RaycastFilterType.Exclude
				
				-- Check if HumanoidRootPart overlaps with the hitbox
				local overlapping = workspace:GetPartsInPart(humanoidRootPart, overlapParams)
				for _, part in ipairs(overlapping) do
					if part == reefHitbox then
						return true
					end
				end
				
				-- Method 2: Fallback to bounding box check if GetPartsInPart doesn't work
				local humanoidPosition = humanoidRootPart.Position
				local hitboxCFrame = reefHitbox.CFrame
				local hitboxSize = reefHitbox.Size
				
				-- Convert player position to hitbox's local space
				local localPosition = hitboxCFrame:PointToObjectSpace(humanoidPosition)
				
				-- Check if position is within hitbox bounds (with small tolerance)
				if math.abs(localPosition.X) <= (hitboxSize.X / 2) + 0.1
					and math.abs(localPosition.Y) <= (hitboxSize.Y / 2) + 0.1
					and math.abs(localPosition.Z) <= (hitboxSize.Z / 2) + 0.1 then
					return true
				end
			end
		end
	end
	
	return false
end

-- Find nearby algae within collection radius
-- Returns the closest algae part, or nil if none found
local function findNearbyAlgae(fishPosition: Vector3): BasePart?
	local reefsFolder = Workspace:FindFirstChild("Reefs")
	if not reefsFolder then
		warn("Reefs folder not found")
		return nil
	end
	
	local closestAlgae: BasePart? = nil
	local closestDistance: number = math.huge
	local algaeCount = 0
	
	-- Search through all reefs
	for _, reef in ipairs(reefsFolder:GetChildren()) do
		if reef:IsA("Folder") or reef:IsA("Model") then
			-- Search for algae parts (named like GreenAlgae1, GreenAlgae2, etc.)
			for _, child in ipairs(reef:GetDescendants()) do
				if child:IsA("BasePart") then
					local name = child.Name
					-- Check if name matches pattern: <color>Algae<number>
					local match = string.match(name, "^%w+Algae%d+$")
					if match then
						algaeCount = algaeCount + 1
						-- Calculate distance to this algae
						local algaePosition = child.Position
						local distance = (fishPosition - algaePosition).Magnitude
						
						if distance <= Dictionary.Algae.CollectionRadius and distance < closestDistance then
							closestAlgae = child
							closestDistance = distance
						end
					end
				end
			end
		end
	end
	
	
	return closestAlgae
end

-- Use shared AlgaeUtils functions
local parseAlgaeTier = AlgaeUtils.parseAlgaeTier
local getAlgaeHeight = AlgaeUtils.getAlgaeHeight
local decreaseAlgaeHeight = AlgaeUtils.decreaseAlgaeHeight
local showAlgaeText = AlgaeUtils.showAlgaeText

-- Convert cylindrical coordinates (relative to player) to world position
local function getPositionFromCylindrical(playerPosition: Vector3, radius: number, theta: number, yOffset: number): Vector3
	local x = playerPosition.X + math.cos(theta) * radius
	local z = playerPosition.Z + math.sin(theta) * radius
	local y = playerPosition.Y + yOffset
	return Vector3.new(x, y, z)
end

-- Get a random position in the cylinder relative to the player's HumanoidRootPart
-- Returns the position and the cylindrical coordinates (radius, theta, yOffset)
local function getRandomCylinderPositionRelativeToPlayer(): (Vector3?, number?, number?, number?)
	local character = player.Character
	if not character then
		return nil, nil, nil, nil
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return nil, nil, nil, nil
	end
	
	local angle = math.random() * math.pi * 2
	local distance = math.random() * (Dictionary.FishFollow.RadiusMax - Dictionary.FishFollow.RadiusMin) + Dictionary.FishFollow.RadiusMin
	local yOffset = math.random() * (Dictionary.FishFollow.ZMax - Dictionary.FishFollow.ZMin) + Dictionary.FishFollow.ZMin
	
	local position = getPositionFromCylindrical(humanoidRootPart.Position, distance, angle, yOffset)
	return position, distance, angle, yOffset
end

local function getFishData(fishType: string)
	local fishData = Dictionary.Fish[fishType]
	if fishData then
		return fishData
	end

	warn("[FishManager] Missing fish data for fish type:", fishType, "- falling back to BrickFish")
	return Dictionary.Fish.BrickFish
end

-- Move fish to follow the player
local function updateFishFollow(deltaTime: number): ()
	local currentTime = tick()
	playerAlgae = TokenManager.update(currentTime, playerAlgae, playerBagCapacity)

	local character = player.Character
	if not character then
		return
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return
	end
	
	-- Check if player is moving
	local wasPlayerMoving = isPlayerMoving -- Store previous state before updating
	if currentTime - movementCheckTime >= Dictionary.FishFollow.MovementCheckInterval then
		if lastPlayerPosition then
			local distance = (humanoidRootPart.Position - lastPlayerPosition).Magnitude
			isPlayerMoving = distance > 0.1 -- Threshold for considering player "moving"
		end
		lastPlayerPosition = humanoidRootPart.Position
		movementCheckTime = currentTime
	end
	
	-- Check if player is in a reef
	local playerInReef = isPlayerInReef()
	
	-- Check if player is on their claimed sanctuary (for auto-stop conversion)
	local isOnClaimedSanctuary = false
	if playerSanctuary then
		if character then
			isOnClaimedSanctuary = SanctuaryHandler.isPlayerOnBase(character, playerSanctuary.sanctuaryName)
		end
	end
	
	-- Auto-stop conversion if player walks off their claimed sanctuary
	if not isOnClaimedSanctuary then
		local anyConverting = false
		for _, fish in ipairs(spawnedFish) do
			if fish.state == "collecting" or fish.state == "returning" or fish.state == "converting" then
				anyConverting = true
				break
			end
		end
		if anyConverting then
			FishManager.stopConversion()
		end
	end
	
	-- Update fish positions and states
	for i = #spawnedFish, 1, -1 do
		local fish = spawnedFish[i]
		if not fish.model or not fish.model.Parent then
			-- Fish was removed, clean up
			fish:destroy()
			table.remove(spawnedFish, i)
		else
			-- Handle state transitions
			if fish.state == "migrating" then
				-- Check if fish has reached the algae
				if fish.targetAlgae and fish.targetAlgae.Parent then
					local fishPosition = fish.model:GetPivot().Position
					local algaePosition = fish.targetAlgae.Position
					local algaeHeight = getAlgaeHeight(fish.targetAlgae)
					local targetPos = algaePosition + Vector3.new(0, algaeHeight, 0)
					local distance = (fishPosition - targetPos).Magnitude
					
					if distance <= 0.1 then
						-- Reached algae, store approach direction and start harvesting
						-- Calculate the horizontal direction the fish was swimming from
						-- This is the direction from algae center to fish position (horizontal only)
						local approachDir = (fishPosition - algaePosition)
						-- Store only the horizontal component (X and Z, Y = 0)
						fish.approachDirection = Vector3.new(approachDir.X, 0, approachDir.Z)
						fish:setState("harvesting", currentTime, getFishData(fish.fishType).HarvestingDuration)
					end
				else
					-- Algae was removed, go back to idle
					fish.targetAlgae = nil
					fish:setState("idle", currentTime, nil)
				end
			elseif fish.state == "collecting" then
				-- Check if fish has reached the player
				if humanoidRootPart then
					local fishPosition = fish.model:GetPivot().Position
					local playerPosition = humanoidRootPart.Position
					local distance = (fishPosition - playerPosition).Magnitude
					
					if distance <= 0.5 then
						-- Check if player still has algae available
						if playerAlgae > 0 then
							-- Reached player, collect algae (remove from player, store in fish)
							-- Collect up to RawConvertAmount (or less if player has less)
							local rawConvertAmount = getFishData(fish.fishType).RawConvertAmount
							local collectAmount = math.min(rawConvertAmount, playerAlgae)
							fish.storedAlgae = collectAmount
							-- Send packet to remove algae from player
							local harvestEvent = remotes:WaitForChild("HarvestPacket")
							local packet = Packet.new(-collectAmount, 0) -- Negative algae (remove), no essence yet
							harvestEvent:FireServer(packet)
							fish:setState("returning", currentTime, nil)
						else
							-- No algae left, go back to idle
							fish:setState("idle", currentTime, nil)
						end
					end
				else
					warn("[Conversion] Fish in collecting state but humanoidRootPart is nil")
				end
			elseif fish.state == "returning" then
				-- Check if fish has reached its bubble
				if fish.bubble then
					local fishPosition = fish.model:GetPivot().Position
					local bubbleModel = fish.bubble.model
					local bubblePosition: Vector3
					if bubbleModel:IsA("BasePart") then
						bubblePosition = bubbleModel.Position
					elseif bubbleModel:IsA("Model") then
						bubblePosition = bubbleModel:GetPivot().Position
					else
						-- Invalid bubble, go back to idle
						fish:setState("idle", currentTime, nil)
						return
					end
					
					local distance = (fishPosition - bubblePosition).Magnitude
					if distance <= 0.5 then
						-- Reached bubble, start converting
						fish:setState("converting", currentTime, getFishData(fish.fishType).ConversionDuration)
					end
				else
					-- No bubble, go back to idle
					fish:setState("idle", currentTime, nil)
				end
			elseif fish.stateEndTime and currentTime >= fish.stateEndTime then
				-- State duration has expired, check reef status and transition accordingly
				if fish.state == "converting" then
					-- Converting finished: send essence packet
					-- Note: Algae was already removed from player when fish collected it
					if fish.storedAlgae > 0 then
						local harvestEvent = remotes:WaitForChild("HarvestPacket")
						-- Convert stored algae to essence (1:1 ratio for now, multipliers will be added later)
						local essenceAmount = fish.storedAlgae -- For now, 1 algae = 1 essence (multipliers will be added later)
						local packet = Packet.new(0, essenceAmount) -- No algae change (already removed), positive essence (add)
						harvestEvent:FireServer(packet)
						fish.storedAlgae = 0
					end
					
					-- Check if player still has algae - if so, start collecting again
					-- Note: We can't check isPlayerOnClaimedSanctuary here since it's defined later
					-- Just check algae for now - if player left sanctuary, they'll be idle anyway
					if playerAlgae > 0 then
						fish:setState("collecting", currentTime, nil)
					else
						fish:setState("idle", currentTime, nil)
					end
				elseif fish.state == "harvesting" then
					-- Harvesting finished: send harvest packet and go to cooldown
					if fish.targetAlgae and fish.targetAlgae.Parent then
						local fishData = getFishData(fish.fishType)
						-- Parse tier from algae name and calculate amount with multiplier
						local algaeTier = parseAlgaeTier(fish.targetAlgae.Name)
						local algaeHeight = getAlgaeHeight(fish.targetAlgae)
						print("[Harvest] ========== Fish Harvesting ==========")
						print("[Harvest] Algae name:", fish.targetAlgae.Name)
						print("[Harvest] Parsed tier:", algaeTier)
						
						-- Calculate tier multiplier: ((tier+1)/2)x
						-- Tier 1 = 1x, Tier 2 = 1.5x, Tier 3 = 2x, Tier 4 = 2.5x, Tier 5 = 3x
						local tierMultiplier = (algaeTier + 1) / 2
						print("[Harvest] Tier multiplier (before floor):", tierMultiplier, "((tier+1)/2)")
						
						-- Apply the current fish type's harvest multiplier
						local fishHarvestAmount = fishData.HarvestAmount
						print("[Harvest] Fish HarvestAmount:", fishHarvestAmount)
						-- Multiply tier multiplier by fish multiplier, then floor
						local algaeAmount = math.floor(tierMultiplier * fishHarvestAmount)
						print("[Harvest] Calculated amount:", algaeAmount, "(tierMultiplier:", tierMultiplier, "* fish HarvestAmount:", fishHarvestAmount, "then floored)")
						
						-- Check if player has space in bag before harvesting
						if playerAlgae + algaeAmount <= playerBagCapacity then
							print("[Harvest] Player has bag space, collecting:", algaeAmount, "algae")
							local harvestEvent = remotes:WaitForChild("HarvestPacket")
							local packet = Packet.new(algaeAmount, 0) -- Calculated algae amount, 0 essence for now
							harvestEvent:FireServer(packet)
							
							-- Decrease algae height
							decreaseAlgaeHeight(fish.targetAlgae)
							
							-- Show algae text billboard
							showAlgaeText(fish.targetAlgae, algaeAmount)
							
							-- Spawn this fish's ability token, if it rolled one.
							TokenManager.trySpawnFishAbilityToken(
								fish.fishType,
								fish.targetAlgae.Position + Vector3.new(0, algaeHeight, 0),
								currentTime
							)
							print("[Harvest] =====================================")
						else
							print("[Harvest] Bag is full, cannot harvest")
						end
						-- If bag is full, don't harvest (but still go to cooldown)
					end
					
					-- Clear target algae and go to cooldown
					fish.targetAlgae = nil
					fish:setState("cooldown", currentTime, getFishData(fish.fishType).CooldownDuration)
				elseif fish.state == "cooldown" then
					-- Cooldown finished: check if player still in reef and has bag space
					if playerInReef and playerAlgae < playerBagCapacity then
						-- Player still in reef and has bag space, find new algae and start migrating
						local fishPosition = fish.model:GetPivot().Position
						local nearbyAlgae = findNearbyAlgae(fishPosition)
						if nearbyAlgae then
							fish.targetAlgae = nearbyAlgae
							fish:setState("migrating", currentTime, nil)
						else
							-- No algae found, go to idle
							fish:setState("idle", currentTime, nil)
						end
					else
						-- Player left reef, go to idle
						fish:setState("idle", currentTime, nil)
					end
				end
			elseif playerInReef and fish.state == "idle" and playerAlgae < playerBagCapacity then
					-- Player entered reef, fish is idle, and has bag space - find algae and start migrating
					local fishPosition = fish.model:GetPivot().Position
					local nearbyAlgae = findNearbyAlgae(fishPosition)
					if nearbyAlgae then
						fish.targetAlgae = nearbyAlgae
						fish:setState("migrating", currentTime, nil)
					end
			end
			
			local fishData = getFishData(fish.fishType)
			fish:update(
				deltaTime,
				currentTime,
				humanoidRootPart,
				isPlayerMoving,
				wasPlayerMoving,
				getRandomCylinderPositionRelativeToPlayer,
				getPositionFromCylindrical,
				getAlgaeHeight,
				fishData.MoveSpeed,
				Dictionary.FishFollow.RotationTweenDuration,
				Dictionary.FishFollow.StillSpotUpdateInterval
			)
		end
	end
end

-- Start the fish follow system
local function startFollowSystem(): ()
	if followConnection then
		return -- Already running
	end
	
	followConnection = RunService.Heartbeat:Connect(function(deltaTime: number)
		updateFishFollow(deltaTime)
	end)
end

-- Stop the fish follow system
local function stopFollowSystem(): ()
	if followConnection then
		followConnection:Disconnect()
		followConnection = nil
	end
end

-- Move fish out of bubbles and start following
local function releaseFishFromBubbles(): ()
	for _, fishObject in ipairs(spawnedFish) do
		if fishObject.model and fishObject.model.Parent then
			-- Move fish to workspace (or a better parent location)
			fishObject.model.Parent = Workspace
		end
	end
	
	-- Start the follow system
	startFollowSystem()
end

-- Spawn a fish in the specified sanctuary's bubble
-- fishType: string name of the fish model in ReplicatedStorage.Fish (e.g., "BrickFish")
-- sanctuaryName: string name of the sanctuary
-- bubbleName: string name of the bubble (e.g., "Bubble1", "Bubble2")
-- Returns the spawned fish model
function FishManager.spawnFish(fishType: string, sanctuaryName: string, bubbleName: string): Model?
	-- Get the fish model from ReplicatedStorage
	local fishFolder = ReplicatedStorage:FindFirstChild("Fish")
	if not fishFolder then
		warn("Fish folder not found in ReplicatedStorage")
		return
	end
	
	local fishTemplate = fishFolder:FindFirstChild(fishType)
	if not fishTemplate or not fishTemplate:IsA("Model") then
		warn(fishType .. " model not found in ReplicatedStorage.Fish")
		return
	end
	
	-- Find the sanctuary and bubble
	local sanctuariesFolder = Workspace:FindFirstChild("Sanctuaries")
	if not sanctuariesFolder then
		warn("Sanctuaries folder not found in Workspace")
		return
	end
	
	local sanctuary = sanctuariesFolder:FindFirstChild(sanctuaryName)
	if not sanctuary then
		warn("Sanctuary not found: " .. sanctuaryName)
		return
	end
	
	local bubbles = sanctuary:FindFirstChild("Bubbles")
	if not bubbles then
		warn("Bubbles folder not found in sanctuary: " .. sanctuaryName)
		return
	end
	
	local bubble = bubbles:FindFirstChild(bubbleName)
	if not bubble then
		warn(bubbleName .. " not found in sanctuary: " .. sanctuaryName)
		return
	end
	
	-- Clone the fish model
	local fishClone = fishTemplate:Clone()
	
	-- Ensure the fish model has a PrimaryPart set for proper rotation
	-- If the model doesn't have a PrimaryPart, try to set one
	if fishClone:IsA("Model") and not fishClone.PrimaryPart then
		-- Try to find a reasonable part to use as PrimaryPart
		local fishCore = fishClone:FindFirstChild("Core")
		if fishCore and fishCore:IsA("BasePart") then
			fishClone.PrimaryPart = fishCore
		else
			-- Find the first BasePart in the model
			for _, child in ipairs(fishClone:GetChildren()) do
				if child:IsA("BasePart") then
					fishClone.PrimaryPart = child
					break
				end
			end
		end
	end
	
	-- Get the bubble's position
	local bubblePosition: Vector3
	if bubble:IsA("BasePart") then
		bubblePosition = bubble.Position
	elseif bubble:IsA("Model") then
		bubblePosition = bubble:GetPivot().Position
	else
		warn(bubbleName .. " is not a BasePart or Model, cannot position fish")
		return
	end
	
	-- Position the fish at the bubble's position
	-- Use PivotTo which works even if the model doesn't have a PrimaryPart
	if fishClone:IsA("Model") then
		fishClone:PivotTo(CFrame.new(bubblePosition))
	else
		-- If for some reason it's not a model, try to move it
		warn("Cloned fish is not a Model, unexpected type")
		return
	end
	
	-- Parent the fish to the bubble
	fishClone.Parent = bubble
	
	-- Create Bubble object
	local bubbleObject = Bubble.new(bubble)
	
	-- Create Fish object with initial position and bubble
	local currentTime = tick()
	local pos, radius, theta, yOffset = getRandomCylinderPositionRelativeToPlayer()
	local fishObject = Fish.new(fishClone, fishType, pos, radius, theta, yOffset, currentTime, bubbleObject)
	
	-- Add to spawned fish list
	table.insert(spawnedFish, fishObject)
	
	return fishClone
end

-- Spawn all fish for a sanctuary
-- Iterates through the player's BubbleSlots from save data and spawns fish accordingly
function FishManager.spawnAllFish(sanctuaryName: string): ()
	-- Create and store the sanctuary object
	local sanctuariesFolder = Workspace:FindFirstChild("Sanctuaries")
	if not sanctuariesFolder then
		warn("Sanctuaries folder not found in Workspace")
		return
	end
	
	local sanctuaryModel = sanctuariesFolder:FindFirstChild(sanctuaryName)
	if not sanctuaryModel then
		warn("Sanctuary not found: " .. sanctuaryName)
		return
	end
	
	playerSanctuary = Sanctuary.new(sanctuaryName, sanctuaryModel, nil, true)
	if not playerSanctuary then
		warn("Failed to create Sanctuary object for: " .. sanctuaryName)
		return
	end
	
	-- Iterate through player's BubbleSlots and spawn fish
	for slotNumber, slotData in pairs(playerBubbleSlots) do
		if slotData and slotData.Fish then
			local fishName = slotData.Fish
			local bubbleName = "Bubble" .. tostring(slotNumber)
			
			-- Validate fish exists in Dictionary
			if Dictionary.Fish[fishName] then
				FishManager.spawnFish(fishName, sanctuaryName, bubbleName)
			else
				warn("[FishManager] Invalid fish name in slot " .. slotNumber .. ": " .. fishName)
			end
		end
	end
	
	-- After all fish have spawned, release them from bubbles and start following
	releaseFishFromBubbles()
end

-- Check if player has a claimed sanctuary
function FishManager.hasClaimedSanctuary(): boolean
	return playerSanctuary ~= nil
end

-- Check if player is on their claimed sanctuary
function FishManager.isPlayerOnClaimedSanctuary(): boolean
	if not playerSanctuary then
		return false
	end
	
	local character = player.Character
	if not character then
		return false
	end
	
	-- Check if player's HumanoidRootPart is within the sanctuary hitbox
	return SanctuaryHandler.isPlayerOnBase(character, playerSanctuary.sanctuaryName)
end

-- Internal function (for backwards compatibility with existing code)
local function isPlayerOnClaimedSanctuary(): boolean
	return FishManager.isPlayerOnClaimedSanctuary()
end

-- Start conversion process (called when player presses E on claimed sanctuary)
function FishManager.startConversion(): ()
	if not playerSanctuary then
		return
	end
	
	if not isPlayerOnClaimedSanctuary() then
		return
	end
	
	-- Don't start conversion if player has 0 algae
	if playerAlgae <= 0 then
		return
	end
	
	-- Start idle/cooldown fish collecting (only as many as algae available)
	-- Each fish can collect up to RawConvertAmount per trip
	local algaeAvailable = playerAlgae
	for _, fish in ipairs(spawnedFish) do
		local rawConvertAmount = getFishData(fish.fishType).RawConvertAmount
		if (fish.state == "idle" or fish.state == "cooldown") and algaeAvailable > 0 then
			fish:setState("collecting", tick(), nil)
			-- Each fish can collect up to RawConvertAmount, so reserve that amount
			local reservedAmount = math.min(rawConvertAmount, algaeAvailable)
			algaeAvailable = algaeAvailable - reservedAmount
		end
	end
end

-- Check if any fish are currently converting (in collecting, returning, or converting state)
function FishManager.isConverting(): boolean
	for _, fish in ipairs(spawnedFish) do
		if fish.state == "collecting" or fish.state == "returning" or fish.state == "converting" then
			return true
		end
	end
	return false
end

-- Refund all algae stored in fish back to player's bag
-- This is called when conversion stops (via toggle or walking off sanctuary)
function FishManager.refundAllAlgae(): ()
	local totalAlgaeToReturn = 0
	for _, fish in ipairs(spawnedFish) do
		-- Collect stored algae from all fish (regardless of state)
		if fish.storedAlgae and fish.storedAlgae > 0 then
			totalAlgaeToReturn = totalAlgaeToReturn + fish.storedAlgae
			fish.storedAlgae = 0 -- Clear stored algae
		end
	end
	
	-- Return all collected algae to the player
	if totalAlgaeToReturn > 0 then
		local harvestEvent = remotes:WaitForChild("HarvestPacket")
		local packet = Packet.new(totalAlgaeToReturn, 0) -- Positive algae (add back), no essence
		harvestEvent:FireServer(packet)
	end
end

-- Stop conversion process (sets all converting fish to idle and returns stored algae to player)
function FishManager.stopConversion(): ()
	-- Refund all stored algae back to player
	FishManager.refundAllAlgae()
	
	-- Reset all converting fish to idle
	for _, fish in ipairs(spawnedFish) do
		if fish.state == "collecting" or fish.state == "returning" or fish.state == "converting" then
			fish:setState("idle", tick(), nil)
		end
	end
end

-- Cleanup function to stop following when needed
function FishManager.shutdown(): ()
	stopFollowSystem()
	TokenManager.clearAllTokens()
	-- Clean up all fish objects
	for _, fishObject in ipairs(spawnedFish) do
		fishObject:destroy()
	end
	spawnedFish = {}
	playerSanctuary = nil
end

return FishManager

