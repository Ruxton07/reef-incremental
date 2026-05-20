-- BombToken subclass
-- Collects algae from nearby algae parts when the player picks it up

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Token = require(script.Parent.Token)
local Dictionary = require(ReplicatedStorage.Shared.Dictionary)
local AlgaeUtils = require(ReplicatedStorage.Shared.AlgaeUtils)

export type BombToken = Token.Token & {
	effectRadius: number,
	collectAmountPerAlgae: number,

	collect: (self: BombToken, availableBagSpace: number) -> number,
}

type BombTokenClass = {
	new: (spawnPosition: Vector3, currentTime: number) -> BombToken?,
}

local BombToken = {} :: BombTokenClass
BombToken.__index = function(_: BombToken, key: string)
	return (BombToken :: any)[key] or (Token :: any)[key]
end

local BOMB_TOKEN_CONFIG = Dictionary.Token.BombToken

local function getClientTokensFolder(): Folder
	local folder = Workspace:FindFirstChild("ClientTokens")
	if folder and folder:IsA("Folder") then
		return folder
	end

	local newFolder = Instance.new("Folder")
	newFolder.Name = "ClientTokens"
	newFolder.Parent = Workspace

	return newFolder
end

local function findNearbyAlgaeParts(origin: Vector3, radius: number): { BasePart }
	local reefsFolder = Workspace:FindFirstChild("Reefs")
	if not reefsFolder then
		return {}
	end

	local nearbyAlgae: { BasePart } = {}

	for _, reef in ipairs(reefsFolder:GetChildren()) do
		if reef:IsA("Folder") or reef:IsA("Model") then
			for _, child in ipairs(reef:GetDescendants()) do
				if child:IsA("BasePart") and string.match(child.Name, "^%w+Algae%d+$") then
					if AlgaeUtils.getAlgaeHeight(child) > 0 then
						local distance = (child.Position - origin).Magnitude
						if distance <= radius then
							table.insert(nearbyAlgae, child)
						end
					end
				end
			end
		end
	end

	table.sort(nearbyAlgae, function(a: BasePart, b: BasePart): boolean
		return (a.Position - origin).Magnitude < (b.Position - origin).Magnitude
	end)

	return nearbyAlgae
end

function BombToken.new(spawnPosition: Vector3, currentTime: number): BombToken?
	local tokensFolder = ReplicatedStorage:FindFirstChild("Tokens")
	if not tokensFolder then
		warn("[BombToken] ReplicatedStorage.Tokens folder not found")
		return nil
	end

	local template = tokensFolder:FindFirstChild("BombToken")
	if not template or (not template:IsA("BasePart") and not template:IsA("Model")) then
		warn("[BombToken] BombToken model not found in ReplicatedStorage.Tokens")
		return nil
	end

	local tokenClone = template:Clone()
	tokenClone.Parent = getClientTokensFolder()

	local tokenPosition = spawnPosition + Vector3.new(0, BOMB_TOKEN_CONFIG.HeightOffset, 0)
	local baseToken = Token.new(
		"BombToken",
		tokenClone,
		tokenPosition,
		BOMB_TOKEN_CONFIG.Duration,
		BOMB_TOKEN_CONFIG.CollectionRadius,
		currentTime
	)

	local self = setmetatable(baseToken, BombToken)
	self.effectRadius = BOMB_TOKEN_CONFIG.EffectRadius
	self.collectAmountPerAlgae = BOMB_TOKEN_CONFIG.CollectAmountPerAlgae

	return (self :: any) :: BombToken
end

function BombToken:collect(availableBagSpace: number): number
	self:markCollected()

	if availableBagSpace <= 0 then
		return 0
	end

	local nearbyAlgae = findNearbyAlgaeParts(self.position, self.effectRadius)
	local totalCollected = 0
	local remainingBagSpace = availableBagSpace

	for _, algaePart in ipairs(nearbyAlgae) do
		if remainingBagSpace < self.collectAmountPerAlgae then
			break
		end

		AlgaeUtils.decreaseAlgaeHeight(algaePart)
		AlgaeUtils.showAlgaeText(algaePart, self.collectAmountPerAlgae)
		totalCollected = totalCollected + self.collectAmountPerAlgae
		remainingBagSpace = remainingBagSpace - self.collectAmountPerAlgae
	end

	return totalCollected
end

return BombToken
