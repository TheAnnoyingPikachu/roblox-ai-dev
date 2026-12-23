-- The public game keeps the original map; Studio and every other universe get the preview (decision 0203).
local map = script.Parent
if game and map:GetAttribute("BasinPreview") == true then
	local config = (require :: any)(map.Parent:WaitForChild("StationConfig"))
	if game.GameId ~= config.PRODUCTION_UNIVERSE then
		return (require :: any)(map:WaitForChild("WindyBasin"))
	end
end
return require(map)
