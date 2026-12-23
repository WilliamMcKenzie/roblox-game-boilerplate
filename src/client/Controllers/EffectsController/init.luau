--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Shards = require(script.Shards)
local Sounds = require(script.Sounds)

local EffectsController = {
	Name = "EffectsController",
	AmberLanded = Signal.new() :: Signal.Signal<number>,
}

local controllers: { [string]: any } = {}
local trove = Trove.new()
local shards: Shards.Shards? = nil
local shake = 0
local punch = 0
local appliedPunch = 0
local flameSound: Sound? = nil
local shakeStep = "AmberShake"

function EffectsController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function EffectsController.InFlight(_self: any): number
	return if shards then shards.InFlight else 0
end

function EffectsController.Shake(_self: any, amount: number)
	if not GuiService.ReducedMotionEnabled then
		shake = math.max(shake, amount)
	end
end

function EffectsController.Punch(_self: any, amount: number)
	if not GuiService.ReducedMotionEnabled then
		punch = amount
	end
end

function EffectsController.Play(_self: any, name: string, pitch: number?)
	Sounds.Play(name, pitch)
end

local function burst(position: Vector3, count: number, force: number)
	local current = shards
	if current then
		for _ = 1, count do
			local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 3
			current:Spawn(position + spread, 0, false, force)
		end
	end
end

local function collect(position: Vector3, reward: number)
	local current = shards
	if current and reward > 0 and not current:Spawn(position, reward, true, 9) then
		EffectsController.AmberLanded:Fire(reward)
	end
end

local function step(dt: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local collector = if root and root:IsA("BasePart") then root.Position else nil
	if shards then
		shards:Update(dt, collector, function(value: number)
			Sounds.Play("Collect", 1 + math.min(math.log10(value + 1) * 0.12, 0.5))
			EffectsController.AmberLanded:Fire(value)
		end)
	end
	local sound = flameSound
	if sound then
		local target = if controllers.TorchController:IsMelting() then 0.4 else 0
		sound.Volume += (target - sound.Volume) * math.min(1, dt * 10)
	end
end

local function shakeCamera(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.FieldOfView -= appliedPunch
	punch *= math.exp(-dt * 5)
	appliedPunch = if math.abs(punch) > 0.05 then punch else 0
	camera.FieldOfView += appliedPunch
	if shake > 0.01 then
		local now = os.clock() * 22
		camera.CFrame *= CFrame.new(math.noise(now, 1) * shake, math.noise(now, 7) * shake, 0) * CFrame.Angles(
			0,
			0,
			math.noise(now, 13) * shake * 0.05
		)
		shake *= math.exp(-dt * 5.5)
	end
end

function EffectsController.Start(_self: any)
	shards = trove:Add(Shards.new())
	local sound = trove:Add(Sounds.Create("Flame"))
	sound.Looped = true
	sound.Volume = 0
	sound:Play()
	flameSound = sound
	local amber = controllers.AmberController
	trove:Connect(amber.Melted, function(player: Player?, position: Vector3, reward: number)
		if player == Players.LocalPlayer then
			collect(position, reward)
		end
	end)
	trove:Connect(amber.Bitten, function(_index: number, position: Vector3, reward: number)
		collect(position, reward)
		burst(position, 2, 7)
		Sounds.Play("Bite")
	end)
	trove:Connect(amber.LayerBroken, function(position: Vector3)
		burst(position, 3, 8)
		Sounds.Play("Crack")
		EffectsController:Shake(0.12)
	end)
	trove:Connect(amber.BubblePopped, function(position: Vector3)
		burst(position, 1, 4)
	end)
	trove:Connect(amber.DinoFreed, function(_index: number, reward: number)
		EffectsController.AmberLanded:Fire(reward)
	end)
	trove:Connect(amber.KeyFound, function()
		Sounds.Play("Victory")
		EffectsController:Punch(12)
	end)
	trove:Connect(controllers.DinoController.Discovered, function()
		Sounds.Play("Discover")
		EffectsController:Shake(0.35)
		EffectsController:Punch(-6)
	end)
	trove:Connect(controllers.DinoController.Freed, function(_species: string, position: Vector3)
		Sounds.Play("Shatter")
		burst(position, 26, 17)
		EffectsController:Shake(1.1)
		EffectsController:Punch(10)
	end)
	trove:Connect(RunService.RenderStepped, step)
	RunService:BindToRenderStep(shakeStep, Enum.RenderPriority.Camera.Value + 1, shakeCamera)
end

function EffectsController.Destroy(_self: any)
	pcall(RunService.UnbindFromRenderStep, RunService, shakeStep)
	trove:Destroy()
	Sounds.Destroy()
end

return EffectsController
