-- Keep the original terrain generator available outside Studio.
local map = script.Parent
if game and game:GetService("RunService"):IsStudio() and map:GetAttribute("BasinPreview") == true then
	return require(map:WaitForChild("WindyBasin"))
end
return require(map)
