--!strict

local CaveConfig = require(script.Parent.Parent.Config.CaveConfig)
local Field = require(script.Parent.Field)

local Crystal = {}

local thickness = CaveConfig.LayerThickness
local spacing = CaveConfig.CrystalSpacing
local cache: { [number]: { number } } = {}

function Crystal.Hash(a: number, b: number, c: number): number
	local value = math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453
	return value - math.floor(value)
end

local hash = Crystal.Hash

local function facet(x: number, y: number, layer: number): number
	local best, offset = math.huge, 0
	local baseX, baseY = math.floor(x / spacing), math.floor(y / spacing)
	for cellX = baseX - 1, baseX + 1 do
		for cellY = baseY - 1, baseY + 1 do
			local siteX = (cellX + hash(cellX, cellY, layer)) * spacing
			local siteY = (cellY + hash(cellX, cellY, layer + 37)) * spacing
			local dx, dy = x - siteX, y - siteY
			local distance = dx * dx + dy * dy
			if distance < best then
				best = distance
				local tiltX = (hash(cellX, cellY, layer + 71) - 0.5) * 0.95
				local tiltY = (hash(cellX, cellY, layer + 113) - 0.5) * 0.95
				local lift = (hash(cellX, cellY, layer + 151) - 0.5) * 0.9
				offset = dx * tiltX + dy * tiltY + lift
			end
		end
	end
	return math.clamp(offset, -1, 1)
end

function Crystal.Jitter(index: number): (number, number)
	local x, y = Field.Position(index)
	local half = CaveConfig.Width / 2
	local jitterX = if math.abs(x) >= half then 0 else (hash(index, 3, 9) - 0.5) * 0.6
	local jitterY = if y <= 0 or y >= CaveConfig.Height then 0 else (hash(index, 5, 17) - 0.5) * 0.6
	return x + jitterX, y + jitterY
end

function Crystal.LayerOf(depth: number): number
	return depth // thickness
end

local function layerOffsets(layer: number): { number }
	local cached = cache[layer] :: { number }?
	if cached then
		return cached
	end
	local offsets = table.create(Field.Count, 0)
	for index = 1, Field.Count do
		local x, y = Crystal.Jitter(index)
		offsets[index] = facet(x, y, layer)
	end
	cache[layer] = offsets
	return offsets
end

function Crystal.Surface(index: number, depth: number): number
	if depth >= CaveConfig.Depth - 0.05 then
		return CaveConfig.Depth
	end
	local layer = depth // thickness
	local progress = depth / thickness - layer
	local slide = math.clamp((progress - 0.45) / 0.55, 0, 1)
	slide = slide * slide * (3 - 2 * slide)
	local height = (layer + 0.12 * math.min(progress / 0.45, 1) * (1 - slide) + slide) * thickness
	local offset = layerOffsets(layer)[index] * (1 - slide) + layerOffsets(layer + 1)[index] * slide
	return math.max(0, height + offset)
end

return Crystal
