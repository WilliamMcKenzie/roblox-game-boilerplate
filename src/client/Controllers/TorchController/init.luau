--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local ToolConfig = require(ReplicatedStorage.Config.ToolConfig)
local Field = require(ReplicatedStorage.Cave.Field)
local Packets = require(ReplicatedStorage.Packets)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Jet = require(script.Jet)

type AimMode = "Pointer" | "Forward"
type Beam = { Jet: Jet.Jet, Target: Vector3, Until: number }

local TorchController = { Name = "TorchController" }

local controllers: { [string]: any } = {}
local trove = Trove.new()
local beams: { [Player]: Beam } = {}
local held: { [string]: AimMode? } = {}
local sendClock = 0
local isMelting = false
local folder: Folder? = nil

function TorchController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

local function tipOf(player: Player): BasePart?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local tip = tool and tool:FindFirstChild("Tip")
	return if tip and tip:IsA("BasePart") then tip else nil
end

local function tierOf(player: Player): number
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local tier = tool and tool:GetAttribute("Tier")
	return if type(tier) == "number" then math.clamp(tier, 1, #ToolConfig) else 1
end

local function beamFor(player: Player): Beam
	local beam = beams[player]
	if not beam then
		beam = { Jet = Jet.new(folder :: Folder), Target = Vector3.zero, Until = 0 }
		beams[player] = beam
	end
	return beam
end

function TorchController.SetHeld(_self: any, source: string, mode: AimMode?)
	held[source] = mode
end

function TorchController.IsMelting(_self: any): boolean
	return isMelting
end

local function aim(origin: Vector3, mode: AimMode, reach: number): (Vector3, boolean)
	local camera = workspace.CurrentCamera
	local amber = controllers.AmberController
	local direction: Vector3
	if camera and mode == "Pointer" then
		local location = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(location.X, location.Y)
		local far = amber:Raycast(ray.Origin, ray.Direction, 70) or (ray.Origin + ray.Direction * 45)
		local start = ray.Origin
		if start.Z <= 0 and -start.Z >= amber:SurfaceAt(start.X, start.Y) then
			local nearest = ray.Direction.Unit * math.max(4, (origin - start):Dot(ray.Direction.Unit))
			far = amber:Raycast(start + nearest, ray.Direction, 60) or (start + nearest * 3)
		end
		direction = far - origin
	elseif camera then
		direction = camera.CFrame.LookVector * Vector3.new(1, 0.5, 1)
	else
		direction = Vector3.new(0, 0, -1)
	end
	if direction.Magnitude < 0.1 then
		direction = Vector3.new(0, 0, -1)
	end
	local hit = amber:Raycast(origin, direction, reach)
	if hit then
		return hit, true
	end
	return origin + direction.Unit * reach, false
end

local function step(dt: number)
	local now = os.clock()
	local localPlayer = Players.LocalPlayer
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local _, current = next(held)
	local mode: AimMode? = current :: any
	isMelting = false
	sendClock += dt
	local tip = tipOf(localPlayer)
	if mode and tip and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		local tier = tierOf(localPlayer)
		local origin = root.Position + Vector3.new(0, 0.8, 0)
		local target, touching = aim(origin, mode, ToolConfig[tier].Reach)
		isMelting = true
		humanoid.AutoRotate = false
		local flat = (target - root.Position) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 0.5 then
			root.CFrame = root.CFrame:Lerp(CFrame.lookAlong(root.Position, flat.Unit), math.min(1, dt * 14))
		end
		beamFor(localPlayer).Jet:Update(tier, tip.Position, target, touching)
		if touching and sendClock >= 1 / CaveConfig.MeltRate then
			sendClock = 0
			local u, v = Field.Encode(target.X, target.Y)
			Packets.Melt:Fire(u, v)
		end
	else
		if humanoid then
			humanoid.AutoRotate = true
		end
		if beams[localPlayer] then
			beams[localPlayer].Jet:Stop()
		end
	end
	for player, beam in beams do
		if player ~= localPlayer then
			local otherTip = tipOf(player)
			if otherTip and now < beam.Until then
				beam.Jet:Update(tierOf(player), otherTip.Position, beam.Target, true)
			else
				beam.Jet:Stop()
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local otherTip = tipOf(player)
		local glow = otherTip and otherTip:FindFirstChild("Glow")
		if glow and glow:IsA("PointLight") then
			glow.Brightness = 2.1
				+ math.noise(now * 3.1, player.UserId % 997) * 0.7
				+ math.noise(now * 9) * 0.25
		end
	end
end

function TorchController.Start(_self: any)
	local created = trove:Add(Instance.new("Folder"))
	created.Name = "Flames"
	created.Parent = workspace
	folder = created
	task.spawn(function()
		for _ = 1, 10 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				return
			end
			task.wait(0.5)
		end
	end)
	trove:Connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held.Mouse = "Pointer" :: AimMode
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			held.Gamepad = "Forward"
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held.Mouse = nil
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			held.Gamepad = nil
		end
	end)
	trove:Connect(UserInputService.WindowFocusReleased, function()
		table.clear(held)
	end)
	trove:Connect(controllers.AmberController.Melted, function(player: Player?, position: Vector3)
		if player and player ~= Players.LocalPlayer then
			local beam = beamFor(player)
			beam.Target = position
			beam.Until = os.clock() + 0.25
		end
	end)
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		local beam = beams[player]
		if beam then
			beam.Jet:Destroy()
			beams[player] = nil
		end
	end)
	trove:Connect(RunService.RenderStepped, step)
end

function TorchController.Destroy(_self: any)
	for _, beam in beams do
		beam.Jet:Destroy()
	end
	table.clear(beams)
	trove:Destroy()
end

return TorchController
