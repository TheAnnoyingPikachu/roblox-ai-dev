local Barn={}
local Tween=game:GetService("TweenService")
local V=Vector3.new
local pond,tree=V(-10,0,6),V(12,0,-7)
local claims=setmetatable({},{__mode="k"})
local cursor={}
function Barn.rotate(i)
 cursor[i]=(cursor[i] or 0)+1
end
function Barn.select(i,animals,team,titan,hidden)
 local pool={}
 for _,a in animals do
  if not a.at and a.id~=titan and not table.find(team,a.id) and not (hidden and hidden[a.id]) then table.insert(pool,a) end
 end
 local out={}
 for k=1,math.min(5,#pool) do
  local a=pool[(k-1+(cursor[i] or 0))%#pool+1]
  out[a.id]=a
 end
 return out
end
local function clear(a,b)
 local d=b-a
 for _,o in {pond,tree} do
  local q=math.clamp((o-a):Dot(d)/math.max(.001,d:Dot(d)),0,1)
  if (a+d*q-o).Magnitude<(if o==pond then 10.7 else 4.6) then return false end
 end
 return true
end
local nodes={}
for k=1,16 do
 local angle=k*math.pi/8
 table.insert(nodes,V(math.cos(angle)*25,0,math.sin(angle)*25))
end
table.insert(nodes,V(2,0,0))
local function route(a,b)
 if clear(a,b) then return {b} end
 local best,cost=nil,math.huge
 for _,q in nodes do
  local len=(q-a).Magnitude+(b-q).Magnitude
  if len<cost and clear(a,q) and clear(q,b) then best={q,b} cost=len end
 end
 return best
end
local function free(p,m)
 for other,q in claims do
  if other~=m and other.Parent and (q-p).Magnitude<10 then return false end
 end
 return true
end
function Barn.spawn(frame,ranch,i,rng)
 local p
 for _=1,20 do
  p=ranch.somewhere(i,rng)
  if free(p,nil) then break end
 end
 return p
end
function Barn.live(m,i,frame,creatures,ranch)
 local root=m.PrimaryPart
 if not root then return end
 local rng=Random.new(m:GetAttribute("AnimalId")*137+i)
 -- Pond chance, shade chance, favourite action, pace, preferred travel distance.
 local habits={
  lion={.19,.39,"Stretch",.89,17}, cheetah={.14,.18,"Stalk",1.35,29},
  jackal={.17,.18,"Sniff",1.08,13}, tortoise={.16,.45,"Tuck",.67,9},
  elephant={.4,.23,"Dust",.84,21}, giraffe={.15,.29,"Browse",.91,18},
  flamingo={.46,.11,"Preen",.98,12}, meerkat={.12,.14,"Scout",1.16,10},
  rhino={.28,.25,"Paw",.86,19},
 }
 local habit=habits[m:GetAttribute("Species")] or {.25,.25,"Watch",1,17}
 local pace=habit[4]*rng:NextNumber(.94,1.06)
 m:SetAttribute("Stride",(m:GetAttribute("Stride") or 1)*pace)
 local y=root.Position.Y
 local origin=V(frame.X,y,frame.Z)
 local function localPos(v) return V(v.X,0,v.Z)-V(origin.X,0,origin.Z) end
 local function face(p)
  local a=root.Position
  if (p-a).Magnitude<.1 then return end
  local turn=Tween:Create(root,TweenInfo.new(.44,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{CFrame=CFrame.lookAt(a,p)})
  turn:Play() turn.Completed:Wait()
 end
 local function act(action)
  m:SetAttribute("BarnActivity",action)
  creatures.play(m,if action=="Roam" then "walk" else "idle")
 end
 m:SetAttribute("BarnRoamer",true)
 claims[m]=root.Position
 act("Watch")
 task.wait(rng:NextNumber(.25,2))
 local last=""
 while m.Parent and root.Parent do
  local from=localPos(root.Position)
  local target,look,path,action
  for k=1,18 do
   local roll=rng:NextNumber()
   local a=rng:NextNumber(0,math.pi*2)
   local dir=V(math.cos(a),0,math.sin(a))
   if k<10 and roll<habit[1] and last~="Drink" then
    target=pond+dir*math.clamp(8+.43*m:GetExtentsSize().Z,11.7,18)
    look=pond action="Drink"
   elseif k<10 and roll<habit[1]+habit[2] and last~="Rest" then
    target=tree+dir*9 look=target+dir action="Rest"
   else
    target=localPos(ranch.somewhere(i,rng)) look=target+dir
    action=if last~=habit[3] and rng:NextNumber()<.84 then habit[3] else "Watch"
    if action=="Browse" then target=tree+dir*11 look=tree end
    if action=="Preen" then target=pond+dir*14 look=pond end
    if k<8 and math.abs((target-from).Magnitude-habit[5])>8 then continue end
   end
   if target.Magnitude<30 and (target-from).Magnitude>3 and free(origin+target,m) then
    path=route(from,target)
    if path then break end
   end
  end
  if not path then task.wait(1) continue end
  claims[m]=origin+target
  for _,q in path do
   local to=origin+q
   face(to)
   if not m.Parent then return end
   act("Roam")
   local move=Tween:Create(root,TweenInfo.new((to-root.Position).Magnitude/math.max(.5,creatures.speed(m)),Enum.EasingStyle.Linear),{CFrame=root.CFrame.Rotation+to})
   move:Play() move.Completed:Wait()
   if not m.Parent then return end
  end
  act("Watch") face(origin+look)
  if not m.Parent then return end
  last=action act(action)
  task.wait(if action=="Rest" then 9 elseif action=="Drink" then 5 elseif action=="Watch" then rng:NextNumber(3,6) else 4.5)
 end
end
return Barn