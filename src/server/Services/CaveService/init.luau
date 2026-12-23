--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local DinoConfig = require(ReplicatedStorage.Config.DinoConfig)
local ToolConfig = require(ReplicatedStorage.Config.ToolConfig)
local Field = require(ReplicatedStorage.Cave.Field)
local Layout = require(ReplicatedStorage.Cave.Layout)
local Packets = require(ReplicatedStorage.Packets)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Admin = require(script.Admin)
local Torches = require(script.Torches)
local World = require(script.World)

local CaveService = { Name = "CaveService" }

local services: { [string]: any } = {}
local trove = Trove.new()
local field = Field.new(1)
local placements = Layout.For(1)
local freed: { [number]: boolean } = {}
local nextBite: { [number]: number } = {}
local carry: { [Player]: number } = {}
local lastMelt: { [Player]: number } = {}
local world: World.World? = nil
local keyFound = false
local freeThreshold = 0.72

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function pay(player: Player, amount: number): number
	local data = services.DataService:GetData(player)
	if not data then
		return 0
	end
	local total = (carry[player] or 0) + amount
	local whole = math.floor(total)
	carry[player] = total - whole
	if whole > 0 then
		services.DataService:Set(player, { "Cash" }, math.min(data.Cash + whole, 9007199254740991))
	end
	return whole
end

local function payEveryone(amount: number): number
	local whole = math.floor(amount + 0.5)
	for _, player in Players:GetPlayers() do
		pay(player, whole)
	end
	return whole
end

local function toolTier(player: Player): number
	local data = services.DataService:GetData(player)
	return math.clamp(if data then data.ToolTier else 1, 1, #ToolConfig)
end

local function freeDino(index: number)
	if freed[index] or not placements[index] then
		return
	end
	freed[index] = true
	nextBite[index] = os.clock() + 3
	local placement = placements[index]
	local volume = Layout.Release(field, placement)
	local reward = payEveryone(volume * field:Value(placement.Depth))
	Packets.DinoFreed:FireAllClients(index, reward)
end

local function checkDinos()
	for index, placement in placements do
		if not freed[index] and Layout.Uncovered(field, placement) >= freeThreshold then
			freeDino(index)
		end
	end
end

local function reset(level: number)
	field = Field.new(level)
	placements = Layout.For(level)
	table.clear(freed)
	table.clear(nextBite)
	keyFound = false
	Packets.CaveReset:FireAllClients(level)
	local current = world
	if current then
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				character:PivotTo(current.Spawn + Vector3.new(math.random(-4, 4), 3, 0))
			end
		end
	end
end

local function checkKey()
	if keyFound or not Layout.KeyFree(field) then
		return
	end
	local position = Vector3.new(0, CaveConfig.KeyHeight, -CaveConfig.KeyDepth)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - position).Magnitude <= CaveConfig.KeyRadius then
			keyFound = true
			Packets.KeyFound:FireAllClients(player.DisplayName)
			local level = math.min(field.Level + 1, 50)
			trove:Add(task.delay(CaveConfig.ResetDelay, reset, level))
			return
		end
	end
end

local function onMelt(player: Player, u: number, v: number)
	local root = rootOf(player)
	if not root or keyFound or not services.DataService:GetData(player) then
		return
	end
	local now = os.clock()
	local elapsed = math.min(now - (lastMelt[player] or 0), 1.5 / CaveConfig.MeltRate)
	lastMelt[player] = now
	local tool = ToolConfig[toolTier(player)]
	local x, y = Field.Decode(u, v)
	local depth = field:DepthAt(x, y)
	if (root.Position - Vector3.new(x, y, -depth)).Magnitude > tool.Reach + CaveConfig.ReachSlack then
		return
	end
	u, v = Field.Encode(x, y)
	local radius = math.round(tool.Radius * 64) / 64
	local amount = math.round(tool.Power * elapsed * 1024) / 1024
	local volume = field:Melt(u, v, radius, amount)
	local reward = pay(player, volume * field:Value(depth))
	Packets.Melted:FireAllClients(player, u, v, radius, amount, reward)
end

local function bite(index: number)
	local placement = placements[index]
	local species = DinoConfig[placement.Species]
	local x, y, depth = Layout.DigTarget(field, placement)
	if depth >= CaveConfig.KeyDepth + 2 then
		return
	end
	local u, v = Field.Encode(x, y)
	local radius = math.round(species.BiteRadius * 64) / 64
	local amount = math.round(species.BitePower * 1024) / 1024
	local volume = field:Melt(u, v, radius, amount)
	local reward = payEveryone(volume * field:Value(depth))
	Packets.Bitten:FireAllClients(index, u, v, radius, amount, reward)
end

local function step()
	local now = os.clock()
	if not keyFound then
		for index in freed do
			if now >= nextBite[index] then
				nextBite[index] = now + DinoConfig[placements[index].Species].BiteInterval
				bite(index)
			end
		end
	end
end

local function buyTool(player: Player)
	local data = services.DataService:GetData(player)
	if not data then
		return
	end
	local nextTool = ToolConfig[data.ToolTier + 1]
	if not nextTool or data.Cash < nextTool.Price then
		return
	end
	local tier = data.ToolTier + 1
	if services.DataService:AdjustCash(player, -nextTool.Price) then
		services.DataService:Set(player, { "ToolTier" }, tier)
		services.DataService:RequestSave(player)
		Torches.Give(player, tier)
	end
end

local function setupPlayer(player: Player)
	local function onCharacter(character: Model)
		character:WaitForChild("Humanoid", 10)
		player:WaitForChild("Backpack", 10)
		task.wait()
		if player.Character == character then
			Torches.Give(player, toolTier(player))
		end
	end
	trove:Connect(player.CharacterAdded, onCharacter)
	trove:Connect(player.Chatted, function(message: string)
		Admin.Run({
			Amber = function(target: Player, amount: number)
				services.DataService:AdjustCash(target, amount)
			end,
			Tool = function(target: Player, tier: number)
				services.DataService:Set(target, { "ToolTier" }, math.clamp(tier, 1, #ToolConfig))
				Torches.Give(target, toolTier(target))
			end,
			Dig = function(_target: Player, depth: number)
				local target = math.clamp(depth, 0, CaveConfig.Depth)
				field:Carve(0, 3, 6, 6, target)
				Packets.CaveCarved:FireAllClients(target)
			end,
			Free = function(_target: Player, index: number)
				freeDino(index)
			end,
			Level = function(_target: Player, level: number)
				reset(math.clamp(level, 1, 50))
			end,
		}, player, message)
	end)
	local character = player.Character
	if character then
		task.spawn(onCharacter, character)
	end
end

function CaveService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function CaveService.Start(_self: any)
	local built = World.Build()
	world = built
	trove:Add(built.Root)
	Packets.GetCave.OnServerInvoke = function(_player: Player)
		local mask = 0
		for index in freed do
			mask = bit32.bor(mask, bit32.lshift(1, index))
		end
		return field.Level, mask, field:Serialize()
	end
	trove:Connect(Packets.Melt.OnServerEvent :: any, onMelt)
	trove:Connect(built.ForgePrompt.Triggered, buyTool)
	trove:Connect(services.DataService.PlayerLoaded, setupPlayer)
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		carry[player] = nil
		lastMelt[player] = nil
	end)
	trove:Connect(RunService.Heartbeat, step)
	trove:Add(task.spawn(function()
		while true do
			task.wait(0.25)
			checkDinos()
			checkKey()
		end
	end))
end

function CaveService.Destroy(_self: any)
	Packets.GetCave.OnServerInvoke = nil
	trove:Destroy()
end

return CaveService
