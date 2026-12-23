--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)

local Inclusions = {}
Inclusions.__index = Inclusions

type Speck = {
	Part: Part,
	X: number,
	Y: number,
	Depth: number,
	Phase: number,
	Bubble: boolean,
	Alive: boolean,
}

export type Inclusions = typeof(setmetatable(
	{} :: {
		_folder: Folder,
		_specks: { Speck },
		_clock: number,
	},
	Inclusions
))

local viewDepth = 14

function Inclusions.Build(level: number, parent: Instance): Inclusions
	local folder = Instance.new("Folder")
	folder.Name = "AmberInclusions"
	folder.Parent = parent
	local random = Random.new(level * 131)
	local specks: { Speck } = {}
	for index = 1, 420 do
		local isBubble = index % 4 ~= 0
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Material = Enum.Material.SmoothPlastic
		local x = random:NextNumber(-CaveConfig.Width / 2 + 1, CaveConfig.Width / 2 - 1)
		local y = random:NextNumber(0.8, CaveConfig.Height - 0.8)
		local depth = random:NextNumber(1, CaveConfig.Depth - 1)
		if isBubble then
			part.Shape = Enum.PartType.Ball
			part.Size = Vector3.one * (0.14 + random:NextNumber() ^ 3 * 0.75)
			part.Color = Color3.fromRGB(255, 205, 95)
			part.Reflectance = 0.15
			part.Transparency = 0.35
			part.CFrame = CFrame.new(x, y, -depth)
		else
			part.Size = Vector3.new(random:NextNumber(1, 3.2), random:NextNumber(0.8, 2.4), 0.05)
			part.Color = Color3.fromRGB(255, 180, 60)
			part.Reflectance = 0.2
			part.Transparency = 0.72
			part.CFrame = CFrame.new(x, y, -depth)
				* CFrame.Angles(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-3, 3))
		end
		table.insert(specks, {
			Part = part,
			X = x,
			Y = y,
			Depth = depth,
			Phase = random:NextNumber(0, 6),
			Bubble = isBubble,
			Alive = true,
		})
	end
	return setmetatable({ _folder = folder, _specks = specks, _clock = 0 }, Inclusions)
end

function Inclusions.Update(
	self: Inclusions,
	dt: number,
	surfaceAt: (x: number, y: number) -> number,
	onPop: (position: Vector3) -> ()
)
	self._clock += dt
	if self._clock < 0.1 then
		return
	end
	self._clock = 0
	local now = os.clock()
	for _, speck in self._specks do
		if speck.Alive then
			local gap = speck.Depth - surfaceAt(speck.X, speck.Y)
			if gap < 0.3 then
				speck.Alive = false
				if speck.Part.Parent and speck.Bubble then
					onPop(speck.Part.Position)
				end
				speck.Part:Destroy()
			elseif gap < viewDepth then
				if not speck.Part.Parent then
					speck.Part.Parent = self._folder
				end
				if speck.Bubble then
					speck.Part.CFrame =
						CFrame.new(speck.X, speck.Y + math.sin(now * 0.6 + speck.Phase) * 0.12, -speck.Depth)
				end
			end
		end
	end
end

function Inclusions.Destroy(self: Inclusions)
	for _, speck in self._specks do
		speck.Part:Destroy()
	end
	self._folder:Destroy()
end

return Inclusions
