--!strict

local CaveConfig = require(script.Parent.Parent.Config.CaveConfig)
local DinoConfig = require(script.Parent.Parent.Config.DinoConfig)
local Field = require(script.Parent.Field)

export type Placement = {
	Species: string,
	X: number,
	Depth: number,
	Turn: number,
	Lane: number,
}

local Layout = {}

local first: { Placement } = {
	{ Species = "Raptor", X = 2, Depth = 7, Turn = 62, Lane = -2 },
	{ Species = "EmberRaptor", X = -13, Depth = 20, Turn = -58, Lane = 3 },
	{ Species = "FernRaptor", X = 13, Depth = 31, Turn = 55, Lane = -4 },
	{ Species = "Raptor", X = -11, Depth = 43, Turn = 60, Lane = 1 },
	{ Species = "EmberRaptor", X = 14, Depth = 55, Turn = -64, Lane = 4 },
	{ Species = "FernRaptor", X = -13, Depth = 66, Turn = -50, Lane = -1 },
	{ Species = "Rex", X = 3, Depth = 79, Turn = 48, Lane = 0 },
}

function Layout.For(level: number): { Placement }
	if level <= 1 then
		return first
	end
	local random = Random.new(level * 7919)
	local result: { Placement } = {}
	for index, base in first do
		local mirror = if random:NextNumber() < 0.5 then -1 else 1
		table.insert(result, {
			Species = if index == #first then "Rex" else base.Species,
			X = math.clamp(base.X * mirror + random:NextNumber(-3, 3), -14, 14),
			Depth = base.Depth + random:NextNumber(-2, 2),
			Turn = base.Turn * mirror,
			Lane = base.Lane,
		})
	end
	return result
end

local function footprint(placement: Placement): (number, number)
	local scale = DinoConfig[placement.Species].Scale
	return math.abs(math.sin(math.rad(placement.Turn))) * 4.6 * scale + 1, 6.6 * scale
end

function Layout.Uncovered(field: Field.Field, placement: Placement): number
	local halfWidth, top = footprint(placement)
	local cleared, total = 0, 0
	for x = placement.X - halfWidth, placement.X + halfWidth do
		for y = 1, top do
			total += 1
			if field:DepthAt(x, y) >= placement.Depth + 0.5 then
				cleared += 1
			end
		end
	end
	return cleared / total
end

function Layout.Release(field: Field.Field, placement: Placement): (number, { [number]: number })
	local halfWidth, top = footprint(placement)
	return field:Carve(placement.X, top / 2, halfWidth + 1.5, top / 2 + 1.5, placement.Depth + 3)
end

function Layout.DigTarget(field: Field.Field, placement: Placement): (number, number, number)
	local bestX, bestY, bestDepth = placement.Lane, 3, math.huge
	for x = placement.Lane - 3, placement.Lane + 3 do
		for y = 1, 6 do
			local depth = field:DepthAt(x, y) + math.abs(x - placement.Lane) * 0.15
			if depth < bestDepth then
				bestX, bestY, bestDepth = x, y, depth
			end
		end
	end
	return bestX, bestY, bestDepth
end

function Layout.KeyFree(field: Field.Field): boolean
	return field:DepthAt(0, CaveConfig.KeyHeight) >= CaveConfig.KeyDepth
end

return Layout
