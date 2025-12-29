-- Packet module
-- Exposes a typed packet for harvest requests
-- Client constructs a Packet and sends via Remotes.HarvestPacket:FireServer(packet)

export type Packet = {
	Algae: number,
	Essence: number,
}

local Packet = {}
Packet.__index = Packet

function Packet.new(algaeDelta: number, essenceDelta: number): Packet
	return {
		Algae = algaeDelta,
		Essence = essenceDelta,
	}
end

return Packet
