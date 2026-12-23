-- Rebuild one locally-owned display mesh using its original atlas and UVs.
-- The cache owner is the caller. Release the previous model before switching.
local AssetService = game:GetService("AssetService")
local Coat = {}
local C, V = CFrame.new, Vector3.new
local bytes = 8

local function vector(a)
 return V(a[1], a[2], a[3])
end

-- Use AddVertex handles directly. Coincident seams keep their own influences.
local function repaint(k, mesh, raw, order, points)
 assert(buffer.len(raw)==#points*bytes,'Incorrect vertex count for '..k)
 local joints, weights = table.create(4), table.create(4)
 for row,id in points do
  table.clear(joints)
  table.clear(weights)
  local sum = 0
  for offset = (row-1)*bytes, (row-1)*bytes+6, 2 do
   local weight = buffer.readu8(raw,offset+1)
   if weight > 0 then
    local joint = order[buffer.readu8(raw,offset)]
    assert(joint, "Invalid joint in "..k)
    sum += weight
    table.insert(joints,joint)
    table.insert(weights,weight/255)
   end
  end
  assert(sum == 255, "Invalid influence sum in "..k)
  mesh:SetVertexBones(id,joints)
  mesh:SetVertexBoneWeights(id,weights)
 end
 return #points
end

local function bind(config,mesh,center)
 local ids, positions, named = {}, {}, {}
 local scale=100
 for i,n in config.names do
  local p = vector(config.pivots[i])
  positions[n] = p
  local parent = config.parents[n]
  local up = if parent then named[parent] else nil
  assert((i==1 and not parent) or (i>1 and up), "Missing parent of "..n)
  -- EditableMesh stores absolute bind transforms in the unscaled mesh
  -- frame. Bone instances below use the corresponding relative transforms.
  local initial = C((p-center)*scale)
  local id = mesh:AddBone({Name=n,ParentId=up,CFrame=initial,Virtual=false})
  ids[i] = id
  named[n] = id
 end
 return ids,positions
end

-- Rebuild every face, including the supporting hinge rings.
local function restore(mesh,src,rgb)
 local read=buffer.readu32
 local nv,nu,nf=read(src,0),read(src,4),read(src,8)
 assert(nv<60000 and nf<20000 and nu<65536 and buffer.len(src)==12+12*nv+10*nu+6*nf)
 local points,vertex,uv={},{},{}
 local o=12
 local f=buffer.readf32
 local short=buffer.readu16
 for i=1,nv do
  points[i]=mesh:AddVertex(V(f(src,o),f(src,o+4),f(src,o+8)))
  o+=12
 end
 for i=1,nu do
  vertex[i]=points[short(src,o)+1]
  uv[i]=mesh:AddUV(Vector2.new(f(src,o+2),f(src,o+6)))
  o+=10
 end
 local lut={}
 for i=1,nf do
  local a,b,c=short(src,o)+1,short(src,o+2)+1,short(src,o+4)+1
  local fid=mesh:AddTriangle(vertex[a],vertex[b],vertex[c])
  mesh:SetFaceUVs(fid,{uv[a],uv[b],uv[c]})
  if rgb then
   local pos=(i-1)*3
   local r,g,b0=buffer.readu8(rgb,pos),buffer.readu8(rgb,pos+1),buffer.readu8(rgb,pos+2)
   local key=r*65536+g*256+b0
   local id=lut[key]
   if not id then id=mesh:AddColor(Color3.fromRGB(r,g,b0),1) lut[key]=id end
   mesh:SetFaceColors(fid,{id,id,id})
  end
  local n=mesh:AddNormal()
  mesh:SetFaceNormals(fid,{n,n,n})
  o+=6
 end
 assert(#mesh:GetFaces()==nf)
 return points
end

function Coat.create(k,config,raw,surface,reference)
 local texture = config.texture
 local size = vector(config.size)
 local center = vector(config.center)
 local model = Instance.new("Model")
 local bones, mesh, part = {}, nil, nil
 local function cleanup()
  if model then model:Destroy() model = nil end
  if part then part:Destroy() part = nil end
  if mesh then mesh:Destroy() mesh = nil end
 end
 local ok, why = pcall(function()
  mesh = AssetService:CreateEditableMesh()
  assert(mesh,"No editable mesh memory available for "..k)
  local points = restore(mesh,surface,config.rgb)
  local order, positions = bind(config,mesh,center)
  local painted = repaint(k,mesh,raw,order,points)
  part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
  assert(part,"Could not create "..k.." mesh")
  part.Name = "Body"
  part.Anchored = true
  part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
  part.TextureID = texture
  if reference then
   part.Color=reference.Color
   part.Material=reference.Material
   local appearance=reference:FindFirstChildOfClass("SurfaceAppearance")
   if appearance then appearance:Clone().Parent=part end
  end
  part.Size = size
  part.CFrame = C(center)
  part.PivotOffset = C(-center)
  for _,node in part:GetChildren() do
   if node:IsA("Bone") then node:Destroy() end
  end
  part.Parent = model
  model.PrimaryPart = part
  model.Name = if k=="hydra" then "boss_hydra_forge" else "creature_"..k.."_forge"
  model:SetAttribute("Asset",model.Name)
  model:SetAttribute("Species",k:match("^[^_]+"))
  model:SetAttribute("PaintedPoints",painted)
  model:SetAttribute("JointCount",#config.names)
  for _,n in config.names do
   local parent = config.parents[n]
   local localOffset = positions[n] - (if parent then positions[parent] else center)
   local bone = Instance.new("Bone")
   bone.Name = n
   bone.CFrame = C(localOffset)
   bone.Parent = if parent then bones[parent] else part
   bones[n] = bone
  end
  assert(model:GetPivot().Position.Magnitude < .001, "Invalid model origin for "..k)
  for n,bone in bones do
   if (bone.WorldCFrame.Position-positions[n]).Magnitude > .001 then
    error("Unexpected bind location for "..k.."."..n)
   end
  end
 end)
 if not ok then cleanup() error(tostring(why),2) end
 return model,bones,cleanup,mesh
end

return Coat
