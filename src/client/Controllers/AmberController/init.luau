--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local Crystal = require(ReplicatedStorage.Cave.Crystal)
local Field = require(ReplicatedStorage.Cave.Field)
local Layout = require(ReplicatedStorage.Cave.Layout)
local Packets = require(ReplicatedStorage.Packets)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Colliders = require(script.Colliders)
local Inclusions = require(script.Inclusions)
local Key = require(script.Key)
local Surface = require(script.Surface)

local AmberController = {
	Name = "AmberController",
	CaveLoaded = Signal.new() :: Signal.Signal<(number, number)>,
	Melted = Signal.new() :: Signal.Signal<(Player?, Vector3, number)>,
	Bitten = Signal.new() :: Signal.Signal<(number, Vector3, number)>,
	LayerBroken = Signal.new() :: Signal.Signal<Vector3>,
	BubblePopped = Signal.new() :: Signal.Signal<Vector3>,
	DinoFreed = Signal.new() :: Signal.Signal<(number, number)>,
	KeyFound = Signal.new() :: Signal.Signal<string>,
}

local trove = Trove.new()
local caveTrove = trove:Extend()
local field: Field.Field? = nil
local surface: Surface.Surface? = nil
local colliders: Colliders.Colliders? = nil
local inclusions: Inclusions.Inclusions? = nil
local shown: { number } = {}
local display: { number } = {}
local active: { [number]: boolean } = {}
local heat: { [number]: number } = {}
local key: Key.Key? = nil
local colliderClock = 0
local lastBreak = 0
local folder: Folder? = nil

function AmberController.Init(_self: any, _controllers: { [string]: any }) end

function AmberController.SurfaceAt(_self: any, x: number, y: number): number
	return if #shown > 0 then Field.Sample(shown, x, y) else 0
end

function AmberController.Point(_self: any, x: number, y: number): Vector3
	return Vector3.new(x, y, -AmberController:SurfaceAt(x, y))
end

function AmberController.Raycast(_self: any, origin: Vector3, direction: Vector3, length: number): Vector3?
	local unit = direction.Unit
	local previous = 0
	for travelled = 0, length, 0.4 do
		local point = origin + unit * travelled
		if point.Z <= 0 and -point.Z >= AmberController:SurfaceAt(point.X, point.Y) then
			local low, high = previous, travelled
			for _ = 1, 6 do
				local middle = (low + high) / 2
				local probe = origin + unit * middle
				if probe.Z <= 0 and -probe.Z >= AmberController:SurfaceAt(probe.X, probe.Y) then
					high = middle
				else
					low = middle
				end
			end
			return origin + unit * high
		end
		previous = travelled
	end
	return nil
end

function AmberController.Progress(_self: any): number
	local current = field
	if not current then
		return 0
	end
	local deepest = 0
	for x = -14, 14, 2 do
		deepest = math.max(deepest, current:DepthAt(x, CaveConfig.KeyHeight))
	end
	return deepest
end

function AmberController.GetField(_self: any): Field.Field?
	return field
end

local function load(level: number, data: buffer?)
	caveTrove:Clean()
	local nextField = Field.new(level)
	if data then
		nextField:Load(data)
	end
	table.clear(active)
	table.clear(heat)
	shown = table.create(Field.Count, 0)
	display = table.create(Field.Count, 0)
	for index, depth in nextField.Depths do
		display[index] = depth / 256
		shown[index] = Crystal.Surface(index, depth / 256)
	end
	field = nextField
	local parent = folder :: Folder
	colliders = caveTrove:Add(Colliders.Build(nextField.Depths, parent))
	inclusions = caveTrove:Add(Inclusions.Build(level, parent))
	key = caveTrove:Add(Key.Build(parent))
	surface = nil
	local ok, result = pcall(Surface.Build, display, parent)
	if field ~= nextField then
		if ok then
			result:Destroy()
		end
		return
	end
	if ok then
		surface = caveTrove:Add(result)
		for index = 1, Field.Count do
			active[index] = true
		end
	else
		warn(`[AmberController] Amber mesh unavailable: {result}`)
	end
end

local function markChanged(changed: { [number]: number }, heatAmount: number)
	for index in changed do
		active[index] = true
		if heatAmount > 0 then
			heat[index] = math.min(1, (heat[index] or 0) + heatAmount)
		end
	end
