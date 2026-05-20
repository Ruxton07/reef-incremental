-- Sanctuary module
-- Creates Sanctuary objects using metatables for object-oriented programming

local Bubble = require(script.Parent.Bubble)

export type Bubble = Bubble.Bubble

export type Sanctuary = {
	sanctuaryName: string,
	model: Model | Folder, -- The sanctuary model/folder in workspace
	numBubbles: number, -- Unlocked, not necessarily the number of bubbles in the sanctuary
	
	enabled: boolean,
	bubbles: { Bubble }, -- Array of Bubble objects
	
	-- Methods
	getBubble: (self: Sanctuary, bubbleName: string) -> Bubble?,
	destroy: (self: Sanctuary) -> (),
}

type SanctuaryClass = {
	new: (sanctuaryName: string, model: Model | Folder, numBubbles: number?, enabled: boolean?) -> Sanctuary?,
}

local Sanctuary = {} :: SanctuaryClass
Sanctuary.__index = Sanctuary

-- Create a new Sanctuary instance
function Sanctuary.new(sanctuaryName: string, model: Model | Folder, numBubbles: number?, enabled: boolean?): Sanctuary?
	local Workspace = game:GetService("Workspace")
	
	-- Find the Bubbles folder
	local bubblesFolder = model:FindFirstChild("Bubbles")
	if not bubblesFolder then
		warn("Bubbles folder not found in sanctuary: " .. sanctuaryName)
		return nil
	end
	
	-- Count bubbles and create Bubble objects
	local bubbles: { Bubble } = {}
	local bubbleCount = 0
	
	for _, child in ipairs(bubblesFolder:GetChildren()) do
		if child:IsA("BasePart") or child:IsA("Model") then
			local bubble = Bubble.new(child, 1) -- Default level 1
			table.insert(bubbles, bubble)
			bubbleCount = bubbleCount + 1
		end
	end
	
	local self = setmetatable({
		sanctuaryName = sanctuaryName,
		model = model,
		numBubbles = numBubbles or bubbleCount,
		enabled = enabled ~= false, -- Default to true
		bubbles = bubbles,
	}, Sanctuary)
	
	return (self :: any) :: Sanctuary
end

-- Get a bubble by name
function Sanctuary:getBubble(bubbleName: string): Bubble?
	for _, bubble in ipairs(self.bubbles) do
		local bubbleModel = bubble.model
		if (bubbleModel:IsA("BasePart") or bubbleModel:IsA("Model")) and bubbleModel.Name == bubbleName then
			return bubble
		end
	end
	return nil
end

-- Destroy the sanctuary (cleanup if needed)
function Sanctuary:destroy(): ()
	-- Sanctuary is just a wrapper, don't destroy the actual model
	-- This is here for consistency with other objects
end

return Sanctuary

