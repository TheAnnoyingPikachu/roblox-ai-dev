-- Unfinished work (decision 0203): true in Studio files and test games, false in the public game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationConfig"))
return game.GameId ~= StationConfig.PRODUCTION_UNIVERSE