end

local function step(dt: number)
	local currentField, currentSurface = field, surface
	if not currentField then
		return
	end
	local moved: { [number]: number } = {}
	local blend = 1 - math.exp(-14 * dt)
	local broken: number? = nil
	for index in active do
		local target = currentField.Depths[index] / 256
		local before = display[index]
		local after = before + (target - before) * blend
		if math.abs(target - after) < 0.01 then
			after = target
			active[index] = nil
		end
		if Crystal.LayerOf(after) > Crystal.LayerOf(before) then
			broken = index
		end
		display[index] = after
		shown[index] = Crystal.Surface(index, after)
		moved[index] = after
	end
	local heated: { [number]: number } = {}
	for index, amount in heat do
		local cooled = amount - dt * 0.8
		if cooled > 0 then
			heat[index] = cooled
		else
			(heat :: any)[index] = nil
		end
		heated[index] = math.max(cooled, 0)
	end
	if currentSurface and (next(moved) or next(heated)) then
		currentSurface:Update(moved, heated)
	end
	if broken and os.clock() - lastBreak > 0.07 then
		lastBreak = os.clock()
		local x, y = Field.Position(broken)
		AmberController.LayerBroken:Fire(Vector3.new(x, y, -shown[broken]))
	end
	colliderClock += dt
	if colliderClock > 0.12 and colliders then
		colliderClock = 0
		colliders:Refresh(currentField.Depths)
	end
	if key then
		key:Update()
	end
	if inclusions then
		inclusions:Update(dt, function(x: number, y: number)
			return Field.Sample(shown, x, y)
		end, function(position: Vector3)
			AmberController.BubblePopped:Fire(position)
		end)
	end
end

function AmberController.Start(_self: any)
	local created = trove:Add(Instance.new("Folder"))
	created.Name = "Amber"
	created.Parent = workspace
	folder = created
	trove:Connect(
		Packets.Melted.OnClientEvent :: any,
		function(player: Player, u: number, v: number, radius: number, amount: number, reward: number)
			local current = field
			if not current then
				return
			end
			local _, changed = current:Melt(u, v, radius, amount)
			markChanged(changed, 0.3)
			local x, y = Field.Decode(u, v)
			AmberController.Melted:Fire(player, AmberController:Point(x, y), reward)
		end
	)
	trove:Connect(
		Packets.Bitten.OnClientEvent :: any,
		function(index: number, u: number, v: number, radius: number, amount: number, reward: number)
			local current = field
			if not current then
				return
			end
			local _, changed = current:Melt(u, v, radius, amount)
			markChanged(changed, 0.12)
			local x, y = Field.Decode(u, v)
			AmberController.Bitten:Fire(index, AmberController:Point(x, y), reward)
		end
	)
	trove:Connect(Packets.DinoFreed.OnClientEvent :: any, function(index: number, reward: number)
		local current = field
		local placement = current and Layout.For(current.Level)[index]
		if not current or not placement then
			return
		end
		local _, changed = Layout.Release(current, placement)
		markChanged(changed, 0.9)
		AmberController.DinoFreed:Fire(index, reward)
	end)
	trove:Connect(Packets.CaveCarved.OnClientEvent :: any, function(depth: number)
		local current = field
		if current then
			local _, changed = current:Carve(0, 3, 6, 6, depth)
			markChanged(changed, 0.5)
		end
	end)
	trove:Connect(Packets.KeyFound.OnClientEvent :: any, function(name: string)
		if key then
			key:Hide()
		end
		AmberController.KeyFound:Fire(name)
	end)
	trove:Connect(Packets.CaveReset.OnClientEvent :: any, function(level: number)
		load(level)
		AmberController.CaveLoaded:Fire(level, 0)
	end)
	trove:Connect(RunService.RenderStepped, step)
	trove:Add(task.defer(function()
		while field == nil and Players.LocalPlayer.Parent do
			local level, mask, data = Packets.GetCave:Fire()
			if field ~= nil then
				return
			end
			if level and data then
				task.spawn(load, level, data)
				AmberController.CaveLoaded:Fire(level, mask)
				return
			end
			task.wait(1)
		end
	end))
end

function AmberController.Destroy(_self: any)
	trove:Destroy()
end

return AmberController
