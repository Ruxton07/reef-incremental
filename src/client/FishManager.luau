-- Client-side FishManager module
-- Handles fish spawning and management for the local player
-- Fish are client-side only for performance (each player only sees their own fish)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Fish = require(script.Parent.Fish)
local Packet = require(ReplicatedStorage.Shared.Packet)

local FishManager = {}

-- Track all spawned fish as Fish objects
local spawnedFish: { Fish.Fish } = {}

-- Debug tracking
local lastDebugTime: number? = nil

-- Follow system state
local followConnection: RBXScriptConnection? = nil
local player: Player = Players.LocalPlayer
local lastPlayerPosition: Vector3? = nil
local isPlayerMoving: boolean = false
local movementCheckTime: number = 0
local MOVEMENT_CHECK_INTERVAL: number = 0.1 -- Check movement every 0.1 seconds
local STILL_SPOT_UPDATE_INTERVAL: number = 5 -- Update spot every 5 seconds when still

-- Fish follow parameters
local FOLLOW_RADIUS_MIN: number = 2 -- Minimum radius in studs
local FOLLOW_RADIUS_MAX: number = 8 -- Maximum radius in studs
local FOLLOW_Z_MIN: number = -1
local FOLLOW_Z_MAX: number = 1
local FISH_SPEED: number = 15 -- Studs per second for fish movement
local ROTATION_TWEEN_DURATION: number = 0.25 -- Duration for rotation tween in seconds

-- Fish harvesting parameters
local HARVESTING_DURATION: number = 4 -- Seconds fish spends harvesting
local COOLDOWN_DURATION: number = 3 -- Seconds fish spends on cooldown after harvesting
local ALGAE_COLLECTION_RADIUS: number = 25 -- Radius in studs to search for algae
local ALGAE_INITIAL_HEIGHT: number = 2 -- Initial height of algae in studs
local ALGAE_HEIGHT_DECREASE: number = 0.33 -- Height decrease per harvest in studs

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
						
						if distance <= ALGAE_COLLECTION_RADIUS and distance < closestDistance then
							closestAlgae = child
							closestDistance = distance
						end
					end
				end
			end
		end
	end
	
	-- Debug: Print algae search results
	if algaeCount == 0 then
		warn("No algae parts found in reefs (searched for pattern: <color>Algae<number>)")
	elseif not closestAlgae then
		warn("Found", algaeCount, "algae parts, but none within", ALGAE_COLLECTION_RADIUS, "studs of fish")
	end
	
	return closestAlgae
end

-- Parse algae tier from algae name (e.g., "GreenAlgae2" -> 2)
local function parseAlgaeTier(algaeName: string): number
	local tier = string.match(algaeName, "Algae(%d+)$")
	if tier then
		return tonumber(tier) or 1
	end
	return 1 -- Default to tier 1 if parsing fails
end

-- Get or initialize algae height (stored as NumberValue on the algae part)
local function getAlgaeHeight(algaePart: BasePart): number
	local heightValue = algaePart:FindFirstChild("AlgaeHeight")
	if not heightValue or not heightValue:IsA("NumberValue") then
		-- Create height value if it doesn't exist
		heightValue = Instance.new("NumberValue")
		heightValue.Name = "AlgaeHeight"
		heightValue.Value = ALGAE_INITIAL_HEIGHT
		heightValue.Parent = algaePart
	end
	return heightValue.Value
end

-- Decrease algae height after harvest
local function decreaseAlgaeHeight(algaePart: BasePart): ()
	local heightValue = algaePart:FindFirstChild("AlgaeHeight")
	if heightValue and heightValue:IsA("NumberValue") then
		local newHeight = math.max(0, heightValue.Value - ALGAE_HEIGHT_DECREASE)
		heightValue.Value = newHeight
		
		-- Update the algae part's size to reflect the new height
		local currentSize = algaePart.Size
		algaePart.Size = Vector3.new(currentSize.X, newHeight, currentSize.Z)
	end
