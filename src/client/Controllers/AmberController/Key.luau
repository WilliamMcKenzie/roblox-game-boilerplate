--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)

local Key = {}
Key.__index = Key

export type Key = typeof(setmetatable({} :: { _model: Model }, Key))

local gold = Color3.fromRGB(255, 200, 60)

local function piece(parent: Instance, size: Vector3, offset: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = CFrame.new(offset)
	part.Color = gold
	part.Material = Enum.Material.Metal
	part.Reflectance = 0.2
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function Key.Build(parent: Instance): Key
	local model = Instance.new("Model")
	model.Name = "Key"
	local shaft = piece(model, Vector3.new(0.45, 3.2, 0.45), Vector3.new(0, -0.6, 0))
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local ring = piece(model, Vector3.new(0.45, 0.85, 0.45), Vector3.zero)
		ring.CFrame = CFrame.new(math.cos(angle) * 0.9, 1.8 + math.sin(angle) * 0.9, 0)
			* CFrame.Angles(0, 0, angle)
	end
	piece(model, Vector3.new(0.9, 0.35, 0.4), Vector3.new(0.6, -2, 0))
	piece(model, Vector3.new(0.7, 0.35, 0.4), Vector3.new(0.5, -1.4, 0))
	local light = Instance.new("PointLight")
	light.Color = gold
	light.Range = 13
	light.Brightness = 1.6
	light.Parent = shaft
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(gold)
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.3, 0)
	sparkle.Speed = NumberRange.new(0.4, 1.5)
	sparkle.Lifetime = NumberRange.new(0.8, 1.6)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rate = 7
	sparkle.Parent = shaft
	model.WorldPivot = CFrame.identity
	model.Parent = parent
	return setmetatable({ _model = model }, Key)
end

function Key.Update(self: Key)
	local now = os.clock()
	self._model:PivotTo(
		CFrame.new(0, CaveConfig.KeyHeight + 0.4 + math.sin(now * 1.4) * 0.2, -CaveConfig.KeyDepth)
			* CFrame.Angles(0, now * 0.9, 0)
	)
end

function Key.Hide(self: Key)
	self._model.Parent = nil
end

function Key.Destroy(self: Key)
	self._model:Destroy()
end

return Key
