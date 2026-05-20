-- Token superclass
-- Shared OOP base for collectible fish ability tokens

export type Token = {
	tokenType: string,
	model: Instance,
	position: Vector3, -- Logical token position used for collection checks
	duration: number,
	collectionRadius: number,
	spawnTime: number,
	isCollected: boolean,
	spinOffset: number,

	hasExpired: (self: Token, currentTime: number) -> boolean,
	canCollect: (self: Token, playerPosition: Vector3) -> boolean,
	updateVisuals: (self: Token, currentTime: number) -> (),
	markCollected: (self: Token) -> (),
	destroy: (self: Token) -> (),
}

type TokenClass = {
	new: (tokenType: string, model: Instance, position: Vector3, duration: number, collectionRadius: number, spawnTime: number) -> Token,
}

local Token = {} :: TokenClass
Token.__index = Token

local BOB_AMPLITUDE = 0.35
local BOB_SPEED = 2.5
local SPIN_SPEED = math.rad(180)

local function pivotInstance(model: Instance, targetCFrame: CFrame): ()
	if model:IsA("BasePart") then
		model:PivotTo(targetCFrame)
	elseif model:IsA("Model") then
		model:PivotTo(targetCFrame)
	else
		warn("[Token] Tried to pivot unsupported token instance:", model:GetFullName())
	end
end

function Token.new(tokenType: string, model: Instance, position: Vector3, duration: number, collectionRadius: number, spawnTime: number): Token
	local self = setmetatable({
		tokenType = tokenType,
		model = model,
		position = position,
		duration = duration,
		collectionRadius = collectionRadius,
		spawnTime = spawnTime,
		isCollected = false,
		spinOffset = math.random() * math.pi * 2,
	}, Token)

	self:updateVisuals(spawnTime)

	return (self :: any) :: Token
end

function Token:hasExpired(currentTime: number): boolean
	return currentTime - self.spawnTime >= self.duration
end

function Token:canCollect(playerPosition: Vector3): boolean
	if self.isCollected then
		return false
	end

	return (playerPosition - self.position).Magnitude <= self.collectionRadius
end

function Token:updateVisuals(currentTime: number): ()
	if self.isCollected or not self.model or not self.model.Parent then
		return
	end

	local elapsed = currentTime - self.spawnTime
	local bobOffset = math.sin(elapsed * BOB_SPEED + self.spinOffset) * BOB_AMPLITUDE
	local spinAngle = elapsed * SPIN_SPEED + self.spinOffset
	local visualPosition = self.position + Vector3.new(0, bobOffset, 0)
	local visualCFrame = CFrame.new(visualPosition) * CFrame.Angles(0, spinAngle, 0)

	pivotInstance(self.model, visualCFrame)
end

function Token:markCollected(): ()
	self.isCollected = true
end

function Token:destroy(): ()
	self.isCollected = true

	if self.model and self.model.Parent then
		self.model:Destroy()
	end
end

return Token
