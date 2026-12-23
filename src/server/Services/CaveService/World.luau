--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)

local StudStyle = require(script.Parent.Parent.Parent.Utils.StudStyle)

local World = {}

export type World = {
	Root: Folder,
	ForgePrompt: ProximityPrompt,
	Spawn: CFrame,
}

local Block = StudStyle.Block
local halfWidth = CaveConfig.Width / 2
local height = CaveConfig.Height
local front = CaveConfig.RoomLength
local back = -(CaveConfig.Depth + 8)
local floorColor = Color3.fromRGB(44, 48, 92)
local wallColor = Color3.fromRGB(38, 44, 96)
local ledgeColors = {
	Color3.fromRGB(46, 54, 118),
	Color3.fromRGB(36, 42, 98),
	Color3.fromRGB(58, 70, 148),
}
local trimColor = Color3.fromRGB(84, 88, 128)
local ironColor = Color3.fromRGB(62, 64, 84)

local function shell(parent: Instance)
	local length = front - back
	local middle = (front + back) / 2
	local across = CaveConfig.Width + 16
	Block(parent, CFrame.new(0, -4, middle), Vector3.new(across, 8, length), floorColor, {
		Name = "Floor",
		Checker = true,
		Faces = { Enum.NormalId.Top },
	})
	Block(parent, CFrame.new(0, height + 4, middle), Vector3.new(across, 8, length), wallColor, {
		Name = "Ceiling",
		Checker = true,
		StudTile = 8,
		Faces = { Enum.NormalId.Bottom },
	})
	for _, side in { -1, 1 } do
		Block(
			parent,
			CFrame.new(side * (halfWidth + 4), height / 2, middle),
			Vector3.new(8, height, length),
			wallColor,
			{
				Name = "Wall",
				Checker = true,
				StudTile = 8,
				Faces = { if side < 0 then Enum.NormalId.Right else Enum.NormalId.Left },
			}
		)
	end
	local ends: { { Z: number, Face: Enum.NormalId } } = {
		{ Z = front + 4, Face = Enum.NormalId.Front },
		{ Z = back - 4, Face = Enum.NormalId.Back },
	}
	for _, wall in ends do
		Block(parent, CFrame.new(0, height / 2, wall.Z), Vector3.new(across, height, 8), wallColor, {
			Name = "Wall",
			Checker = true,
			StudTile = 8,
			Faces = { wall.Face },
		})
	end
end

