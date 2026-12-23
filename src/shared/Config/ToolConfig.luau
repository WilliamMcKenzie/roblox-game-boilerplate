--!strict

export type Tool = {
	Name: string,
	Price: number,
	Power: number,
	Radius: number,
	Reach: number,
	Light: number,
	Flame: Color3,
	Core: Color3,
}

local tools: { Tool } = {
	{
		Name = "Torch",
		Price = 0,
		Power = 2.4,
		Radius = 2.6,
		Reach = 9,
		Light = 24,
		Flame = Color3.fromRGB(255, 130, 35),
		Core = Color3.fromRGB(255, 220, 130),
	},
	{
		Name = "Oil Torch",
		Price = 180,
		Power = 3.6,
		Radius = 2.8,
		Reach = 10,
		Light = 27,
		Flame = Color3.fromRGB(255, 105, 25),
		Core = Color3.fromRGB(255, 230, 150),
	},
	{
		Name = "Blowtorch",
		Price = 900,
		Power = 5.2,
		Radius = 3,
		Reach = 11,
		Light = 30,
		Flame = Color3.fromRGB(60, 150, 255),
		Core = Color3.fromRGB(215, 240, 255),
	},
	{
		Name = "Twin Blowtorch",
		Price = 3600,
		Power = 7.5,
		Radius = 3.4,
		Reach = 12,
		Light = 33,
		Flame = Color3.fromRGB(45, 220, 255),
		Core = Color3.fromRGB(230, 255, 255),
	},
	{
		Name = "Flamethrower",
		Price = 10000,
		Power = 10.5,
		Radius = 4,
		Reach = 14,
		Light = 36,
		Flame = Color3.fromRGB(255, 70, 30),
		Core = Color3.fromRGB(255, 245, 180),
	},
	{
		Name = "Plasma Lance",
		Price = 26000,
		Power = 15,
		Radius = 4.5,
		Reach = 16,
		Light = 40,
		Flame = Color3.fromRGB(200, 70, 255),
		Core = Color3.fromRGB(255, 225, 255),
	},
}

return table.freeze(tools)
