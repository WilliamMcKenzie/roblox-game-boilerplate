--!strict

local Packet = require(script.Parent.Packet)

local Packets = {
	Ping = Packet("Ping"):Response(Packet.NumberF64):RateLimit(5, 1),
	GetCave = Packet("GetCave")
		:Response(Packet.NumberU8, Packet.NumberU32, Packet.BufferLong)
		:RateLimit(3, 5),
	Melt = Packet("Melt", Packet.NumberU16, Packet.NumberU16):RateLimit(14, 1),
	Melted = Packet(
		"Melted",
		Packet.Instance,
		Packet.NumberU16,
		Packet.NumberU16,
		Packet.NumberF32,
		Packet.NumberF32,
		Packet.NumberU32
	),
	Bitten = Packet(
		"Bitten",
		Packet.NumberU8,
		Packet.NumberU16,
		Packet.NumberU16,
		Packet.NumberF32,
		Packet.NumberF32,
		Packet.NumberU32
	),
	DinoFreed = Packet("DinoFreed", Packet.NumberU8, Packet.NumberU32),
	CaveCarved = Packet("CaveCarved", Packet.NumberF32),
	KeyFound = Packet("KeyFound", Packet.String),
	CaveReset = Packet("CaveReset", Packet.NumberU8),
}

return Packets
