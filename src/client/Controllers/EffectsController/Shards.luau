--!strict

local Shards = {}
Shards.__index = Shards

type Shard = {
	Part: BasePart,
	Velocity: Vector3,
	Spin: CFrame,
	Born: number,
	Value: number,
	Collected: boolean,
	Life: number,
}

export type Shards = typeof(setmetatable(
	{} :: {
		InFlight: number,
		_folder: Folder,
		_active: { Shard },
		_free: { BasePart },
	},
	Shards
))

local limit = 90
local gravity = Vector3.new(0, -42, 0)

function Shards.new(): Shards
	local folder = Instance.new("Folder")
	folder.Name = "AmberShards"
	folder.Parent = workspace
	return setmetatable({
		InFlight = 0,
		_folder = folder,
		_active = {} :: { Shard },
		_free = {} :: { BasePart },
	}, Shards)
end

local function make(): BasePart
	local part = Instance.new("WedgePart")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	return part
end

function Shards.Spawn(
	self: Shards,
	position: Vector3,
	value: number,
	isCollected: boolean,
	force: number
): boolean
	if #self._active >= limit then
		return false
	end
	local part = table.remove(self._free) or make()
	local size = 0.25 + math.random() * 0.4
	part.Size = Vector3.new(size * 0.6, size * 1.5, size)
	part.Color = Color3.fromRGB(255, 140 + math.random(0, 60), 20 + math.random(0, 50))
	part.Transparency = 0.1
	part.CFrame = CFrame.new(position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	part.Parent = self._folder
	self.InFlight += value
	table.insert(self._active, {
		Part = part,
		Velocity = Vector3.new((math.random() - 0.5) * 1.6, 0.4 + math.random() * 0.8, 0.5 + math.random())
			* force,
		Spin = CFrame.Angles(math.random() * 0.25, math.random() * 0.25, math.random() * 0.25),
		Born = os.clock(),
		Value = value,
		Collected = isCollected,
		Life = 0.9 + math.random() * 0.5,
	})
	return true
end

function Shards.Update(self: Shards, dt: number, collector: Vector3?, onLand: (value: number) -> ())
	local now = os.clock()
	for index = #self._active, 1, -1 do
		local shard = self._active[index]
		local age = now - shard.Born
		local position = shard.Part.Position
		local isDone = age > shard.Life + 1.2
		if shard.Collected and collector and age > 0.28 then
			local offset = collector - position
			local speed = 18 + (age - 0.28) * 90
			if offset.Magnitude < speed * dt + 0.8 then
				isDone = true
			else
				position += offset.Unit * speed * dt
			end
		else
			shard.Velocity += gravity * dt
			position += shard.Velocity * dt
			if position.Y < 0.2 then
				position = Vector3.new(position.X, 0.2, position.Z)
				shard.Velocity = shard.Velocity * Vector3.new(0.5, -0.35, 0.5)
			end
			if not shard.Collected then
				shard.Part.Transparency = math.clamp(age / shard.Life, 0.1, 1)
				isDone = age > shard.Life
			end
		end
		if isDone then
			self.InFlight = math.max(0, self.InFlight - shard.Value)
			shard.Part.Parent = nil
			table.insert(self._free, shard.Part)
			table.remove(self._active, index)
			if shard.Collected then
				onLand(shard.Value)
			end
		else
			shard.Part.CFrame = CFrame.new(position) * shard.Part.CFrame.Rotation * shard.Spin
		end
	end
end

function Shards.Destroy(self: Shards)
	self._folder:Destroy()
	for _, part in self._free do
		part:Destroy()
	end
end

return Shards
