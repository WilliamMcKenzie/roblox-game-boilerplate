--!strict

export type Species = {
	Name: string,
	Palette: { Color3 },
	Quill: Color3,
	Eye: Color3,
	Scale: number,
	PartScale: { [string]: number },
	BiteInterval: number,
	BitePower: number,
	BiteRadius: number,
}

local species: { [string]: Species } = {
	Raptor = {
		Name = "Raptor",
		Palette = {
			Color3.fromRGB(226, 138, 54),
			Color3.fromRGB(62, 118, 205),
			Color3.fromRGB(40, 80, 165),
			Color3.fromRGB(20, 28, 72),
		},
		Quill = Color3.fromRGB(30, 38, 92),
		Eye = Color3.fromRGB(50, 230, 240),
		Scale = 0.82,
		PartScale = { Head = 1.18, Jaw = 1.18 },
		BiteInterval = 0.9,
		BitePower = 0.8,
		BiteRadius = 2.2,
	},
	EmberRaptor = {
		Name = "Ember Raptor",
		Palette = {
			Color3.fromRGB(250, 205, 120),
			Color3.fromRGB(215, 70, 45),
			Color3.fromRGB(160, 35, 35),
			Color3.fromRGB(50, 14, 24),
		},
		Quill = Color3.fromRGB(255, 140, 40),
		Eye = Color3.fromRGB(255, 225, 70),
		Scale = 0.88,
		PartScale = { Head = 1.18, Jaw = 1.18, Arm = 1.1 },
		BiteInterval = 0.75,
		BitePower = 1.1,
		BiteRadius = 2.4,
	},
	FernRaptor = {
		Name = "Fern Raptor",
		Palette = {
			Color3.fromRGB(232, 214, 140),
			Color3.fromRGB(70, 165, 95),
			Color3.fromRGB(32, 110, 75),
			Color3.fromRGB(10, 45, 45),
		},
		Quill = Color3.fromRGB(230, 90, 130),
		Eye = Color3.fromRGB(255, 120, 190),
		Scale = 0.76,
		PartScale = { Head = 1.24, Jaw = 1.24 },
		BiteInterval = 0.55,
		BitePower = 0.9,
		BiteRadius = 2,
	},
	Rex = {
		Name = "Rex",
		Palette = {
			Color3.fromRGB(205, 165, 110),
			Color3.fromRGB(120, 70, 150),
			Color3.fromRGB(78, 42, 112),
			Color3.fromRGB(28, 14, 48),
		},
		Quill = Color3.fromRGB(45, 24, 66),
		Eye = Color3.fromRGB(255, 80, 50),
		Scale = 1.12,
		PartScale = { Head = 1.62, Jaw = 1.62, Arm = 0.6, Thigh = 1.2, Shin = 1.15, Foot = 1.2 },
		BiteInterval = 1.2,
		BitePower = 3.2,
		BiteRadius = 3.4,
	},
}

return table.freeze(species)
