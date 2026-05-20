-- InteractGUI client script
-- Handles showing/hiding the Interact GUI frame with tweening animations
-- Displays different interaction messages based on what the player can do

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local main = playerGui:WaitForChild("Main")
main.ResetOnSpawn = false

-- Get the Interact frame and text label
local interactFrame = main:WaitForChild("Interact") :: Frame
local interactText = interactFrame:WaitForChild("InteractText") :: TextLabel

-- Store the default position (where the frame should be when visible)
local defaultPosition: UDim2 = interactFrame.Position

-- Calculate the hidden position (off-screen at the top, centered horizontally)
local hiddenPosition = UDim2.new(
	defaultPosition.X.Scale,  -- Keep same X scale (centered)
	defaultPosition.X.Offset,  -- Keep same X offset
	-0.1,                       -- Move above screen (negative scale)
	-50                         -- Additional offset to ensure it's off-screen
)

-- Set initial position to hidden (off-screen)
interactFrame.Position = hiddenPosition
interactFrame.Visible = false

-- Track current interaction state
local currentInteraction: string? = nil
local isVisible: boolean = false
local activeTween: Tween? = nil

-- Import modules needed for interaction detection
local SanctuaryClaim = require(script.Parent.SanctuaryClaim)
local FishManager = require(script.Parent.FishManager)

-- Track player's algae count (updated from StatsUpdate events)
local playerAlgae: number = 0

-- Set up StatsUpdate listener to track player algae
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local statsUpdateEvent = remotes:WaitForChild("StatsUpdate")
statsUpdateEvent.OnClientEvent:Connect(function(payload: { Algae: number, Essence: number })
	if payload then
		playerAlgae = payload.Algae or 0
	end
end)

--[[
	Show the Interact GUI with a specific interaction message
	Animates the frame sliding down from the top of the screen
	Interrupts any active tween to immediately start showing
	
	Parameters:
		interactionText: The text to display (e.g., "Claim Sanctuary", "Convert Algae")
]]
local function showInteract(interactionText: string): ()
	-- Don't re-show if already showing the same interaction and not tweening
	if isVisible and currentInteraction == interactionText and not activeTween then
		return
	end
	
	-- Cancel any active tween (interrupt if hiding or showing different interaction)
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	
	-- Update state immediately (before tween)
	-- Always ensure frame is visible when showing
	currentInteraction = interactionText
	interactText.Text = interactionText
	
	-- Set background color based on interaction type
	if interactionText == "Stop Converting" then
		-- Yellow color for stopping conversion
		interactFrame.BackgroundColor3 = Color3.new(255/255, 253/255, 134/255)
	else
		-- Light blue color for all other interactions
		interactFrame.BackgroundColor3 = Color3.new(153/255, 234/255, 250/255)
	end
	
	interactFrame.Visible = true
	isVisible = true
	
	-- Create tween to slide down from current position to default position
	-- If we interrupted a hide tween, it will smoothly reverse direction from current position
	local tween = TweenService:Create(
		interactFrame,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = defaultPosition }
	)
	
	activeTween = tween
	tween:Play()
	tween.Completed:Connect(function()
		activeTween = nil
		-- Ensure visibility is correct after tween completes
		if isVisible then
			interactFrame.Visible = true
		end
	end)
end

--[[
	Hide the Interact GUI
	Animates the frame sliding back up off the top of the screen
	Interrupts any active tween to immediately start hiding
]]
local function hideInteract(): ()
	-- Don't hide if already hidden and not tweening
	if not isVisible and not activeTween then
		return
	end
	
	-- Cancel any active tween (interrupt if showing)
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	
	-- Update state immediately (before tween)
	isVisible = false
	currentInteraction = nil
	-- Keep frame visible during hide tween (so animation is visible)
	-- Will be set to false when tween completes
	
	-- Start from current position (smoothly interrupt show tween)
	-- Create tween to slide up off-screen
	local tween = TweenService:Create(
		interactFrame,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = hiddenPosition }
	)
	
	activeTween = tween
	tween:Play()
	tween.Completed:Connect(function()
		-- Only hide the frame after tween completes (so it's visible during the hide animation)
		-- Double-check that we should still be hidden (in case state changed during tween)
		if not isVisible then
			interactFrame.Visible = false
		end
		activeTween = nil
	end)
end

-- Update interaction state periodically
-- Check every frame (detection is now reliable, so no need for debouncing)
RunService.Heartbeat:Connect(function()
	local character = player.Character
	if not character then
		if isVisible then
			hideInteract()
		end
		return
	end
	
	-- Determine current interaction based on priority
	local newInteraction: string? = nil
	
	-- Priority 1: Check if conversion is active (only if on claimed sanctuary)
	if FishManager.isConverting() and FishManager.isPlayerOnClaimedSanctuary() then
		newInteraction = "Stop Converting"
	-- Priority 2: Check if player can convert algae (on their claimed sanctuary with algae > 0)
	elseif FishManager.isPlayerOnClaimedSanctuary() and playerAlgae > 0 then
		newInteraction = "Convert Algae"
	-- Priority 3: Check if player can claim a sanctuary
	-- Only show if player does NOT have a claimed sanctuary AND is on a sanctuary base
	elseif not FishManager.hasClaimedSanctuary() then
		local isOnBase, sanctuaryName = SanctuaryClaim.isPlayerOnAnyBase()
		if isOnBase and sanctuaryName then
			newInteraction = "Claim Sanctuary"
		end
	end
	
	-- Update if interaction state changed (tweens will be interrupted if needed)
	if newInteraction ~= currentInteraction then
		if newInteraction then
			showInteract(newInteraction)
		else
			hideInteract()
		end
	end
end)

