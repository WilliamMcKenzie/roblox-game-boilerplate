--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DinoConfig = require(ReplicatedStorage.Config.DinoConfig)
local MeshLibrary = require(script.Parent.MeshLibrary)

local Rig = {}
Rig.__index = Rig

export type Pose = {
	Walk: number,
	Stride: number,
	Breath: number,
	Bite: number,
	Roar: number,
	Look: Vector3?,
	EyeOpen: number,
}

type Joint = {
	Name: string,
	Source: string,
	Parent: string?,
	Side: number,
}

type Bone = {
	Part: MeshPart,
	Offset: Vector3,
	Centre: Vector3,
	Scale: number,
}

type Eye = { Ball: Part, Pupil: Part, Side: number }

export type Rig = typeof(setmetatable(
	{} :: {
		Model: Model,
		Species: DinoConfig.Species,
		HeadFrame: CFrame,
		_bones: { [string]: Bone },
		_eyes: { Eye },
		_faded: number,
		_lamp: Part,
		_glow: PointLight,
	},
	Rig
))

local joints: { Joint } = {
	{ Name = "Body", Source = "Body", Side = 1 },
	{ Name = "Head", Source = "Head", Parent = "Body", Side = 1 },
	{ Name = "Jaw", Source = "Jaw", Parent = "Head", Side = 1 },
	{ Name = "TailBase", Source = "TailBase", Parent = "Body", Side = 1 },
	{ Name = "TailTip", Source = "TailTip", Parent = "TailBase", Side = 1 },
	{ Name = "ThighR", Source = "Thigh", Parent = "Body", Side = 1 },
	{ Name = "ShinR", Source = "Shin", Parent = "ThighR", Side = 1 },
	{ Name = "FootR", Source = "Foot", Parent = "ShinR", Side = 1 },
	{ Name = "ThighL", Source = "Thigh", Parent = "Body", Side = -1 },
	{ Name = "ShinL", Source = "Shin", Parent = "ThighL", Side = -1 },
	{ Name = "FootL", Source = "Foot", Parent = "ShinL", Side = -1 },
	{ Name = "ArmR", Source = "Arm", Parent = "Body", Side = 1 },
	{ Name = "ArmL", Source = "Arm", Parent = "Body", Side = -1 },
}

local eyeCentre = Vector3.new(0.33, 0.3, -0.92)
local eyeRadius = 0.27

local function mirror(vector: Vector3, side: number): Vector3
	return Vector3.new(vector.X * side, vector.Y, vector.Z)
end

local function sphere(color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = color
	part.Material = material
	part.Size = Vector3.one
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent
	return part
end

function Rig.new(speciesId: string, parent: Instance): Rig
	local species = DinoConfig[speciesId]
	local model = Instance.new("Model")
	model.Name = species.Name
	local lamp = sphere(species.Eye, Enum.Material.SmoothPlastic, model)
	lamp.Name = "Lamp"
	lamp.Transparency = 1
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 196, 120)
	glow.Range = 11 * species.Scale
	glow.Brightness = 0
	glow.Parent = lamp
	local self = setmetatable({
		Model = model,
		Species = species,
		HeadFrame = CFrame.identity,
		_bones = {} :: { [string]: Bone },
		_eyes = {} :: { Eye },
		_faded = -1,
		_lamp = lamp,
		_glow = glow,
	}, Rig)
	for _, joint in joints do
		local source = MeshLibrary.Sources[joint.Source]
		local part = MeshLibrary.Get(speciesId, joint.Source, joint.Side < 0)
		local scale = species.PartScale[joint.Source] or 1
		local parentPivot, parentScale = Vector3.zero, 1
		if joint.Parent then
			local parentJoint: Joint? = nil
			for _, candidate in joints do
				if candidate.Name == joint.Parent then
					parentJoint = candidate
				end
			end
			local found = parentJoint :: Joint
			parentPivot = mirror(MeshLibrary.Sources[found.Source].Pivot, joint.Side)
			parentScale = species.PartScale[found.Source] or 1
		end
		part.Size = (source.Max - source.Min) * scale * species.Scale
		part.Transparency = 1
		part.Parent = model
		self._bones[joint.Name] = {
			Part = part,
			Offset = (mirror(source.Pivot, joint.Side) - parentPivot) * parentScale * species.Scale,
			Centre = mirror((source.Min + source.Max) / 2, joint.Side) * scale * species.Scale,
			Scale = scale * species.Scale,
		}
	end
	local sources = MeshLibrary.Sources
	local thighTop, shinTop, footTop = sources.Thigh.Pivot.Y, sources.Shin.Pivot.Y, sources.Foot.Pivot.Y
	local legs = (thighTop - shinTop) * (species.PartScale.Thigh or 1)
		+ (shinTop - footTop) * (species.PartScale.Shin or 1)
		+ footTop * (species.PartScale.Foot or 1)
	self._bones.Body.Offset += Vector3.new(0, (legs - thighTop) * species.Scale, 0)
	for _, side in { -1, 1 } do
		table.insert(self._eyes, {
			Ball = sphere(species.Eye, Enum.Material.Neon, model),
			Pupil = sphere(Color3.fromRGB(6, 8, 16), Enum.Material.SmoothPlastic, model),
			Side = side,
		})
	end
	model.Parent = parent
	return self
end

