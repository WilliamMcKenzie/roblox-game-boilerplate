--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaveConfig = require(ReplicatedStorage.Config.CaveConfig)
local Field = require(ReplicatedStorage.Cave.Field)

local Colliders = {}
Colliders.__index = Colliders

type Block = { Part: Part, X: number, Y: number, Depth: number }

export type Colliders = typeof(setmetatable(
	{} :: {
		_folder: Folder,
		_blocks: { Block },
	},
	Colliders
))

local size = 2
local across = CaveConfig.Width / size
local up = CaveConfig.Height / size

local function place(block: Block, depth: number)
	block.Depth = depth
	local length = CaveConfig.Depth - depth
	block.Part.CanCollide = length > 0.5
	if length > 0.5 then
		block.Part.Size = Vector3.new(size, size, length)
		block.Part.CFrame = CFrame.new(block.X, block.Y, -(depth + length / 2))
	end
end

function Colliders.Build(depths: { number }, parent: Instance): Colliders
	local folder = Instance.new("Folder")
	folder.Name = "AmberColliders"
	local self = setmetatable({ _folder = folder, _blocks = {} :: { Block } }, Colliders)
	for row = 0, up - 1 do
		for column = 0, across - 1 do
			local part = Instance.new("Part")
			part.Anchored = true
			part.Transparency = 1
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Parent = folder
			table.insert(self._blocks, {
				Part = part,
				X = (column + 0.5) * size - CaveConfig.Width / 2,
				Y = (row + 0.5) * size,
				Depth = -1,
			})
		end
	end
	self:Refresh(depths)
	folder.Parent = parent
	return self
end

function Colliders.Refresh(self: Colliders, depths: { number })
	for _, block in self._blocks do
		local depth = Field.Sample(depths, block.X, block.Y) / 256 + 0.2
		if math.abs(depth - block.Depth) > 0.15 then
			place(block, depth)
		end
	end
end

function Colliders.Destroy(self: Colliders)
	self._folder:Destroy()
end

return Colliders
