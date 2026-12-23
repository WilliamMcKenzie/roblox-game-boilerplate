--!strict

local StudStyle = {}

export type Surface = "studs" | "weld"
export type Options = {
	Surface: Surface?,
	Checker: boolean?,
	StudTile: number?,
	Faces: { Enum.NormalId }?,
	Shape: Enum.PartType?,
	Name: string?,
}

local studs = "rbxassetid://100359261064701"
local weld = "rbxassetid://94674059514917"
local checker = "rbxassetid://84747779882944"

local function shade(color: Color3, amount: number): Color3
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(hue, saturation, math.clamp(value * amount, 0, 1))
end

local function overlay(
	part: BasePart,
	face: Enum.NormalId,
	name: string,
	image: string,
	tile: number,
	layer: number,
	color: Color3?
)
	local texture = Instance.new("Texture")
	texture.Name = name
	texture.Face = face
	texture.Texture = image
	texture.ZIndex = layer
	texture.StudsPerTileU = tile
	texture.StudsPerTileV = tile
	local corner = part.Position - part.Size / 2
	if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then
		texture.OffsetStudsU, texture.OffsetStudsV = corner.X % tile, corner.Z % tile
	elseif face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		texture.OffsetStudsU, texture.OffsetStudsV = corner.X % tile, corner.Y % tile
	else
		texture.OffsetStudsU, texture.OffsetStudsV = corner.Z % tile, corner.Y % tile
	end
	if color then
		texture.Color3 = color
	end
	texture.Parent = part
end

function StudStyle.Block(
	parent: Instance,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	options: Options?
): Part
	local settings: Options = options or {}
	local part = Instance.new("Part")
	part.Anchored = true
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.MaterialVariant = "Matte"
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if settings.Shape then
		part.Shape = settings.Shape
	end
	if settings.Name then
		part.Name = settings.Name
	end
	local faces: { Enum.NormalId } = settings.Faces or (Enum.NormalId:GetEnumItems() :: any)
	for _, face in faces do
		if settings.Checker then
			overlay(part, face, "Checker", checker, 8, 1, shade(color, 1.07))
		end
		if settings.Surface == "weld" then
			overlay(part, face, "Weld", weld, settings.StudTile or 4, 2)
		else
			overlay(part, face, "Studs", studs, settings.StudTile or 4, 2)
		end
	end
	part.Parent = parent
	return part
end

return StudStyle
