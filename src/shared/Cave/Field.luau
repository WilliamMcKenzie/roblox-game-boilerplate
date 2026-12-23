--!strict

local CaveConfig = require(script.Parent.Parent.Config.CaveConfig)

local Field = {}
Field.__index = Field

local width = CaveConfig.Width
local height = CaveConfig.Height
local columns = width + 1
local rows = height + 1
local unit = 256
local maxDepth = CaveConfig.Depth * unit
local sideLimit = math.floor(CaveConfig.SideSlope * unit)
local riseLimit = math.floor(CaveConfig.RiseSlope * unit)
local floorLimit = math.floor(CaveConfig.FloorSlope * unit)

Field.Columns = columns
Field.Rows = rows
Field.Count = columns * rows

export type Field = typeof(setmetatable(
	{} :: {
		Level: number,
		Depths: { number },
		_queue: { number },
	},
	Field
))

function Field.new(level: number): Field
	return setmetatable({
		Level = level,
		Depths = table.create(Field.Count, 0),
		_queue = {},
	}, Field)
end

function Field.Index(column: number, row: number): number
	return row * columns + column + 1
end

function Field.Position(index: number): (number, number)
	local zero = index - 1
	return zero % columns - width / 2, zero // columns
end

function Field.Encode(x: number, y: number): (number, number)
	local u = math.clamp(math.round((x + width / 2) * 64), 0, width * 64)
	local v = math.clamp(math.round(y * 64), 0, height * 64)
	return u, v
end

function Field.Decode(u: number, v: number): (number, number)
	return math.clamp(u / 64, 0, width) - width / 2, math.clamp(v / 64, 0, height)
end

function Field.Hardness(self: Field, depth: number): number
	return (CaveConfig.BaseHardness + CaveConfig.DepthHardness * depth / CaveConfig.Depth)
		* CaveConfig.LevelHardness ^ (self.Level - 1)
end

function Field.Value(self: Field, depth: number): number
	return (1 + depth / 40) * CaveConfig.LevelValue ^ (self.Level - 1)
end

function Field.Sample(depths: { number }, x: number, y: number): number
	local fx = math.clamp(x + width / 2, 0, width - 0.001)
	local fy = math.clamp(y, 0, height - 0.001)
	local column, row = math.floor(fx), math.floor(fy)
	local ax, ay = fx - column, fy - row
	local index = row * columns + column + 1
	local low = depths[index] * (1 - ax) + depths[index + 1] * ax
	local high = depths[index + columns] * (1 - ax) + depths[index + columns + 1] * ax
	return low * (1 - ay) + high * ay
end

function Field.DepthAt(self: Field, x: number, y: number): number
	return Field.Sample(self.Depths, x, y) / unit
end

local function relax(self: Field, changed: { [number]: number }): number
	local depths = self.Depths
	local queue = self._queue
	local head = 1
	local extra = 0
	local function pull(index: number, minimum: number)
		local depth = depths[index]
		if depth < minimum then
			if not changed[index] then
				changed[index] = depth
			end
			extra += minimum - depth
			depths[index] = minimum
			table.insert(queue, index)
		end
	end
	while head <= #queue do
		local index = queue[head]
		head += 1
		local depth = depths[index]
		local zero = index - 1
		local column, row = zero % columns, zero // columns
		if column > 0 then
			pull(index - 1, depth - sideLimit)
		end
		if column < columns - 1 then
			pull(index + 1, depth - sideLimit)
		end
		if row > 0 then
			pull(index - columns, depth - (if row <= CaveConfig.FloorRows then floorLimit else riseLimit))
		end
		if row < rows - 1 then
			pull(index + columns, depth - riseLimit)
		end
	end
	table.clear(queue)
	return extra / unit
end

function Field.Melt(
	self: Field,
	u: number,
	v: number,
	radius: number,
	amount: number
): (number, { [number]: number })
	local x, y = Field.Decode(u, v)
	local depths = self.Depths
	local queue = self._queue
	local changed: { [number]: number } = {}
	local volume = 0
	local centre = x + width / 2
	for row = math.max(0, math.ceil(y - radius)), math.min(rows - 1, math.floor(y + radius)) do
		for column = math.max(0, math.ceil(centre - radius)), math.min(columns - 1, math.floor(centre + radius)) do
			local dx, dy = column - centre, row - y
			local falloff = 1 - (dx * dx + dy * dy) / (radius * radius)
			if falloff > 0 then
				local index = row * columns + column + 1
				local before = depths[index]
				local step = math.floor(amount * falloff * unit / self:Hardness(before / unit))
				local after = math.min(maxDepth, before + step)
				if after > before then
					changed[index] = before
					depths[index] = after
					volume += (after - before) / unit
					table.insert(queue, index)
				end
			end
		end
	end
	volume += relax(self, changed)
	return volume, changed
end

function Field.Carve(
	self: Field,
	x: number,
	y: number,
	radiusX: number,
	radiusY: number,
	depth: number
): (number, { [number]: number })
	local depths = self.Depths
	local queue = self._queue
	local changed: { [number]: number } = {}
	local volume = 0
	local target = math.min(maxDepth, math.floor(depth * unit))
	for index = 1, Field.Count do
		local px, py = Field.Position(index)
		local dx, dy = (px - x) / radiusX, (py - y) / radiusY
		if dx * dx + dy * dy <= 1 and depths[index] < target then
			changed[index] = depths[index]
			volume += (target - depths[index]) / unit
			depths[index] = target
			table.insert(queue, index)
		end
	end
	volume += relax(self, changed)
	return volume, changed
end

function Field.Serialize(self: Field): buffer
	local result = buffer.create(Field.Count * 2)
	for index, depth in self.Depths do
		buffer.writeu16(result, (index - 1) * 2, depth)
	end
	return result
end

function Field.Load(self: Field, data: buffer)
	for index = 1, Field.Count do
		self.Depths[index] = buffer.readu16(data, (index - 1) * 2)
	end
end

return Field
