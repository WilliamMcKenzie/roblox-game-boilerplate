--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolConfig = require(ReplicatedStorage.Config.ToolConfig)

local Jet = {}
Jet.__index = Jet

export type Jet = typeof(setmetatable(
	{} :: {
		_part: Part,
		_impact: Part,
		_flame: ParticleEmitter,
		_drips: ParticleEmitter,
		_smoke: ParticleEmitter,
		_light: PointLight,
		_tier: number,
	},
	Jet
))

local flight = 0.22

local function anchor(parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Parent = parent
	return part
end

function Jet.new(parent: Instance): Jet
	local part = anchor(parent)
	local impact = anchor(parent)
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.LightEmission = 1
	flame.EmissionDirection = Enum.NormalId.Front
	flame.Lifetime = NumberRange.new(flight * 0.85, flight)
	flame.Rate = 110
	flame.Rotation = NumberRange.new(-180, 180)
	flame.RotSpeed = NumberRange.new(-200, 200)
	flame.SpreadAngle = Vector2.new(4, 4)
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	flame.Enabled = false
	flame.Parent = part
	local drips = Instance.new("ParticleEmitter")
	drips.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drips.Color = ColorSequence.new(Color3.fromRGB(255, 215, 110), Color3.fromRGB(255, 120, 20))
	drips.LightEmission = 0.9
	drips.Size = NumberSequence.new(0.45, 0.1)
	drips.Speed = NumberRange.new(4, 11)
	drips.Acceleration = Vector3.new(0, -34, 0)
	drips.Lifetime = NumberRange.new(0.4, 0.8)
	drips.SpreadAngle = Vector2.new(65, 65)
	drips.EmissionDirection = Enum.NormalId.Back
	drips.Rate = 36
	drips.Enabled = false
	drips.Parent = impact
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 190, 110))
	smoke.LightEmission = 0.2
	smoke.Size = NumberSequence.new(0.6, 2.4)
	smoke.Transparency = NumberSequence.new(0.8, 1)
	smoke.Speed = NumberRange.new(1, 3)
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Lifetime = NumberRange.new(0.6, 1.1)
	smoke.Rate = 10
	smoke.Enabled = false
	smoke.Parent = impact
	local light = Instance.new("PointLight")
	light.Range = 15
	light.Brightness = 0
	light.Parent = impact
	return setmetatable({
		_part = part,
		_impact = impact,
		_flame = flame,
		_drips = drips,
		_smoke = smoke,
		_light = light,
		_tier = 0,
	}, Jet)
end

function Jet.Update(self: Jet, tier: number, from: Vector3, to: Vector3, touching: boolean)
	local offset = to - from
	local distance = math.max(offset.Magnitude, 0.5)
	local direction = if offset.Magnitude > 0.05 then offset.Unit else Vector3.new(0, 0, -1)
	if self._tier ~= tier then
		self._tier = tier
		local config = ToolConfig[tier]
		self._flame.Color = ColorSequence.new(config.Core, config.Flame)
		self._light.Color = config.Flame:Lerp(Color3.fromRGB(255, 190, 90), 0.5)
		self._flame.Size = NumberSequence.new(0.35, config.Radius * 0.75)
	end
	self._part.CFrame = CFrame.lookAlong(from, direction)
	self._impact.CFrame = CFrame.lookAlong(to - direction * 0.5, direction)
	self._flame.Speed = NumberRange.new(distance / flight)
	self._flame.Enabled = true
	self._drips.Enabled = touching
	self._smoke.Enabled = touching
	self._light.Brightness = if touching then 2.2 + math.noise(os.clock() * 11) * 1.2 else 0.6
end

function Jet.Stop(self: Jet)
	self._flame.Enabled = false
	self._drips.Enabled = false
	self._smoke.Enabled = false
	self._light.Brightness = 0
end

function Jet.Destroy(self: Jet)
	self._part:Destroy()
	self._impact:Destroy()
end

return Jet
