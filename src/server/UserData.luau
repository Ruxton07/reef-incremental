-- Server-only UserData module
-- Stores player data as Attributes on the Player to allow client read access while restricting writes to server

local UserData = {}

export type Stats = {
	EquippedItem: string?,
	Algae: number,
	Essence: number,
}

local DEFAULTS: Stats = {
	EquippedItem = "",
	Algae = 0,
	Essence = 0,
}

function UserData.init(player: Player): ()
	-- Initialize attributes if missing
	for key, value in pairs(DEFAULTS) do
		if player:GetAttribute(key) == nil then
			player:SetAttribute(key, value)
		end
	end
end

function UserData.get(player: Player): Stats
	return {
		EquippedItem = player:GetAttribute("EquippedItem") or "",
		Algae = player:GetAttribute("Algae") or 0,
		Essence = player:GetAttribute("Essence") or 0,
	}
end

function UserData.setEquippedItem(player: Player, itemName: string?): ()
	player:SetAttribute("EquippedItem", itemName or "")
end

function UserData.addHarvest(player: Player, algaeDelta: number, essenceDelta: number): ()
	local algae = player:GetAttribute("Algae") or 0
	local essence = player:GetAttribute("Essence") or 0
	player:SetAttribute("Algae", algae + algaeDelta)
	player:SetAttribute("Essence", essence + essenceDelta)
end

return UserData
