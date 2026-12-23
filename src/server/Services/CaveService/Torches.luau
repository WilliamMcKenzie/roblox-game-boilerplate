--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ToolConfig = require(ReplicatedStorage.Config.ToolConfig)

local Torches = {}

local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	if material == Enum.Material.SmoothPlastic then
		part.MaterialVariant = "Matte"
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function attach(parent: Instance, handle: Part, part: Part, offset: CFrame)
	part.CFrame = handle.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
end

local function clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("Tier") then
			child:Destroy()
		end
	end
end

function Torches.Give(player: Player, tier: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not character or not humanoid or not backpack then
		return
	end
	clear(character)
	clear(backpack)
	local config = ToolConfig[tier]
	local tool = Instance.new("Tool")
	tool.Name = config.Name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Tier", tier)
	local wood = Color3.fromRGB(105, 66, 38)
	local steel = Color3.fromRGB(95, 100, 118)
	local isMetal = tier >= 3
	local handle = piece(
		"Handle",
		Vector3.new(0.35, 2, 0.35),
		if isMetal then steel else wood,
		Enum.Material.SmoothPlastic
	)
	handle.Parent = tool
	local wrap = piece(
		"Wrap",
		Vector3.new(0.6, 0.7, 0.6),
		if isMetal then config.Flame:Lerp(steel, 0.55) else Color3.fromRGB(60, 38, 30),
		Enum.Material.SmoothPlastic
	)
	attach(tool, handle, wrap, CFrame.new(0, 1.1, 0))
	if isMetal then
		local tank = piece(
			"Tank",
			Vector3.new(0.7, 1.2, 0.7),
			config.Flame:Lerp(steel, 0.3),
			Enum.Material.SmoothPlastic
		)
		attach(tool, handle, tank, CFrame.new(0, -0.2, 0.5))
	end
	local tip = piece("Tip", Vector3.new(0.45, 0.35, 0.45), config.Core, Enum.Material.Neon)
	attach(tool, handle, tip, CFrame.new(0, 1.55, 0))
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = config.Flame:Lerp(Color3.fromRGB(255, 190, 120), 0.65)
	light.Range = config.Light
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = tip
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new(config.Core, config.Flame)
	fire.LightEmission = 1
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	fire.Transparency = NumberSequence.new(0.2, 1)
	fire.Speed = NumberRange.new(2, 3.5)
	fire.Acceleration = Vector3.new(0, 5, 0)
	fire.Lifetime = NumberRange.new(0.25, 0.5)
	fire.Rate = 28
	fire.Rotation = NumberRange.new(-180, 180)
	fire.SpreadAngle = Vector2.new(14, 14)
	fire.Parent = tip
	tool.Grip = CFrame.new(0, -0.5, 0) * CFrame.Angles(math.rad(65), 0, 0)
	tool.Parent = backpack
	humanoid:EquipTool(tool)
end

return Torches
