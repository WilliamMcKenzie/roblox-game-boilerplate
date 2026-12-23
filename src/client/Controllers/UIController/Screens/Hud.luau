--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local DinoConfig = require(ReplicatedStorage.Config.DinoConfig)
local ToolConfig = require(ReplicatedStorage.Config.ToolConfig)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Types = require(script.Parent.Parent.Types)

local Hud = {}

local affordable = Color3.fromRGB(120, 235, 110)
local tooExpensive = Color3.fromRGB(255, 105, 90)
local suffixes = { "K", "M", "B", "T", "Qa", "Qi" }

local function format(value: number): string
	if value < 10000 then
		return tostring(math.floor(value))
	end
	local tier = math.min(math.floor(math.log10(value) / 3), #suffixes)
	return string.format("%.1f%s", value / 1000 ^ tier, suffixes[tier])
end

local function find(root: Instance, name: string, class: string): any
	local found = root:FindFirstChild(name, true)
	if not found or not found:IsA(class) then
		error(`{root:GetFullName()} needs a {class} named {name}`)
	end
	return found
end

function Hud.new(context: Types.Context, gui: ScreenGui): Types.Screen
	local trove = Trove.new()
	local controllers = context.Controllers
	local amount: TextLabel = find(gui, "Amount", "TextLabel")
	local amountScale: UIScale = find(gui, "AmountScale", "UIScale")
	local toolName: TextLabel = find(gui, "ToolName", "TextLabel")
	local fill: Frame = find(gui, "Fill", "Frame")
	local distance: TextLabel = find(gui, "Distance", "TextLabel")
	local hint: TextLabel = find(gui, "Hint", "TextLabel")
	local banner: Frame = find(gui, "Banner", "Frame")
	local bannerScale: UIScale = find(gui, "BannerScale", "UIScale")
	local title: TextLabel = find(gui, "Title", "TextLabel")
	local subtitle: TextLabel = find(gui, "Subtitle", "TextLabel")
	local fade: Frame = find(gui, "Fade", "Frame")
	local meltButton: TextButton = find(gui, "MeltButton", "TextButton")
	local sign: BillboardGui = find(gui, "ForgeSign", "BillboardGui")
	local signName: TextLabel = find(sign, "NextTool", "TextLabel")
	local signPrice: TextLabel = find(sign, "Price", "TextLabel")

	local cash, tier, displayed = 0, 1, 0
	local hasLoaded = false
	local hasMelted = false
	local bannerToken = 0

	sign.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:Add(sign)
	banner.Visible = false

	local function showBanner(text: string, detail: string, color: Color3, duration: number)
		bannerToken += 1
		local token = bannerToken
		title.Text = text
		title.TextColor3 = color
		subtitle.Text = detail
		banner.Visible = true
		bannerScale.Scale = if GuiService.ReducedMotionEnabled then 1 else 0.4
		TweenService:Create(
			bannerScale,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		task.delay(duration, function()
			if token == bannerToken then
				banner.Visible = false
			end
		end)
	end

	local function meltHint(): string
		local input = UserInputService.PreferredInput
		if input == Enum.PreferredInput.Touch then
			return "Hold MELT on the amber"
		elseif input == Enum.PreferredInput.Gamepad then
			return "Hold R2 on the amber"
		end
		return "Hold click on the amber"
	end

	local function refreshForge()
		local cave = workspace:FindFirstChild("Cave")
		local forge = cave and cave:FindFirstChild("Forge")
		local base = forge and forge:FindFirstChild("Base")
		if not base or not base:IsA("BasePart") then
			return
		end
		sign.Adornee = base
		local prompt = base:FindFirstChildOfClass("ProximityPrompt")
		local nextTool = ToolConfig[tier + 1]
		if nextTool then
			local canBuy = cash >= nextTool.Price
			signName.Text = nextTool.Name
			signPrice.Text = `{format(math.min(cash, nextTool.Price))} / {format(nextTool.Price)} amber`
			signPrice.TextColor3 = if canBuy then affordable else tooExpensive
			if prompt then
				prompt.ActionText = if canBuy
					then `Get {nextTool.Name}`
					else `Need {format(nextTool.Price - cash)} more amber`
			end
		else
			signName.Text = "Best tool!"
			signPrice.Text = "Nothing left to forge"
			signPrice.TextColor3 = affordable
			if prompt then
				prompt.Enabled = false
			end
		end
	end

	trove:Add(controllers.DataController:Observe({ "Cash" }, function(value: any)
		cash = if type(value) == "number" then value else 0
		if not hasLoaded then
			hasLoaded = true
			displayed = cash
		end
		refreshForge()
	end))
	trove:Add(controllers.DataController:Observe({ "ToolTier" }, function(value: any)
		local nextTier = if type(value) == "number" then math.clamp(value, 1, #ToolConfig) else 1
		if nextTier > tier and hasLoaded and hasMelted then
			local tool = ToolConfig[nextTier]
			showBanner(string.upper(tool.Name), "It melts faster and wider", tool.Flame, 2.2)
			controllers.EffectsController:Play("Upgrade")
			controllers.EffectsController:Punch(8)
		end
		tier = nextTier
		toolName.Text = ToolConfig[tier].Name
		refreshForge()
	end))
	trove:Connect(controllers.EffectsController.AmberLanded, function()
		amountScale.Scale = 1.12
	end)
	trove:Connect(controllers.AmberController.Melted, function(player: Player?)
		if player == Players.LocalPlayer then
			hasMelted = true
		end
	end)
	trove:Connect(controllers.DinoController.Discovered, function(_species: string)
		showBanner("IT'S LOOKING AT YOU", "Melt it out", Color3.fromRGB(80, 235, 245), 2.4)
	end)
	trove:Connect(controllers.DinoController.Freed, function(speciesId: string)
		local species = DinoConfig[speciesId]
		showBanner(`{string.upper(species.Name)} FREED`, "It eats amber for you", species.Eye, 3)
	end)
	trove:Connect(controllers.AmberController.KeyFound, function(name: string)
		showBanner(
			"KEY FOUND",
			`{name} reached the key. A deeper cave is next.`,
			Color3.fromRGB(255, 205, 70),
			7
		)
		task.delay(CaveConfig.ResetDelay - 1.2, function()
			TweenService:Create(fade, TweenInfo.new(0.9), { BackgroundTransparency = 0 }):Play()
		end)
	end)
	trove:Connect(controllers.AmberController.CaveLoaded, function(level: number)
		fade.BackgroundTransparency = 0
		TweenService:Create(fade, TweenInfo.new(1.4), { BackgroundTransparency = 1 }):Play()
		if level > 1 then
			showBanner(`CAVE {level}`, "Harder amber, richer rewards", Color3.fromRGB(255, 190, 80), 3)
		end
		refreshForge()
	end)
	local meltTouch: InputObject? = nil
	trove:Connect(meltButton.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			meltTouch = input
			controllers.TorchController:SetHeld("Button", "Forward")
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if input == meltTouch then
			meltTouch = nil
			controllers.TorchController:SetHeld("Button", nil)
		end
	end)
	trove:Connect(RunService.RenderStepped, function(dt: number)
		local target = math.max(0, cash - controllers.EffectsController:InFlight())
		displayed += (target - displayed) * math.min(1, dt * 12)
		if math.abs(target - displayed) < 0.6 then
			displayed = target
		end
		amount.Text = format(displayed)
		amountScale.Scale += (1 - amountScale.Scale) * math.min(1, dt * 12)
		local progress = math.min(controllers.AmberController:Progress(), CaveConfig.KeyDepth)
		fill.Size = UDim2.fromScale(math.max(0.02, progress / CaveConfig.KeyDepth), 1)
		distance.Text = `KEY IN {math.ceil(CaveConfig.KeyDepth - progress)} STUDS`
		meltButton.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local nextTool = ToolConfig[tier + 1]
		if not hasMelted then
			hint.Text = meltHint()
			hint.Visible = true
		elseif nextTool and cash >= nextTool.Price then
			hint.Text = `Trade amber at the forge for a {nextTool.Name}`
			hint.Visible = true
		else
			hint.Visible = false
		end
	end)

	return {
		Modal = false,
		StartsOpen = true,
		Open = function(_self: Types.Screen)
			gui.Enabled = true
		end,
		Close = function(_self: Types.Screen)
			gui.Enabled = false
		end,
		Destroy = function(_self: Types.Screen)
			trove:Destroy()
		end,
	}
end

return Hud
