-- Rebuild one locally-owned display mesh using its original atlas and UVs.
-- The cache owner is the caller. Release the previous model before switching.
local AssetService = game:GetService("AssetService")
local Coat = {}
local C, V = CFrame.new, Vector3.new
local bytes, precision = 14, 24

local function vector(a)
 return V(a[1], a[2], a[3])
end

-- A signed three-axis cell key is exact in a Luau number (48 bits).
local function key(x, y, z)
 return (x * 65536 + y) * 65536 + z
end

local function repaint(k, mesh, raw, order)
 local count = buffer.len(raw)/bytes
 assert(count > 0 and count % 1 == 0, "Invalid skin data for "..k)
 local index, used = {}, {}
 for row = 1, count do
  local o = (row - 1)*bytes
  local address = key(buffer.readi16(raw,o), buffer.readi16(raw,o+2), buffer.readi16(raw,o+4))
  assert(not index[address], "Duplicate record in "..k)
  index[address] = row
 end
 local function find(p)
  local x,y,z = p.X*precision, p.Y*precision, p.Z*precision
  local a,b,c = math.floor(x+.5), math.floor(y+.5), math.floor(z+.5)
  local row = index[key(a,b,c)]
  if row then return row end
  -- Imported float32 positions may lie across a rounding boundary.
  local closest = math.huge
  for i = a-1,a+1 do
   for j = b-1,b+1 do
    for h = c-1,c+1 do
     local match = index[key(i,j,h)]
     if match then
      local distance = (i-x)^2 + (j-y)^2 + (h-z)^2
      if distance < closest then closest = distance row = match end
     end
    end
   end
  end
  return row
 end
 local found = 0
 local joints, weights = table.create(4), table.create(4)
 for _,id in mesh:GetVertices() do
  local p = mesh:GetPosition(id)
  local row = find(p)
  if not row then error(k.." has an unknown vertex at "..tostring(p)) end
  if not used[row] then found += 1 used[row] = true end
  table.clear(joints)
  table.clear(weights)
  local sum = 0
  for offset = (row-1)*bytes+6, (row-1)*bytes+12, 2 do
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
 -- A pair of coincident source vertices is welded to a single displayed
 -- point on these two imports. Each displayed vertex still requires a match.
 local weld=if k=="lion_shadow" or k=="cheetah" then 1 else 0
 if found < count-weld then
  error(string.format("%s mesh differs from original (%d of %d points)",k,found,count))
 end
 return found
end

local function bind(config, mesh, scale, center)
 local original, ids, positions, named = {}, {}, {}, {}
 for _,id in mesh:GetBones() do original[mesh:GetBoneName(id)] = id end
 for i,n in config.names do
  local p = vector(config.pivots[i])
  positions[n] = p
  local parent = config.parents[n]
  local up = if parent then named[parent] else nil
  assert((i==1 and not parent) or (i>1 and up), "Missing parent of "..n)
  -- EditableMesh stores absolute bind transforms in the unscaled mesh
  -- frame. Bone instances below use the corresponding relative transforms.
  local initial = C((p-center)*scale)
  local id = original[n]
  if id then
   mesh:SetBoneParent(id,up or 0)
   mesh:SetBoneCFrame(id,initial)
   original[n] = nil
  else
   id = mesh:AddBone({Name=n,ParentId=up,CFrame=initial,Virtual=false})
  end
  ids[i] = id
  named[n] = id
 end
 -- Any importer-only nodes are no longer in the rebuilt parent chain.
 for _,id in original do mesh:SetBoneParent(id,0) end
 for _,id in original do mesh:RemoveBone(id) end
 return ids,positions
end

-- Some portrait uploads dropped triangles. Recreate these studies directly
-- from each source FBX, preserving per-corner UV seams and flat shading.
local function restore(mesh,src)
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
 for i=1,nf do
  local a,b,c=short(src,o)+1,short(src,o+2)+1,short(src,o+4)+1
  local fid=mesh:AddTriangle(vertex[a],vertex[b],vertex[c])
  mesh:SetFaceUVs(fid,{uv[a],uv[b],uv[c]})
  local n=mesh:AddNormal()
  mesh:SetFaceNormals(fid,{n,n,n})
  o+=6
 end
 assert(#mesh:GetFaces()==nf)
end

function Coat.create(k,config,raw,surface)
 local asset = config.asset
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
  mesh = if surface then AssetService:CreateEditableMesh() else AssetService:CreateEditableMeshAsync(Content.fromUri(asset[1]),{FixedSize=false})
  assert(mesh,"No editable mesh memory available for "..k)
  if surface then restore(mesh,surface) end
  local scale = V(asset[5],asset[6],asset[7])/size
  local order, positions = bind(config,mesh,scale,center)
  local painted = repaint(k,mesh,raw,order)
  part = AssetService:CreateMeshPartAsync(Content.fromObject(mesh))
  assert(part,"Could not create "..k.." mesh")
  part.Name = "Body"
  part.Anchored = true
  part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
  part.TextureID = asset[11]
  part.Size = size
  part.CFrame = C(center)
  part.PivotOffset = C(-center)
  for _,node in part:GetChildren() do
   if node:IsA("Bone") then node:Destroy() end
  end
  part.Parent = model
  model.PrimaryPart = part
  model.Name = "creature_"..k.."_forge"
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
 return model,bones,cleanup
end

return Coat
