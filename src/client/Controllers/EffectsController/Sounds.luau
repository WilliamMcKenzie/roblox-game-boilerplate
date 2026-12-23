--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local SoundConfig = require(ReplicatedStorage.Config.SoundConfig)

local Sounds = {}

local pool: { [string]: { Sound } } = {}
local cursor: { [string]: number } = {}
local lastPlayed: { [string]: number } = {}

function Sounds.Create(name: string): Sound
	local config = (SoundConfig :: any)[name]
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = config.Id
	sound.Volume = config.Volume
	sound.PlaybackSpeed = config.Speed
	sound.Parent = SoundService
	return sound
end

function Sounds.Play(name: string, pitch: number?)
	local now = os.clock()
	if now - (lastPlayed[name] or 0) < 0.04 then
		return
	end
	lastPlayed[name] = now
	local voices = pool[name] or {}
	if #voices == 0 then
		for _ = 1, 4 do
			table.insert(voices, Sounds.Create(name))
		end
		pool[name] = voices
	end
	cursor[name] = (cursor[name] or 0) % #voices + 1
	local sound = voices[cursor[name]]
	local config = (SoundConfig :: any)[name]
	sound.PlaybackSpeed = config.Speed * (pitch or 1) * (0.94 + math.random() * 0.12)
	sound:Play()
end

function Sounds.Destroy()
	for _, voices in pool do
		for _, sound in voices do
			sound:Destroy()
		end
	end
	table.clear(pool)
end

return Sounds
