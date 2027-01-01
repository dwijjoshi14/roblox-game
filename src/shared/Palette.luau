--!strict
--[[
	Palette.luau
	The locked Signal palette. Exactly five colours, nothing else:
	  Gold   #FFC857  player, warmth, next action
	  Cold   #7FB8FF  threat, cold, secondary information
	  Night  #05080F  ground of every panel
	  Enamel #0F384C  panels, records, boards
	  Danger #FF3B4E  danger and damage to the player
	Every UI piece reads these names. No screen adds its own colour.
--]]

local Palette = {
	Gold = Color3.fromHex("FFC857"),
	Cold = Color3.fromHex("7FB8FF"),
	Night = Color3.fromHex("05080F"),
	Enamel = Color3.fromHex("0F384C"),
	Danger = Color3.fromHex("FF3B4E"),
} :: { [string]: Color3 }

return Palette
