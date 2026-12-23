--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local Layout = require(ReplicatedStorage.Cave.Layout)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Rig = require(script.Rig)

type Dino = {
	Rig: Rig.Rig,
	Placement: Layout.Placement,
	State: "Frozen" | "Leaping" | "Working",
	Since: number,
	Root: CFrame,
	Goal: Vector3,
	Visible: number,
	Discovered: boolean,
	EyeOpen: number,
	Stride: number,
	Speed: number,
	BiteAt: number,
	Breath: number,
}

local DinoController = {
	Name = "DinoController",
	Discovered = Signal.new() :: Signal.Signal<(string, Vector3)>,
	Freed = Signal.new() :: Signal.Signal<(string, Vector3)>,
}

local controllers: { [string]: any } = {}
local trove = Trove.new()
local dinos: { [number]: Dino } = {}
local folder: Folder? = nil
local generation = 0
local freedEarly: { [number]: boolean } = {}

function DinoController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

local function frozenRoot(placement: Layout.Placement): CFrame
	return CFrame.new(placement.X, 0, -placement.Depth)
		* CFrame.Angles(0, math.pi + math.rad(placement.Turn), 0)
end

local function nearestTorch(position: Vector3): (number, Vector3?)
	local best, found = math.huge, nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local distance = (root.Position - position).Magnitude
			if distance < best then
				best, found = distance, root.Position + Vector3.new(0, 1.5, 0)
			end
		end
	end
	return best, found
end

