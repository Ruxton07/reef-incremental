-- TokenManager module
-- Manages spawning, updating, and collecting client-side fish ability tokens

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BombToken = require(script.Parent.BombToken)
local Packet = require(ReplicatedStorage.Shared.Packet)
local Dictionary = require(ReplicatedStorage.Shared.Dictionary)

type TokenLike = BombToken.BombToken

local TokenManager = {}

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local harvestEvent = remotes:WaitForChild("HarvestPacket")

local activeTokens: { TokenLike } = {}

local function removeTokenAtIndex(index: number): ()
	local token = activeTokens[index]
	if token then
		token:destroy()
		table.remove(activeTokens, index)
	end
end

function TokenManager.spawnToken(tokenType: string, spawnPosition: Vector3, currentTime: number): TokenLike?
	local token: TokenLike? = nil

	if tokenType == "BombToken" then
		token = BombToken.new(spawnPosition, currentTime)
	else
		warn("[TokenManager] Unsupported token type:", tokenType)
	end

	if token then
		table.insert(activeTokens, token)
	end

	return token
end

function TokenManager.trySpawnFishAbilityToken(fishType: string, spawnPosition: Vector3, currentTime: number): ()
	local fishData = Dictionary.Fish[fishType]
	if not fishData or not fishData.AbilityToken then
		return
	end

	local abilityTokenData = fishData.AbilityToken
	if math.random() > abilityTokenData.SpawnChance then
		return
	end

	TokenManager.spawnToken(abilityTokenData.TokenType, spawnPosition, currentTime)
end

function TokenManager.update(currentTime: number, playerAlgae: number, playerBagCapacity: number): number
	local predictedPlayerAlgae = playerAlgae
	local character = player.Character
	local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
	local playerPosition = humanoidRootPart and humanoidRootPart:IsA("BasePart") and humanoidRootPart.Position or nil

	for index = #activeTokens, 1, -1 do
		local token = activeTokens[index]

		if not token.model or not token.model.Parent then
			table.remove(activeTokens, index)
		elseif token:hasExpired(currentTime) then
			removeTokenAtIndex(index)
		else
			token:updateVisuals(currentTime)

			if playerPosition and token:canCollect(playerPosition) then
				local availableBagSpace = math.max(0, playerBagCapacity - predictedPlayerAlgae)
				local collectedAmount = token:collect(availableBagSpace)

				if collectedAmount > 0 then
					harvestEvent:FireServer(Packet.new(collectedAmount, 0))
					predictedPlayerAlgae = predictedPlayerAlgae + collectedAmount
				end

				removeTokenAtIndex(index)
			end
		end
	end

	return predictedPlayerAlgae
end

function TokenManager.clearAllTokens(): ()
	for index = #activeTokens, 1, -1 do
		removeTokenAtIndex(index)
	end
end

return TokenManager