end

-- Create and animate an algae text billboard
local function showAlgaeText(algaePart: BasePart, amount: number): ()
	-- Get the template from ReplicatedStorage
	local vfxFolder = ReplicatedStorage:FindFirstChild("VFX")
	if not vfxFolder then
		warn("VFX folder not found in ReplicatedStorage")
		return
	end
	
	local template = vfxFolder:FindFirstChild("AlgaeText")
	if not template or not template:IsA("BillboardGui") then
		warn("AlgaeText template not found in ReplicatedStorage.VFX")
		return
	end
	
	-- Clone the template
	local algaeBillboard = template:Clone()
	
	-- Set the text to show the amount
	local textLabel = algaeBillboard:FindFirstChild("TextLabel")
	if textLabel and textLabel:IsA("TextLabel") then
		textLabel.Text = "+" .. tostring(amount)
	end
	
	-- Parent the billboard to the algae part
	algaeBillboard.Adornee = algaePart
	algaeBillboard.StudsOffset = Vector3.new(0, 2.5, 0) -- 2.5 studs above
	algaeBillboard.Parent = algaePart
	
	-- Start with small size for pop effect
	local originalSize = algaeBillboard.Size
	algaeBillboard.Size = UDim2.new(0, 0, 0, 0)
	
	-- Create tween for size (pop into existence) - slower animation
	local sizeTween = TweenService:Create(
		algaeBillboard,
		TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = originalSize }
	)
	
	-- Create tween for text transparency (fade out after a delay)
	if textLabel then
		-- Start size tween immediately (pop effect)
		sizeTween:Play()
		
		-- Wait 2 seconds before fading out (non-blocking)
		task.spawn(function()
			task.wait(2)
			local textTween = TweenService:Create(
				textLabel,
				TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ TextTransparency = 1, TextStrokeTransparency = 1 }
			)
			
			-- Start fade out
			textTween:Play()
			
			-- Clean up after fade out completes
			textTween.Completed:Connect(function()
				algaeBillboard:Destroy()
			end)
		end)
	else
		-- If no text label, just do size tween and clean up
		sizeTween:Play()
		sizeTween.Completed:Connect(function()
			task.spawn(function()
				task.wait(2)
				algaeBillboard:Destroy()
			end)
		end)
	end
end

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
	local distance = math.random() * (FOLLOW_RADIUS_MAX - FOLLOW_RADIUS_MIN) + FOLLOW_RADIUS_MIN
	local yOffset = math.random() * (FOLLOW_Z_MAX - FOLLOW_Z_MIN) + FOLLOW_Z_MIN
	
	local position = getPositionFromCylindrical(humanoidRootPart.Position, distance, angle, yOffset)
	return position, distance, angle, yOffset
end

