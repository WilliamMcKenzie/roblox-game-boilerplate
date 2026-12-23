--!strict

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DinoConfig = require(ReplicatedStorage.Config.DinoConfig)

local MeshLibrary = {}

type Source = {
	Vertices: number,
	Triangles: number,
	Min: Vector3,
	Max: Vector3,
	Pivot: Vector3,
	Data: string,
}

local decoded: { [string]: buffer } = {}
local library: { [string]: MeshPart } = {}

MeshLibrary.Sources = {
	Body = require(ReplicatedStorage.DinoMeshes.Body),
	Head = require(ReplicatedStorage.DinoMeshes.Head),
	Jaw = require(ReplicatedStorage.DinoMeshes.Jaw),
	TailBase = require(ReplicatedStorage.DinoMeshes.TailBase),
	TailTip = require(ReplicatedStorage.DinoMeshes.TailTip),
	Thigh = require(ReplicatedStorage.DinoMeshes.Thigh),
	Shin = require(ReplicatedStorage.DinoMeshes.Shin),
	Foot = require(ReplicatedStorage.DinoMeshes.Foot),
	Arm = require(ReplicatedStorage.DinoMeshes.Arm),
} :: { [string]: Source }

local tooth = Color3.fromRGB(248, 240, 214)
local claw = Color3.fromRGB(42, 36, 40)
local mouth = Color3.fromRGB(160, 48, 66)

local function colorOf(species: DinoConfig.Species, kind: number, shade: number): Color3
	local base: Color3
	if kind == 201 then
		base = tooth
	elseif kind == 202 then
		base = claw
	elseif kind == 203 then
		base = mouth
	elseif kind == 204 then
		base = species.Quill
	else
		local position = math.min(kind, 200) / 200 * 3
		local index = math.min(math.floor(position), 2)
		base = species.Palette[index + 1]:Lerp(species.Palette[index + 2], position - index)
	end
	local strength = shade / 160
	return Color3.new(
		math.min(1, base.R * strength),
		math.min(1, base.G * strength),
		math.min(1, base.B * strength)
	)
end

local function build(species: DinoConfig.Species, partName: string, mirrored: boolean): MeshPart
	local source = MeshLibrary.Sources[partName]
	local data = decoded[partName]
	if not data then
		data = EncodingService:Base64Decode(buffer.fromstring(source.Data))
		decoded[partName] = data
	end
	local mesh = AssetService:CreateEditableMesh()
	local size = source.Max - source.Min
	local flip = if mirrored then -1 else 1
	local vertices = table.create(source.Vertices, 0)
	local colors = table.create(source.Vertices, 0)
	local shared: { [number]: number } = {}
	local colorOffset = source.Vertices * 6
	for index = 0, source.Vertices - 1 do
		local offset = index * 6
		local x = (buffer.readu16(data, offset) / 65535 - 0.5) * size.X * flip
		local y = (buffer.readu16(data, offset + 2) / 65535 - 0.5) * size.Y
		local z = (buffer.readu16(data, offset + 4) / 65535 - 0.5) * size.Z
		vertices[index + 1] = mesh:AddVertex(Vector3.new(x, y, z))
		local kind = buffer.readu8(data, colorOffset + index * 2)
		local shade = buffer.readu8(data, colorOffset + index * 2 + 1)
		local key = kind * 256 + shade
		local color = shared[key]
		if not color then
			color = mesh:AddColor(colorOf(species, kind, shade), 1)
			shared[key] = color
		end
		colors[index + 1] = color
	end
	local faceOffset = colorOffset + source.Vertices * 2
	for index = 0, source.Triangles - 1 do
		local offset = faceOffset + index * 6
		local a = buffer.readu16(data, offset) + 1
		local b = buffer.readu16(data, offset + 2) + 1
		local c = buffer.readu16(data, offset + 4) + 1
		if mirrored then
			b, c = c, b
		end
		local face = mesh:AddTriangle(vertices[a], vertices[b], vertices[c])
		mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
	end
	local content = Content.fromObject(mesh)
	local ok, result, baked = pcall(function()
		return AssetService:CreateDataModelContentAsync(content)
	end)
	local isBaked = ok and result == Enum.CreateContentResult.Success and baked ~= nil
	local part = AssetService:CreateMeshPartAsync(
		if isBaked then baked else content,
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	if isBaked then
		mesh:Destroy()
	end
	part.Name = partName
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	return part
end

function MeshLibrary.Get(speciesId: string, partName: string, mirrored: boolean): MeshPart
	local key = `{speciesId}/{partName}/{if mirrored then "L" else "R"}`
	local part = library[key]
	if not part then
		part = build(DinoConfig[speciesId], partName, mirrored)
		library[key] = part
		task.wait()
	end
	return part:Clone()
end

return MeshLibrary
