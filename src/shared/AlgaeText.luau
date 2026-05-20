-- AlgaeText module
-- OOP class for individual AlgaeText billboard GUI instances
-- Uses metatables for object-oriented programming

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

export type AlgaeText = {
	billboard: BillboardGui,
	position: number, -- Stack position (0, 1, 2, etc.)
	expired: boolean, -- Whether this AlgaeText has expired/disappeared
	
	-- Methods
	destroy: (self: AlgaeText) -> (),
}

type AlgaeTextClass = {
	new: (billboard: BillboardGui, position: number) -> AlgaeText,
}

local AlgaeText = {} :: AlgaeTextClass
AlgaeText.__index = AlgaeText

-- Create a new AlgaeText instance
function AlgaeText.new(billboard: BillboardGui, position: number): AlgaeText
	local self = setmetatable({
		billboard = billboard,
		position = position,
		expired = false,
	}, AlgaeText)
	
	return (self :: any) :: AlgaeText
end

-- Mark as expired and destroy the billboard
function AlgaeText:destroy(): ()
	self.expired = true
	if self.billboard then
		self.billboard:Destroy()
	end
end

return AlgaeText