-- Move fish to follow the player
local function updateFishFollow(deltaTime: number): ()
	local character = player.Character
	if not character then
		return
	end
	
	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart or not humanoidRootPart:IsA("BasePart") then
		return
	end
	
	-- Check if player is moving
	local currentTime = tick()
	local wasPlayerMoving = isPlayerMoving -- Store previous state before updating
	if currentTime - movementCheckTime >= MOVEMENT_CHECK_INTERVAL then
		if lastPlayerPosition then
			local distance = (humanoidRootPart.Position - lastPlayerPosition).Magnitude
			isPlayerMoving = distance > 0.1 -- Threshold for considering player "moving"
		end
		lastPlayerPosition = humanoidRootPart.Position
		movementCheckTime = currentTime
	end
	
	-- Check if player is in a reef
	local playerInReef = isPlayerInReef()
	
	-- Debug: Print reef status occasionally (every 2 seconds)
	if not (lastDebugTime and currentTime - lastDebugTime < 2) then
		lastDebugTime = currentTime
		print("Player in reef:", playerInReef, "| Fish count:", #spawnedFish)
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
						fish:setState("harvesting", currentTime, HARVESTING_DURATION)
					end
				else
					-- Algae was removed, go back to idle
					fish.targetAlgae = nil
					fish:setState("idle", currentTime, nil)
				end
			elseif fish.stateEndTime and currentTime >= fish.stateEndTime then
				-- State duration has expired, check reef status and transition accordingly
				if fish.state == "harvesting" then
					-- Harvesting finished: send harvest packet and go to cooldown
					if fish.targetAlgae and fish.targetAlgae.Parent then
						-- Parse tier from algae name and send harvest packet
						local algaeTier = parseAlgaeTier(fish.targetAlgae.Name)
						local remotes = ReplicatedStorage:WaitForChild("Remotes")
						local harvestEvent = remotes:WaitForChild("HarvestPacket")
						local packet = Packet.new(algaeTier, 0) -- algaeTier algae, 0 essence for now
						harvestEvent:FireServer(packet)
						
						-- Decrease algae height
						decreaseAlgaeHeight(fish.targetAlgae)
						
						-- Show algae text billboard
						showAlgaeText(fish.targetAlgae, algaeTier)
					end
					
					-- Clear target algae and go to cooldown
					fish.targetAlgae = nil
					fish:setState("cooldown", currentTime, COOLDOWN_DURATION)
				elseif fish.state == "cooldown" then
					-- Cooldown finished: check if player still in reef
					if playerInReef then
						-- Player still in reef, find new algae and start migrating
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
			elseif playerInReef and fish.state == "idle" then
				-- Player entered reef and fish is idle, find algae and start migrating
				local fishPosition = fish.model:GetPivot().Position
				local nearbyAlgae = findNearbyAlgae(fishPosition)
				if nearbyAlgae then
					fish.targetAlgae = nearbyAlgae
					fish:setState("migrating", currentTime, nil)
					print("Fish found algae:", nearbyAlgae.Name, "at distance:", (fishPosition - nearbyAlgae:GetPivot().Position).Magnitude)
				else
					-- Debug: Print why no algae was found
					print("Fish in idle state, player in reef, but no algae found. Fish position:", fishPosition)
				end
			end
			
			-- Update the fish
			fish:update(
				deltaTime,
				currentTime,
				humanoidRootPart,
				isPlayerMoving,
				wasPlayerMoving,
				getRandomCylinderPositionRelativeToPlayer,
				getPositionFromCylindrical,
				getAlgaeHeight,
				FISH_SPEED,
				ROTATION_TWEEN_DURATION,
				STILL_SPOT_UPDATE_INTERVAL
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
	
	-- Create Fish object with initial position
	local currentTime = tick()
	local pos, radius, theta, yOffset = getRandomCylinderPositionRelativeToPlayer()
	local fishObject = Fish.new(fishClone, pos, radius, theta, yOffset, currentTime)
	
	-- Add to spawned fish list
	table.insert(spawnedFish, fishObject)
	
	print("Spawned " .. fishType .. " in " .. sanctuaryName .. ".Bubbles." .. bubbleName)
	return fishClone
end

-- Spawn all fish for a sanctuary
-- For now, spawns two BrickFish in Bubble1 and Bubble2
-- Later this will spawn the fish that the player owns
function FishManager.spawnAllFish(sanctuaryName: string): ()
	-- For now, spawn two BrickFish in Bubble1 and Bubble2
	-- Later this will iterate through the player's owned fish
	FishManager.spawnFish("BrickFish", sanctuaryName, "Bubble1")
	FishManager.spawnFish("BrickFish", sanctuaryName, "Bubble2")
	
	-- After all fish have spawned, release them from bubbles and start following
	releaseFishFromBubbles()
end

-- Cleanup function to stop following when needed
function FishManager.shutdown(): ()
	stopFollowSystem()
	-- Clean up all fish objects
	for _, fishObject in ipairs(spawnedFish) do
		fishObject:destroy()
	end
	spawnedFish = {}
end

return FishManager