local function smooth(value: number): number
	local clamped = math.clamp(value, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

local function clearAll()
	generation += 1
	for _, dino in dinos do
		dino.Rig:Destroy()
	end
	table.clear(dinos)
	table.clear(freedEarly)
end

local function startWorking(dino: Dino)
	dino.State = "Working"
	dino.Since = os.clock()
	dino.Goal = dino.Root.Position
end

local function loadCave(level: number, mask: number)
	clearAll()
	local mine = generation
	for index, placement in Layout.For(level) do
		local ok, rig = pcall(Rig.new, placement.Species, folder :: Folder)
		if not ok then
			warn(`[DinoController] {placement.Species} mesh unavailable: {rig}`)
			return
		end
		if mine ~= generation then
			rig:Destroy()
			return
		end
		local dino: Dino = {
			Rig = rig,
			Placement = placement,
			State = "Frozen",
			Since = os.clock(),
			Root = frozenRoot(placement),
			Goal = Vector3.zero,
			Visible = 0,
			Discovered = false,
			EyeOpen = 0,
			Stride = 0,
			Speed = 0,
			BiteAt = -10,
			Breath = index * 1.7,
		}
		dinos[index] = dino
		if freedEarly[index] or bit32.btest(mask, bit32.lshift(1, index)) then
			dino.Discovered = true
			dino.EyeOpen = 1
			startWorking(dino)
		end
	end
end

local function updateFrozen(dino: Dino, dt: number, now: number)
	local head = dino.Rig.HeadFrame.Position
	local distance, look = nearestTorch(if now - dino.Since < 0.2 then dino.Root.Position else head)
	local span = CaveConfig.RevealFar - CaveConfig.RevealNear
	local target = smooth((CaveConfig.RevealFar - distance) / span)
	dino.Visible += (target - dino.Visible) * math.min(1, dt * 4)
	local covered = -head.Z - controllers.AmberController:SurfaceAt(head.X, head.Y)
	if not dino.Discovered and distance < CaveConfig.RevealNear + 3 and covered < 7 then
		dino.Discovered = true
		DinoController.Discovered:Fire(dino.Placement.Species, head)
	end
	if dino.Discovered then
		dino.EyeOpen = math.min(1, dino.EyeOpen + dt * 5)
	end
	local blink = if math.sin(now * 0.9 + dino.Breath * 0.01) > 0.997 then 0.1 else 1
	dino.Rig:Pose(dino.Root, {
		Walk = 0,
		Stride = 0.6,
		Breath = 0,
		Bite = 0,
		Roar = 0.18,
		Look = look,
		EyeOpen = dino.EyeOpen * blink,
	})
	dino.Rig:Fade(dino.Visible, if dino.Discovered then dino.Visible else 0)
	dino.Rig:Light(look, if dino.Discovered then dino.Visible * 1.8 else 0)
end

local function updateLeaping(dino: Dino, dt: number, now: number)
	local elapsed = now - dino.Since
	dino.Visible = math.min(1, dino.Visible + dt * 6)
	local start = frozenRoot(dino.Placement)
	local travel = smooth(elapsed / 0.7)
	local position = start.Position:Lerp(start.Position + Vector3.new(0, 0, 5), travel)
	position += Vector3.new(0, math.sin(travel * math.pi) * 2.5, 0)
	local turn = math.rad(dino.Placement.Turn) * (1 - travel)
	dino.Root = CFrame.new(position) * CFrame.Angles(0, math.pi + turn, 0)
	local roar = smooth((elapsed - 0.6) / 0.25) * smooth((2.3 - elapsed) / 0.4)
	dino.Rig:Pose(dino.Root, {
		Walk = 0,
		Stride = 0,
		Breath = elapsed * (1 + roar * 6),
		Bite = 0,
		Roar = roar,
		Look = nil,
		EyeOpen = 1,
	})
	dino.Rig:Fade(dino.Visible, 1)
	dino.Rig:Light(nil, 0)
	if elapsed > 2.5 then
		startWorking(dino)
	end
end

local function updateWorking(dino: Dino, dt: number, now: number)
	dino.Breath += dt
	dino.Visible = math.min(1, dino.Visible + dt * 3)
	local position = dino.Root.Position
	local offset = (dino.Goal - position) * Vector3.new(1, 0, 1)
	local distance = offset.Magnitude
	local speed = if distance > 0.3 then math.min(distance * 3, 15) else 0
	dino.Speed += (speed - dino.Speed) * math.min(1, dt * 8)
	local heading = if distance > 1.5 then offset.Unit else Vector3.new(0, 0, -1)
	local facing = dino.Root.LookVector:Lerp(heading, math.min(1, dt * 7))
	if facing.Magnitude < 0.05 then
		facing = dino.Root.RightVector
	end
	if distance > 0.05 then
		position += offset.Unit * math.min(distance, dino.Speed * dt)
	end
	position = Vector3.new(position.X, position.Y * math.max(0, 1 - dt * 8), position.Z)
	dino.Root = CFrame.lookAlong(position, Vector3.new(facing.X, 0, facing.Z).Unit)
	dino.Stride += dino.Speed * dt * 0.9 / dino.Rig.Species.Scale
	local bite = math.clamp((now - dino.BiteAt) / 0.4, 0, 1)
	dino.Rig:Pose(dino.Root, {
		Walk = math.clamp(dino.Speed / 6, 0, 1),
		Stride = dino.Stride,
		Breath = dino.Breath,
		Bite = math.sin(bite * math.pi),
		Roar = 0,
		Look = nil,
		EyeOpen = if math.sin(now * 1.1 + dino.Placement.Depth) > 0.995 then 0.1 else 1,
	})
	dino.Rig:Fade(dino.Visible, 1)
end

local function step(dt: number)
	local now = os.clock()
	for _, dino in dinos do
		if dino.State == "Frozen" then
			updateFrozen(dino, dt, now)
		elseif dino.State == "Leaping" then
			updateLeaping(dino, dt, now)
		else
			updateWorking(dino, dt, now)
		end
	end
end

function DinoController.Start(_self: any)
	local created = trove:Add(Instance.new("Folder"))
	created.Name = "Dinos"
	created.Parent = workspace
	folder = created
	local amber = controllers.AmberController
	trove:Connect(amber.CaveLoaded, function(level: number, mask: number)
		task.spawn(loadCave, level, mask)
	end)
	trove:Connect(amber.DinoFreed, function(index: number)
		local dino = dinos[index]
		if not dino then
			freedEarly[index] = true
		elseif dino.State == "Frozen" then
			dino.State = "Leaping"
			dino.Since = os.clock()
			dino.Discovered = true
			dino.EyeOpen = 1
			DinoController.Freed:Fire(dino.Placement.Species, dino.Rig.HeadFrame.Position)
		end
	end)
	trove:Connect(amber.Bitten, function(index: number, position: Vector3)
		local dino = dinos[index]
		if dino and dino.State == "Working" then
			local reach = 6 * dino.Rig.Species.Scale
			dino.Goal = Vector3.new(dino.Placement.Lane, 0, position.Z + reach)
			dino.BiteAt = os.clock()
		end
	end)
	trove:Connect(RunService.RenderStepped, step)
end

function DinoController.Destroy(_self: any)
	clearAll()
	trove:Destroy()
end

return DinoController
