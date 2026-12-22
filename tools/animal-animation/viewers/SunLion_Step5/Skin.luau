-- Private preview cache, confined to the admin viewer's client.
local api=game:GetService("AssetService")
local cache
local V,C=Vector3.new,CFrame.new
local spec={
 Lumbar={"body",0,-19,-8},
 Thorax={"spine",0,9,-240},
 Atlas={"neck1",0,61,-621},
 ScapulaL={"chest",-94,74,-461},
 Wrist_fl={"lower_fl",-123,-369,-541},
 Hock_bl={"lower_bl",-159,-327,118},
 Toe_fl={"foot_fl",-126,-455,-595},
 Toe_bl={"foot_bl",-167,-455,31},
 ScapulaR={"chest",94,74,-461},
 Wrist_fr={"lower_fr",123,-369,-541},
 Hock_br={"lower_br",159,-327,118},
 Toe_fr={"foot_fr",126,-455,-595},
 Toe_br={"foot_br",167,-455,31},
 Jaw={"head",0,112,-688}, Muzzle={"head",0,147,-729},
 EarL={"head",-70,216,-607},EarR={"head",70,216,-607},
 BrowL={"head",-46,201,-671},BrowR={"head",46,201,-671},
 RuffL={"neck1",-96,125,-534},RuffR={"neck1",96,125,-534},
 Crest={"neck1",0,235,-538},Bib={"neck1",0,54,-566},
 BladeL={"chest",-85,12,-434},BladeR={"chest",85,12,-434},
 RibL={"spine",-66,6,-116},RibR={"spine",66,6,-116}
}
local function bake()
 local e=api:CreateEditableMeshAsync(Content.fromUri("rbxassetid://85615418058935"),{FixedSize=false})
 assert(e,"Mesh budget exhausted")
 local ids={}
 for _,b in e:GetBones() do ids[e:GetBoneName(b)]=b end
 for n,d in spec do
  ids[n]=e:AddBone({Name=n,ParentId=ids[d[1]],Virtual=false,CFrame=C(d[2],d[3],d[4])})
 end
 for _,d in {"fl","fr","bl","br"} do
  local id=ids["foot_"..d]
  ids["Cuff_"..d]=e:AddBone({Name="Cuff_"..d,ParentId=id,Virtual=false,CFrame=C(e:GetBoneCFrame(id).Position)})
 end
 local order={"root","body","spine","chest","neck1","head","leg_fl","lower_fl","foot_fl","leg_fr","lower_fr","foot_fr","tail","tail2","tail3","tail4","leg_bl","lower_bl","foot_bl","leg_br","lower_br","foot_br","BrowR","RibL","RuffL","BrowL","RuffR","BladeR","Jaw","BladeL","RibR","EarR","Bib","Muzzle","EarL","Crest","Cuff_fl","Cuff_fr","Cuff_bl","Cuff_br","Lumbar","Thorax","Atlas","ScapulaL","Wrist_fl","Hock_bl","Toe_fl","Toe_bl","ScapulaR","Wrist_fr","Hock_br","Toe_fr","Toe_br"}
 local keys={}
 for i,n in order do keys[i]=assert(ids[n],n) end
 local codec=game:GetService("EncodingService")
 local source=script.Parent:WaitForChild("Coat")
 local data=codec:DecompressBuffer(codec:Base64Decode(buffer.fromstring(source.Value)),Enum.CompressionAlgorithm.Zstd)
 local function hash(a,b,c) return (a*65536+b)*65536+c end
 local index,counts={},{}
 for i=0,buffer.len(data)-1,14 do
  index[hash(buffer.readi16(data,i),buffer.readi16(data,i+2),buffer.readi16(data,i+4))]=i+6
 end
 for _,id in e:GetVertices() do
  local p=e:GetPosition(id)
  local i=index[hash(math.floor(p.X*20+.5),math.floor(p.Y*20+.5),math.floor(p.Z*20+.5))]
  if not i then
   -- Accommodate single-precision ties during quantization.
   local q=p*20
   for dx=-1,1 do for dy=-1,1 do for dz=-1,1 do
    i=i or index[hash(math.round(q.X)+dx,math.round(q.Y)+dy,math.round(q.Z)+dz)]
   end end end
  end
  assert(i,"Coat vertex outside the original mesh")
  local joints,w={},{}
  for j=0,3 do
   local k=buffer.readu8(data,i+j*2) local v=buffer.readu8(data,i+j*2+1)
   if v>0 then
    table.insert(joints,keys[k]) table.insert(w,v/255)
    counts[order[k]]=(counts[order[k]] or 0)+1
   end
  end
  e:SetVertexBones(id,joints) e:SetVertexBoneWeights(id,w)
 end
 local part=api:CreateMeshPartAsync(Content.fromObject(e))
 return {part=part,mesh=e,counts=counts}
end
local B={}
function B.prepare(m)
 if not cache then cache=bake() end
 local mesh=m:FindFirstChildWhichIsA("MeshPart",true)
 local size,cf,tex=mesh.Size,mesh.CFrame,mesh.TextureID
 mesh:ApplyMesh(cache.part)
 mesh.TextureID=tex mesh.Size=size mesh.CFrame=cf
 m:SetAttribute("Benchmark",true)
 return cache.counts
end
function B.bind(m)
 local mesh=m:FindFirstChildWhichIsA("MeshPart",true)
 local scale=mesh.Size/mesh.MeshSize
 local bones={}
 for n,d in spec do
  local parent=mesh:FindFirstChild(d[1],true)
  local bone=Instance.new("Bone") bone.Name=n
  bone.CFrame=parent.WorldCFrame:ToObjectSpace(mesh.CFrame*C(V(d[2],d[3],d[4])*scale))
  bone.Parent=parent
  bones[n]={bone=bone,axis=mesh.CFrame:ToObjectSpace(bone.WorldCFrame).Rotation}
 end
 return bones
end

return B
