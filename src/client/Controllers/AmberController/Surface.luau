--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local Crystal = require(ReplicatedStorage.Cave.Crystal)
local Field = require(ReplicatedStorage.Cave.Field)

local Surface = {}
Surface.__index = Surface

type Face = {
	Corners: { number },
	Vertices: { number },
	Normal: number,
	Color: number,
	Tone: number,
}

export type Surface = typeof(setmetatable(
	{} :: {
		Mesh: EditableMesh,
		Part: MeshPart,
		Positions: { Vector3 },
		_corners: { { number } },
		_faces: { Face },
		_facesOf: { { number } },
	},
	Surface
))

local centre = Vector3.new(0, CaveConfig.Height / 2, -CaveConfig.Depth / 2)
local deep = Color3.fromRGB(176, 70, 8)
local gold = Color3.fromRGB(255, 158, 28)
local pale = Color3.fromRGB(255, 214, 110)
local inward = Vector3.new(0, 0.25, 0.97)
local hot = Color3.fromRGB(255, 246, 190)

local function vertexPosition(index: number, depth: number): Vector3
	local x, y = Crystal.Jitter(index)
	return Vector3.new(x, y, -Crystal.Surface(index, depth)) - centre
end

function Surface.Build(depths: { number }, parent: Instance): Surface
	local mesh = AssetService:CreateEditableMesh()
	local self = setmetatable({
		Mesh = mesh,
		Part = nil :: any,
		Positions = table.create(Field.Count, Vector3.zero),
		_corners = {},
		_faces = {},
		_facesOf = {},
	}, Surface)
	for index = 1, Field.Count do
		self.Positions[index] = vertexPosition(index, depths[index])
		self._corners[index] = {}
		self._facesOf[index] = {}
	end
	for row = 0, Field.Rows - 2 do
		for column = 0, Field.Columns - 2 do
			local a = Field.Index(column, row)
			local b = a + 1
			local c = a + Field.Columns
			local d = c + 1
			local split: { { number } } = if Crystal.Hash(column, row, 5) < 0.5
				then { { a, b, d }, { a, d, c } }
				else { { a, b, c }, { b, d, c } }
			for _, vertices in split do
				local corners = {}
				for _, vertex in vertices do
					local corner = mesh:AddVertex(self.Positions[vertex])
					table.insert(corners, corner)
					table.insert(self._corners[vertex], corner)
				end
				local id = mesh:AddTriangle(corners[1], corners[2], corners[3])
				local normal = mesh:AddNormal(Vector3.zAxis)
				local color = mesh:AddColor(gold, 1)
				mesh:SetFaceNormals(id, { normal, normal, normal })
				mesh:SetFaceColors(id, { color, color, color })
				table.insert(self._faces, {
					Corners = corners,
					Vertices = vertices,
					Normal = normal,
					Color = color,
					Tone = Crystal.Hash(column * 2 + #self._faces, row, 23),
				})
				for _, vertex in vertices do
					table.insert(self._facesOf[vertex], #self._faces)
				end
			end
		end
	end
	local half = Vector3.new(CaveConfig.Width, CaveConfig.Height, CaveConfig.Depth) / 2
	for _, corner in { -half, half } do
		local a = mesh:AddVertex(corner)
		local b = mesh:AddVertex(corner * 0.9999)
		local c = mesh:AddVertex(corner * Vector3.new(0.9999, 1, 1))
		mesh:AddTriangle(a, b, c)
	end
	for index in self._faces do
		self:_shade(index, 0)
	end
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	part.Name = "AmberSurface"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.DoubleSided = true
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0.06
	part.Transparency = 0.4
	part.CFrame = CFrame.new(centre)
	part.Parent = parent
	self.Part = part
	return self
end

function Surface._shade(self: Surface, index: number, heat: number)
	local face = self._faces[index]
	local positions = self.Positions
	local a, b, c = positions[face.Vertices[1]], positions[face.Vertices[2]], positions[face.Vertices[3]]
	local normal = (b - a):Cross(c - a)
	normal = if normal.Magnitude > 1e-5 then normal.Unit else Vector3.zAxis
	self.Mesh:SetNormal(face.Normal, normal:Lerp(inward, 0.3).Unit)
	local slope = 1 - math.abs(normal.Z)
	local glint = math.clamp((normal.X * 0.5 + normal.Y * 0.8 + 0.1) * 0.9, 0, 1)
	local color = deep:Lerp(gold, math.clamp(0.25 + face.Tone * 0.5 + glint * 0.45, 0, 1))
	color = color:Lerp(pale, math.clamp(slope * 0.55 + (face.Tone - 0.82) * 2, 0, 0.75))
	self.Mesh:SetColor(face.Color, color:Lerp(hot, math.clamp(heat, 0, 1)))
end

function Surface.Update(self: Surface, moved: { [number]: number }, heated: { [number]: number })
	local touched: { [number]: number } = {}
	for vertex, depth in moved do
		local position = vertexPosition(vertex, depth)
		self.Positions[vertex] = position
		for _, corner in self._corners[vertex] do
			self.Mesh:SetPosition(corner, position)
		end
		for _, face in self._facesOf[vertex] do
			touched[face] = math.max(touched[face] or 0, heated[vertex] or 0)
		end
	end
	for vertex, heat in heated do
		for _, face in self._facesOf[vertex] do
			touched[face] = math.max(touched[face] or 0, heat)
		end
	end
	for face, heat in touched do
		self:_shade(face, heat)
	end
end

function Surface.Destroy(self: Surface)
	self.Part:Destroy()
	self.Mesh:Destroy()
end

return Surface
