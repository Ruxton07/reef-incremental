-- Server-only UserData module
-- Stores player data in memory using metatables

local Players = game:GetService("Players")

export type UserData = {
	EquippedItem: string?,
	Algae: number,
	Essence: number,
	
	-- Methods
	setEquippedItem: (self: UserData, itemName: string?) -> (),
	addAlgae: (self: UserData, amount: number) -> (),
	addEssence: (self: UserData, amount: number) -> (),
	applyHarvestPacket: (self: UserData, algaeDelta: number, essenceDelta: number) -> (),
	getSnapshot: (self: UserData) -> { Algae: number, Essence: number, EquippedItem: string? },
}

type UserDataClass = {
	new: () -> UserData,
	get: (player: Player) -> UserData?,
	_store: { [Player]: UserData },
}

local UserData = {} :: UserDataClass
UserData.__index = UserData
UserData._store = {}

-- Create a new UserData instance
function UserData.new(): UserData
	local self = setmetatable({
		EquippedItem = nil,
		Algae = 0,
		Essence = 0,
	}, UserData)
	
	return (self :: any) :: UserData
end

-- Get UserData for a player (or create if doesn't exist)
function UserData.get(player: Player): UserData?
	if not UserData._store[player] then
		UserData._store[player] = UserData.new()
	end
	return UserData._store[player]
end

-- Set the equipped item
function UserData:setEquippedItem(itemName: string?): ()
	self.EquippedItem = itemName
end

-- Apply harvest packet (add both algae and essence)
function UserData:applyHarvestPacket(algaeDelta: number, essenceDelta: number): ()
	self.Algae = self.Algae + algaeDelta
	self.Essence = self.Essence + essenceDelta
end

function UserData:getSnapshot(): { Algae: number, Essence: number, EquippedItem: string? }
	return {
		Algae = self.Algae,
		Essence = self.Essence,
		EquippedItem = self.EquippedItem,
	}
end

-- Clean up when player leaves
Players.PlayerRemoving:Connect(function(player: Player): ()
	UserData._store[player] = nil
end)

return UserData