local function ledges(parent: Instance, random: Random)
	for z = 8, front - 8, 8 do
		for _, side in { -1, 1 } do
			local y = 0
			while y < height do
				local tall = math.min(height - y, random:NextInteger(1, 2) * 4)
				local depth = random:NextInteger(1, 4)
				if y > 8 then
					depth += 2
				end
				Block(
					parent,
					CFrame.new(side * (halfWidth - depth / 2), y + tall / 2, z - 4),
					Vector3.new(depth, tall, 8),
					ledgeColors[random:NextInteger(1, #ledgeColors)],
					{
						Name = "Rock",
						StudTile = 8,
						Faces = {
							if side < 0 then Enum.NormalId.Right else Enum.NormalId.Left,
							Enum.NormalId.Front,
							Enum.NormalId.Back,
							Enum.NormalId.Bottom,
							Enum.NormalId.Top,
						},
					}
				)
				y += tall
			end
		end
	end
end

local sides = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

local function spike(parent: Instance, x: number, z: number, downward: boolean, random: Random)
	local color = ledgeColors[random:NextInteger(1, #ledgeColors)]
	local offset = 0
	for _, girth in { 4, 2, 1 } do
		local tall = random:NextInteger(1, 3)
		local y = if downward then height - offset - tall / 2 else offset + tall / 2
		local faces = table.clone(sides)
		table.insert(faces, if downward then Enum.NormalId.Bottom else Enum.NormalId.Top)
		Block(parent, CFrame.new(x, y, z), Vector3.new(girth, tall, girth), color, {
			Name = if downward then "Stalactite" else "Stalagmite",
			Faces = faces,
		})
		offset += tall
	end
end

local function spikes(parent: Instance, random: Random)
	for _ = 1, 22 do
		spike(parent, random:NextInteger(-9, 9) * 2, random:NextInteger(2, 17) * 2, true, random)
	end
	for _, spot in { { -17, 8 }, { 17, 6 }, { 18, 16 }, { 16, 28 }, { -18, 33 } } do
		spike(parent, spot[1], spot[2], false, random)
	end
end

local function door(parent: Instance)
	local z = front - 1
	Block(parent, CFrame.new(0, 6, z), Vector3.new(12, 12, 2), Color3.fromRGB(70, 74, 120), {
		Name = "Door",
		Faces = { Enum.NormalId.Front },
	})
	local frame: StudStyle.Options = { Name = "DoorFrame", Surface = "weld" }
	for _, side in { -1, 1 } do
		Block(parent, CFrame.new(side * 7, 7, z - 0.5), Vector3.new(2, 14, 3), trimColor, frame)
	end
	Block(parent, CFrame.new(0, 13, z - 0.5), Vector3.new(12, 2, 3), trimColor, frame)
	local lock = Block(
		parent,
		CFrame.new(0, 6, z - 1.25) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(0.5, 3, 3),
		Color3.fromRGB(255, 170, 50),
		{ Name = "Lock", Shape = Enum.PartType.Cylinder, Faces = {} }
	)
	lock.Material = Enum.Material.Neon
	Block(
		parent,
		CFrame.new(0, 6, z - 1.5),
		Vector3.new(0.5, 1.5, 0.25),
		Color3.fromRGB(15, 12, 20),
		{ Faces = {} }
	)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 160, 60)
	glow.Range = 14
	glow.Brightness = 0.8
	glow.Parent = lock
end

local function forge(parent: Instance): ProximityPrompt
	local model = Instance.new("Model")
	model.Name = "Forge"
	local at = CFrame.new(-12, 0, 22)
	local weld: StudStyle.Options = { Surface = "weld" }
	local base = Block(
		model,
		at * CFrame.new(0, 1, 0),
		Vector3.new(8, 2, 4),
		Color3.fromRGB(116, 70, 78),
		{ Name = "Base" }
	)
	model.PrimaryPart = base
	Block(model, at * CFrame.new(0, 2.5, 0), Vector3.new(9, 1, 5), ironColor, weld)
	local coals = Block(
		model,
		at * CFrame.new(-2, 3.25, 0),
		Vector3.new(4, 0.5, 3),
		Color3.fromRGB(255, 120, 30),
		{ Faces = {} }
	)
	coals.Material = Enum.Material.Neon
	Block(model, at * CFrame.new(2, 3.5, 0), Vector3.new(1, 1, 1), ironColor, weld)
	Block(model, at * CFrame.new(2, 4.5, 0), Vector3.new(3, 1, 2), trimColor, weld)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 130, 50)
	light.Range = 18
	light.Brightness = 1.4
	light.Parent = coals
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60))
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.18, 0)
	embers.Speed = NumberRange.new(1.5, 4)
	embers.Lifetime = NumberRange.new(0.8, 1.8)
	embers.Rate = 9
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Parent = coals
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Forge"
	prompt.ActionText = "Trade amber"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	model.Parent = parent
	return prompt
end

function World.Build(): World
	local root = Instance.new("Folder")
	root.Name = "Cave"
	local random = Random.new(20)
	shell(root)
	ledges(root, random)
	spikes(root, random)
	door(root)
	local prompt = forge(root)
	local spawnFrame = CFrame.new(0, 0.5, 19)
	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Anchored = true
	spawnPoint.Size = Vector3.new(8, 1, 8)
	spawnPoint.CFrame = spawnFrame - Vector3.new(0, 0.95, 0)
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.Neutral = true
	spawnPoint.Duration = 0
	spawnPoint.Parent = root
	root.Parent = workspace
	return { Root = root, ForgePrompt = prompt, Spawn = spawnFrame }
end

return World
