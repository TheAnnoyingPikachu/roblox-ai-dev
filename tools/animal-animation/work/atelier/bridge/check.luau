-- Run from the bridge directory with Lune. No script is executed in a game.
local fs=require("@lune/fs")
local luau=require("@lune/luau")
for _,name in {"Host","Study","Panel","Viewer","Coat"} do
 local code=fs.readFile(name..".luau")
 assert(luau.compile(code))
 print("Luau OK",name)
end