function Rig.Fade(self: Rig, visibility: number, eyes: number)
	local key = math.round(visibility * 50) * 100 + math.round(eyes * 50)
	if key == self._faded then
		return
	end
	self._faded = key
	for _, bone in self._bones do
		bone.Part.Transparency = 1 - visibility
	end
	for _, eye in self._eyes do
		eye.Ball.Transparency = 1 - eyes
		eye.Pupil.Transparency = 1 - eyes
	end
end

local function swing(phase: number, amount: number): (number, number, number)
	local thigh = math.sin(phase) * 0.62 * amount
	local lift = math.max(0, math.cos(phase)) * amount
	return thigh, -lift * 0.75, lift * 0.5 - thigh * 0.45
end

function Rig.Pose(self: Rig, root: CFrame, pose: Pose)
	local walk = pose.Walk
	local stride = pose.Stride
	local breath = math.sin(pose.Breath * 1.8)
	local bob = math.abs(math.sin(stride)) * 0.18 * walk
	local thighR, shinR, footR = swing(stride, walk)
	local thighL, shinL, footL = swing(stride + math.pi, walk)
	local sway = math.sin(stride) * 0.12 * walk + math.sin(pose.Breath * 1.1) * 0.05
	local rotations: { [string]: CFrame } = {
		Body = CFrame.Angles(
			pose.Roar * 0.22 - pose.Bite * 0.3 + breath * 0.01,
			sway * 0.4,
			math.sin(stride) * 0.04 * walk
		),
		Head = CFrame.Angles(
			pose.Roar * 0.35 + pose.Bite * 0.1 + math.sin(stride * 2) * 0.05 * walk + breath * 0.02,
			-sway * 0.4,
			0
		),
		Jaw = CFrame.Angles(-0.03 - pose.Roar * 0.62 - math.sin(pose.Bite * math.pi) * 0.5, 0, 0),
		TailBase = CFrame.Angles(breath * 0.02 - pose.Roar * 0.12, -sway * 1.5, 0),
		TailTip = CFrame.Angles(breath * 0.03, -sway * 2.2, 0),
		ThighR = CFrame.Angles(thighR, 0, 0),
		ShinR = CFrame.Angles(shinR, 0, 0),
		FootR = CFrame.Angles(footR, 0, 0),
		ThighL = CFrame.Angles(thighL, 0, 0),
		ShinL = CFrame.Angles(shinL, 0, 0),
		FootL = CFrame.Angles(footL, 0, 0),
		ArmR = CFrame.Angles(breath * 0.05 + pose.Roar * 0.5 + math.sin(stride) * 0.15 * walk, 0, 0),
		ArmL = CFrame.Angles(breath * 0.05 + pose.Roar * 0.5 - math.sin(stride) * 0.15 * walk, 0, 0),
	}
	local base = root * CFrame.new(0, bob, -pose.Bite * 1.1)
	local frames: { [string]: CFrame } = {}
	local parts: { BasePart } = {}
	local targets: { CFrame } = {}
	for _, joint in joints do
		local bone = self._bones[joint.Name]
		local parentFrame = if joint.Parent then frames[joint.Parent] else base
		local frame = parentFrame * CFrame.new(bone.Offset) * rotations[joint.Name]
		frames[joint.Name] = frame
		table.insert(parts, bone.Part)
		table.insert(targets, frame * CFrame.new(bone.Centre))
	end
	local headFrame = frames.Head
	self.HeadFrame = headFrame
	local scale = self._bones.Head.Scale
	local open = math.clamp(pose.EyeOpen, 0.02, 1)
	for _, eye in self._eyes do
		local centre = mirror(eyeCentre, eye.Side) * scale
		local outward = Vector3.new(eye.Side * 0.93, 0.05, -0.36).Unit
		local direction = outward
		local look = pose.Look
		if look then
			local wanted = headFrame:PointToObjectSpace(look) - centre
			if wanted.Magnitude > 0.1 then
				wanted = wanted.Unit
				local facing = math.clamp(wanted:Dot(outward), -1, 1)
				direction =
					outward:Lerp(wanted, if facing > 0.75 then 1 else 0.5 + math.max(facing, 0) * 0.4).Unit
			end
		end
		local radius = eyeRadius * scale
		eye.Ball.Size = Vector3.new(2, 2 * open, 2) * radius
		eye.Pupil.Size = Vector3.new(0.42, 1.45 * open, 0.3) * radius
		table.insert(parts, eye.Ball)
		table.insert(targets, headFrame * CFrame.new(centre))
		table.insert(parts, eye.Pupil)
		table.insert(targets, headFrame * CFrame.lookAlong(centre + direction * radius * 0.9, direction))
	end
	workspace:BulkMoveTo(parts, targets, Enum.BulkMoveMode.FireCFrameChanged)
end

function Rig.Light(self: Rig, viewer: Vector3?, brightness: number)
	self._glow.Brightness = brightness
	if viewer and brightness > 0.01 then
		local head = self.HeadFrame.Position
		local offset = viewer - head
		if offset.Magnitude > 0.1 then
			local reach = math.min(3.2 * self.Species.Scale, offset.Magnitude)
			self._lamp.CFrame = CFrame.new(head + offset.Unit * reach + Vector3.new(0, 0.8, 0))
		end
	end
end

function Rig.Destroy(self: Rig)
	self.Model:Destroy()
end

return Rig
