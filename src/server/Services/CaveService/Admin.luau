--!strict

local RunService = game:GetService("RunService")

local Admin = {}

export type Actions = {
	Amber: (player: Player, amount: number) -> (),
	Tool: (player: Player, tier: number) -> (),
	Dig: (player: Player, depth: number) -> (),
	Free: (player: Player, index: number) -> (),
	Level: (player: Player, level: number) -> (),
}

local function isAllowed(player: Player): boolean
	return RunService:IsStudio()
		or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

function Admin.Run(actions: Actions, player: Player, message: string)
	if string.sub(message, 1, 1) ~= "!" or not isAllowed(player) then
		return
	end
	local parts = string.split(string.sub(message, 2), " ")
	local value = tonumber(parts[2])
	if not value or value ~= value or math.abs(value) > 1e9 then
		return
	end
	value = math.floor(value)
	local handlers: { [string]: (Player, number) -> () } = {
		amber = actions.Amber,
		tool = actions.Tool,
		dig = actions.Dig,
		free = actions.Free,
		level = actions.Level,
	}
	local handler = handlers[string.lower(parts[1])]
	if handler then
		handler(player, value)
	end
end

return Admin
