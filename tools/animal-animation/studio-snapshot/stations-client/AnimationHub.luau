local shared=game.ReplicatedStorage.Shared
local cfg=require(shared.StationConfig)
local rules=require(shared.StationRules)
local active={} local forms={}
for _,list in {cfg.EGGS,cfg.SECRET_EGGS,{cfg.STARTER_EGG}} do
 for _,egg in list do
  for _,v in egg.odds do if v.bp>0 then forms[rules.assetOf(v.id,nil)]={v.id} active[rules.assetOf(v.id,nil)]=v.id end end
  for _,v in egg.rare do if v.ppm>0 then forms[rules.assetOf(v.s,v.v)]={v.s,v.v} active[rules.assetOf(v.s,v.v)]=v.s end end
 end
end
local P=require(shared.PowerFlipbooks) local f=script.Parent local spells=require(f.Spells)
local clips=require(f.Clips)
local wild=require(f.WildMotion)
local barn=require(f.BarnPose)
local player=game.Players.LocalPlayer
local run=game:GetService("RunService")
local actions={lion="Stretch",cheetah="Stalk",elephant="Dust",meerkat="Scout",jackal="Sniff",giraffe="Browse",flamingo="Preen",tortoise="Tuck",rhino="Paw"}
local hub={}
local close
function hub.close() if close then close() end end
function hub.open(onExit)
 if player:GetAttribute("Admin")~=true or close then return end
 local portraits=game.ReplicatedStorage:WaitForChild("Portraits",12)
 if not portraits or not portraits:WaitForChild("creature_lion_sun_forge",12) or close then return end
 if player.PlayerGui:FindFirstChild("AnimationHub") or workspace:FindFirstChild("LocalAnimationStage") then return end
 local cam=workspace.CurrentCamera
 local old={cam.CameraType,cam.CFrame,cam.Focus,cam.FieldOfView}
 local gui=Instance.new("ScreenGui")
 gui.Name="AnimationHub" gui.DisplayOrder=5000 gui.IgnoreGuiInset=true gui.ResetOnSpawn=false gui.Parent=player.PlayerGui
 local hidden={}
 for _,g in player.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g.Enabled and (g.Name:match("^Stations") or g.Name=="BuildStamp" or g.Name=="IntroRing" or g.Name=="IntroSpot") then hidden[g]=true g.Enabled=false end end
 local root=Instance.new("Frame") root.BackgroundTransparency=1 root.Parent=gui
 local scale=Instance.new("UIScale",root)
 local rgb=Color3.fromRGB
 local ink,panel,tile,white,mint,muted=rgb(14,25,35),rgb(21,37,49),rgb(36,57,71),rgb(248,249,237),rgb(122,234,187),rgb(170,199,206)
 local function box(parent,x,y,w,h,colour,label,cb)
  local b=Instance.new(if cb then "TextButton" elseif label then "TextLabel" else "Frame")
  b.Position=UDim2.fromOffset(x,y) b.Size=UDim2.fromOffset(w,h) b.BorderSizePixel=0 b.BackgroundColor3=colour or panel
  if not colour then b.BackgroundTransparency=1 end
  if label then b.Text=label b.TextSize=16 b.TextColor3=white b.Font=Enum.Font.GothamBold end
  if cb then b.Activated:Connect(cb) end
  Instance.new("UICorner",b).CornerRadius=UDim.new(0,9) b.Parent=parent return b
 end
 local left=box(root,0,0,222,720,ink)
 local right=box(root,0,0,222,720,ink)
 local title=box(root,0,14,400,44,panel,"") title.TextSize=18
 local bar=box(root,0,0,528,90,ink)
 local function layout()
  local v=cam.ViewportSize local k=math.min(v.X/1040,v.Y/674,1.35)
  scale.Scale=k local w,h=v.X/k,v.Y/k root.Size=UDim2.fromOffset(w,h)
  right.Position=UDim2.fromOffset(w-222,0) left.Size=UDim2.fromOffset(222,h) right.Size=left.Size
  title.Position=UDim2.fromOffset(w/2-200,16) bar.Position=UDim2.fromOffset(w/2-264,h-104)
 end
 layout()
 local stage=Instance.new("Folder") stage.Name="LocalAnimationStage" stage.Parent=workspace
 local origin=Vector3.new(0,2500,0)
 local function disc(d,y,c)
  local p=Instance.new("Part") p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Shape=Enum.PartType.Cylinder
  p.Size=Vector3.new(.18,d,d) p.CFrame=CFrame.new(origin+Vector3.yAxis*y)*CFrame.Angles(0,0,math.pi/2) p.Material=Enum.Material.SmoothPlastic p.Color=c p.Parent=stage return p
 end
 disc(2000,-.47,rgb(37,61,70)) disc(64,-.29,rgb(102,174,156)) local floorDisc=disc(63.5,-.1,rgb(64,94,95))
 local water=disc(5.2,.12,rgb(66,169,193))
 water.Position=origin+Vector3.new(0,.36,-9.75)
 water.Transparency=1
 local ripple=disc(.4,.49,rgb(159,230,239)) ripple.Transparency=1
 local marker=disc(5,0,rgb(248,167,91))
 local bespoke=true
 local model
 local pose,switch,primed
 local studio=require(f.CreatureStudio)
 local monitor,checking,readout,checkButton
 local lastIssue,holdUntil,lastRead="",0,0
 local applying=false
 local function refreshSkin(clone)
  if clone:GetAttribute("Benchmark") then return end
  local function valid() return clone==model and clone.Parent==stage and stage.Parent~=nil end
  task.delay(.28,function()
   while applying and valid() do task.wait(.08) end
   if not valid() then return end
   applying=true
   local ok,err=pcall(studio.refine,clone,valid)
   applying=false
   if not ok and valid() then clone:SetAttribute("SkinFallback",true) warn(err) end
  end)
 end
 local presence=require(f:WaitForChild("AnimalPresence"))
 local surfaces={"Dust","Grass","Water","Snow"}
 local terrain=1
 local ocean=false
 local oceanButton
 local blendFrom,blendTime,blendLength,viewFrom,focusFrom,poseFrom
 local function transition(key)
  if not model or not pose then return end
  blendFrom={} blendTime=0
  viewFrom=cam.CFrame focusFrom=cam.Focus poseFrom=model:GetPivot()
  blendLength=if key=="hit" then .055 elseif key=="attack" or type(key)=="number" then .115 elseif key=="Wake" or key=="Sleep" or key=="die" or key=="Lie" or key=="Knockout" then .29 else .17
  for _,b in model:GetDescendants() do if b:IsA("Bone") then blendFrom[b]=b.Transform end end
 end
 local food=disc(1.75,.34,rgb(158,70,48)) food.Transparency=1
 local only={Lie=true,Sleep=true,Wake=true,Eat=true,Groom=true,Stop=true}
 local lengths={idle=9,Lie=3.6,Sleep=12,Wake=4.1,Rest=10,Drink=5,Eat=5,Groom=5.4,Stop=2,Turn=3.4,Heavy=2.1,Knockout=3,die=3,win=2.65,hit=1.1,attack=1.25}
 local bench=false
 local rippleOffset=.51
 local recoil=false
 local extras={Run=true,Sprint=true,Turn=true,Habit=true,Heavy=true,Knockout=true}
 local asset,move,book,st,tall,long,range,span,clock
 local speed,angle,zoom,paused,serial=1,1.18,1,false,0
 local rows,buttons={},{}
 local function paint(b,on) b.BackgroundColor3=if on then mint else tile b.TextColor3=if on then ink else white end
 local function name(a)
  local s=a:gsub("^creature_",""):gsub("_forge$",""):gsub("_"," "):gsub("%a+",function(x) return x:sub(1,1):upper()..x:sub(2) end)
  local first,last=s:match("^(%S+) (.+)$")
  return if last then last.." "..first else s
 end
 local function play(key)
  if move and not paused and model:GetAttribute("AimHeight") and model:GetAttribute("PreviewWalk")~=nil then transition(key) else blendFrom=nil end
  lastIssue="" holdUntil=0 lastRead=0
  primed=false
  spells.stop(model) serial+=1 clock=0 move=key
  model:SetAttribute("PreviewWalk",key=="walk" or key=="Run" or key=="Sprint")
  local form=forms[asset]
  book=if type(key)=="number" then P.of(form[1],form[2],key) else nil
  st=if book then P.STAGES[book.stage] else nil
  local anim=require(f.Clips[asset]).clips[key]
  span=if key=="Run" or key=="Sprint" then 8 elseif key=="Turn" or key=="Heavy" or key=="Knockout" then 1.45 elseif pose and key=="win" then 2.1 elseif book then book.frames/book.fps elseif key=="Rest" then 9 elseif key=="Drink" then 5 elseif anim and not anim.loop then anim.length+.45 elseif key=="walk" then 8 else 4.5
  if bench then span=lengths[key] or span end
  if key=="hit" then recoil=not recoil end
  food.Transparency=if key=="Eat" and bench then 0 else 1
  if food.Transparency==0 then
   local _,_,_,tip=pose("Eat",1.65,"idle")
   local width=math.clamp(long*.16,1,3.4)
   food.Size=Vector3.new(.18,width,width)
   food.Position=origin+Vector3.new(tip.X,.41,tip.Z)
   food.Color=if active[asset]=="giraffe" or active[asset]=="elephant" or active[asset]=="tortoise" or active[asset]=="rhino" then rgb(107,155,64) else rgb(158,70,48)
  end
  title.Text=name(asset).."   /   "..(if book then book.title else buttons[key].Text)
  for k,b in buttons do if k~='special' then paint(b,k==key) end end
  water.Transparency=if key=="Drink" and pose then .16 else 1
  if key=="Drink" and pose then
   local b,_,_,tip=pose("Drink",1.65,"idle")
   local mouth=model.PrimaryPart.CFrame:PointToObjectSpace((b.trunk4 or b.head).bone.TransformedWorldCFrame.Position)
   local width=math.clamp(long*.35,1.45,8)
   water.Size=Vector3.new(.18,width,width)
   water.Position=origin+Vector3.new(0,math.min(.32,tall*.025),mouth.Z-width*.24)
   if bench and tip then rippleOffset=width*.12 water.Position=origin+Vector3.new(tip.X,.25,tip.Z-rippleOffset) end
  end
  marker.Position=origin-Vector3.zAxis*range*(if key=="attack" then .6 else 1)
  model:SetAttribute("AimAt",marker.Position)
  marker.Transparency=if book or key=="magic" or key=="attack" then .2 else 1
  model:SetAttribute("BarnActivity",if type(key)=="string" and not anim then key else nil)
 end
 local function selectAnimal(a)
  if not portraits:FindFirstChild(a) then return end
  ocean=false
  if oceanButton then paint(oceanButton,false) oceanButton.Visible=a=="creature_elephant_forge" oceanButton.Text="Ocean FX • Off" end
  blendFrom=nil
  if model then presence.release(model) spells.stop(model) model:Destroy() paint(rows[asset],false) end
  asset=a paint(rows[a],true)
  model=game.ReplicatedStorage.Portraits[a]:Clone()
  model:SetAttribute("Asset",a) model:SetAttribute("Species",active[a])
  if bespoke and a=="creature_lion_sun_forge" then
   local ok,why=pcall(require(f.SunBenchmark).prepare,model)
   if not ok then warn("Sun Lion mesh preview unavailable",why) end
  end
  switch.Visible=true
  pose=if bespoke and switch.Visible then require(f.CreatureStudio).build(model) else nil
  monitor=if pose then studio.monitor(model) else nil
  checkButton.Visible=pose~=nil
  readout.Visible=checking==true and monitor~=nil
  if pose then refreshSkin(model) end
  switch.Text=if model:GetAttribute("Benchmark") then "Benchmark  /  Show original" elseif pose then "New rig   /   Show original" else "Original   /   Show new rig"
  paint(switch,pose~=nil)
  model:SetAttribute("AnimalId",1)
  for _,p in model:GetDescendants() do if p:IsA("BasePart") then p.CanCollide=false p.CanTouch=false p.CanQuery=false end end
  local size=model:GetExtentsSize() tall=size.Y long=size.Z range=math.max(long*1.45,tall*1.35,10)
  model:PivotTo(CFrame.new(origin)) model.Parent=stage
  if pose and (active[a]=="lion" or active[a]=="cheetah" or active[a]=="meerkat") then
   for i=-1,1 do
    local trail=Instance.new("Trail")
    trail.Name="ClawTrace" trail.Lifetime=.115 trail.FaceCamera=true trail.LightEmission=.82
    trail.Transparency=NumberSequence.new(.14,1)
    trail.Color=ColorSequence.new(Color3.fromRGB(255,246,190),Color3.fromRGB(255,174,76))
    trail.Attachment0=Instance.new("Attachment",model.PrimaryPart)
    trail.Attachment1=Instance.new("Attachment",model.PrimaryPart)
    trail.Enabled=false trail:SetAttribute("Finger",i) trail.Parent=model.PrimaryPart
   end
  end
  model:SetAttribute("AimAt",origin-Vector3.zAxis*range) model:SetAttribute("AimHeight",tall*.75)
  marker.Position=origin-Vector3.zAxis*range
  local oldAction=buttons.special
  if oldAction then buttons[oldAction.Text]=nil end
  buttons.special.Text=actions[active[a]] buttons[buttons.special.Text]=buttons.special
  for i=1,3 do local v=forms[a] local b=P.of(v[1],v[2],i) buttons[i].Text=string.rep("★",i).."  "..b.title buttons[i].TextSize=if #b.title>15 then 12 else 14 end
  buttons.Habit.Text=({lion="Mane shake",cheetah="Play bow",flamingo="Balance",jackal="Dig",elephant="Ear fan",giraffe="Look around",meerkat="Scan",rhino="Snort",tortoise="Bask"})[active[a]]
  bench=bespoke and pose~=nil
  for k in only do buttons[k].Visible=bench end
  if only[move] and not bench then move="idle" end
  buttons.Heavy.Text=if bench then "Heavy atk" else "Heavy"
  for k in extras do buttons[k].Visible=bespoke end
  if not bespoke and extras[move] then move="idle" end
  play(if buttons[move] then move elseif move then buttons.special.Text else "idle")
 end
 box(left,12,14,198,34,nil,"ANIMATIONS  /  37").TextColor3=mint
 local search=Instance.new("TextBox") search.Text="" search.PlaceholderText="Find an animal" search.ClearTextOnFocus=false search.Font=Enum.Font.GothamMedium search.TextSize=16 search.TextColor3=white search.PlaceholderColor3=muted search.BackgroundColor3=tile search.Position=UDim2.fromOffset(12,58) search.Size=UDim2.fromOffset(198,38) search.Parent=left Instance.new("UICorner",search)
 local list=Instance.new("ScrollingFrame") list.BackgroundTransparency=1 list.BorderSizePixel=0 list.Position=UDim2.fromOffset(12,110) list.Size=UDim2.new(1,-20,1,-124) list.ScrollBarThickness=4 list.CanvasSize=UDim2.new() list.AutomaticCanvasSize=Enum.AutomaticSize.Y list.Parent=left
 local stack=Instance.new("UIListLayout",list) stack.Padding=UDim.new(0,5) stack.SortOrder=Enum.SortOrder.Name
 for a in active do local b=box(list,0,0,193,38,tile,name(a),function() selectAnimal(a) end) b.Name=name(a) b.TextSize=14 rows[a]=b end
 search:GetPropertyChangedSignal("Text"):Connect(function()
  for _,b in rows do b.Visible=b.Name:lower():find(search.Text:lower(),1,true)~=nil end list.CanvasPosition=Vector2.zero
 end)
 box(right,12,16,198,40,tile,"Close   ×",hub.close)
 local function section(y,label) local b=box(right,10,y,202,26,nil,label) b.TextColor3=mint b.TextSize=13 end
 section(69,"RANCH")
 section(249,"COMBAT")
 section(414,"POWER ATTACKS")
 for i,key in {"idle","walk","Watch","Rest","Drink","special","attack","magic","hit","win","die"} do
  local j=if i<=6 then i-1 else i-7
  buttons[key]=box(right,12+102*(j%2),(if i<=6 then 101 else 281)+46*math.floor(j/2),96,40,tile,key:sub(1,1):upper()..key:sub(2),function() play(if key=="special" then actions[active[asset]] else key) end)
 end
 for i=1,3 do buttons[i]=box(right,12,443+(i-1)*44,198,43,tile,"",function() play(i) end) end
 section(577,"CAMERA")
 for i,label in {"L","R","−","+"} do box(right,12+(i-1)*51,608,45,40,tile,label,function()
  if i<=2 then angle+=if i==1 then -.45 else .45 else zoom=math.clamp(zoom*(if i==3 then 1.18 else .85),.45,2) end
 end) end
 local track=box(bar,14,12,500,6,tile) local fill=box(track,0,0,1,6,mint)
 local pause
 for i,k in {"Run","Sprint","Turn","Habit","Heavy","Knockout"} do
  local b=box(root,0,0,82,30,tile,k,function() play(k) end)
  b.Position=UDim2.new(.5,-256+(i-1)*86,1,-142) b.TextSize=12 buttons[k]=b
 end
 for i,k in {"Stop","Lie","Sleep","Wake","Eat","Groom"} do
  local b=box(root,0,0,82,30,tile,({Stop="Stop",Lie="Lie down",Sleep="Sleep",Wake="Wake up",Eat="Eat",Groom="Groom"})[k],function() play(k) end)
  b.Position=UDim2.new(.5,-256+(i-1)*86,1,-176) b.TextSize=12 buttons[k]=b
 end
 pause=box(bar,14,32,96,42,tile,"Pause",function() paused=not paused pause.Text=if paused then "Play" else "Pause" end)
 box(bar,118,32,94,42,tile,"Replay",function() play(move) paused=false pause.Text="Pause" end)
 local rates={}
 for i,v in {.25,.5,1,2} do rates[v]=box(bar,220+(i-1)*74,32,68,42,tile,v.."×",function() speed=v for k,b in rates do paint(b,k==v) end end) paint(rates[v],v==1) end
 local resize=cam:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
 local function stop()
  for g in hidden do if g.Parent then g.Enabled=true end end
  close=nil run:UnbindFromRenderStep("AdminMotionPreview") resize:Disconnect()
  if model then presence.release(model) spells.stop(model) end
  hub.compare=nil hub.choose=nil hub.preview=nil hub.surface=nil stage:Destroy() gui:Destroy()
  cam.CameraType=old[1] cam.CFrame=old[2] cam.Focus=old[3] cam.FieldOfView=old[4]
  if onExit then onExit() end
 end
 close=stop
 switch=box(root,0,0,206,34,tile,"",function() local at=clock bespoke=not bespoke selectAnimal(asset) clock=at end)
 switch.AnchorPoint=Vector2.new(.5,0) switch.Position=UDim2.new(.5,-177,0,66) switch.TextSize=13
 readout=box(root,0,0,450,46,ink,"")
 readout.Position=UDim2.new(.5,-225,0,106) readout.Visible=false readout.TextSize=13
 checkButton=box(root,0,0,114,34,tile,"Rig check",function()
  checking=not checking readout.Visible=checking and monitor~=nil paint(checkButton,checking)
  lastRead=0 holdUntil=0
 end)
 checkButton.Position=UDim2.new(.5,-67,0,66) checkButton.TextSize=14
 local surfaceButton,qualityButton
 local floorColours={rgb(136,108,79),rgb(72,122,85),rgb(29,102,137),rgb(145,174,188)}
 local function changeSurface()
  terrain=terrain%4+1
  surfaceButton.Text="Floor • "..surfaces[terrain]
  floorDisc.Color=floorColours[terrain]
  floorDisc.Material=Enum.Material.SmoothPlastic
  floorDisc.Transparency=if terrain==3 then .08 else 0
  if model then presence.release(model) end
 end
 floorDisc.Color=floorColours[terrain]
 surfaceButton=box(root,0,0,110,34,tile,"Floor • Dust",changeSurface)
 surfaceButton.TextSize=13 surfaceButton.Position=UDim2.new(.5,54,0,66)
 qualityButton=box(root,0,0,110,34,tile,"FX • "..presence.label(),function()
  qualityButton.Text="FX • "..presence.cycle()
 end)
 qualityButton.TextSize=13 qualityButton.Position=UDim2.new(.5,171,0,66)
 oceanButton=box(root,0,0,162,32,tile,"Ocean FX • Off",function()
  ocean=not ocean oceanButton.Text=if ocean then "Ocean FX • On" else "Ocean FX • Off"
  paint(oceanButton,ocean)
  if model then presence.release(model) end
 end)
 oceanButton.TextSize=13 oceanButton.Position=UDim2.new(.5,-81,0,107)
 oceanButton.Visible=false
 readout.Position=UDim2.new(.5,-225,0,143)
 hub.surface=changeSurface
 selectAnimal("creature_lion_sun_forge")
 task.defer(function() if list.Parent then list.CanvasPosition=Vector2.new(0,math.max(0,(rows[asset].AbsolutePosition.Y-list.AbsolutePosition.Y)-list.AbsoluteSize.Y*.35)) end end)
 cam.CameraType=Enum.CameraType.Scriptable
 local function frame(dt,warm)
  if not gui.Parent or not player:GetAttribute("Admin") or workspace.CurrentCamera~=cam then stop() return end
  if bench and not model:GetAttribute("Benchmark") and not model:GetAttribute("CleanWeights") and not model:GetAttribute("SkinFallback") and not warm then
   -- Start every clip only after its skin is fitted. Idle establishes the camera.
   if move~="idle" then
    pose("idle",0,"idle")
    if checking then readout.Text="Fitting preview mesh…" end
    return
   end
  end
  if not paused then clock+=dt*speed end
  if clock>=span then local carry=clock%span play(move) clock=carry end
  ripple.Transparency=1
  if water.Transparency<1 and clock>1.12 and clock<4.17 and (not bench or (clock<3.72 and (clock<2.23 or clock>2.7))) then
   local u=if bench then (clock*9/(2*math.pi))%1 else (clock*1.27)%1
   ripple.Position=water.Position+Vector3.new(0,.03,if bench then rippleOffset else water.Size.Y*.16)
   ripple.Size=Vector3.new(.17,(.05+.42*u)*water.Size.Y,(.05+.42*u)*water.Size.Y)
   ripple.Transparency=.34+.66*u
  end
  if not warm and not primed and st and clock>.12 then
   local target=clock
   for u=0,target-.01,.11 do clock=u frame(0,true) end
   clock=target
  end
  primed=true
  fill.Size=UDim2.fromScale(clock/span,1)
  local t=clock
  local along,up=0,0
  if st then
   along,up=P.travel(st,t,if st.path then math.max(0,range-long*(.5+(st.reach or 0))) else 0,tall)
   if st.own then local hit=P.timing(book) t=if t<hit then t*st.own/hit else t-hit+st.own end
  end
  if move=="attack" and pose then
   local x=math.clamp((t-.24)/.18,0,1) local back=math.clamp((t-.52)/.45,0,1)
   along=range*.22*x*x*(3-2*x)*(1-back*back*(3-2*back))
  end
  model:PivotTo(CFrame.new(origin+Vector3.new(0,up,-along)))
  local battle=marker.Transparency<1
  local aim=origin+Vector3.new(0,tall*.32,-(if battle then range*.45 else 0))
  if move=="Drink" or move=="Eat" or move=="Stop" then aim-=Vector3.zAxis*long*.17 end
  if move=="attack" then aim=origin+Vector3.new(0,tall*.4,-range*.19) battle=false end
  local dist=math.max(tall*2.38,long*1.69,if battle then range*1.92 else 0)*zoom*math.max(1,1.86*cam.ViewportSize.Y/cam.ViewportSize.X)
  if pose then dist*=1.08 end
  if asset=="creature_lion_sun_forge" and battle then aim+=Vector3.yAxis*(up*.55+1.6) if move==3 then aim+=Vector3.yAxis*3.4 dist*=1.15 end end
  if st then local hit=book.impact/book.fps local u=math.clamp((clock-hit+.34)/.34,0,1)*math.clamp((hit+.48-clock)/.48,0,1) dist*=1-.07*u*u end
  if bench and (move=="Sleep" or move=="Rest" or move=="Lie" or move=="Wake" or move=="die" or move=="Knockout") then
   aim-=Vector3.yAxis*math.min(.94,tall*.1)
  end
  if bench and move==3 then
   local hit=book.impact/book.fps
   local u=math.clamp((clock-hit*.36)/math.max(.1,hit*.64),0,1)
   local impact=math.exp(-((clock-hit)^2)/.037)
   aim+=Vector3.new(0,.18*impact*math.sin(68*clock),0)
   dist*=1-.105*math.sin(math.pi*u)-.045*impact
  end
  cam.FieldOfView=43 cam.Focus=CFrame.new(aim)
  cam.CFrame=CFrame.lookAt(aim+Vector3.new(math.sin(angle),.34,-math.cos(angle))*dist,aim)
  local state=model:GetAttribute("BarnActivity")
  local anim=if st then st.clip elseif state then "idle" else move

  if pose then
   local bones,solved,offset,_,cycle=pose(if move==2 and asset=="creature_lion_sun_forge" then 'flare' elseif st and asset~='creature_lion_sun_forge' then 'power' else state or anim,t,if bench and move=="hit" and recoil then "Right" else anim)
   if bench and offset and (move=="Stop" or move=="Turn") then model:PivotTo(CFrame.new(origin)*offset) end
   if not warm then
    local elapsed=if paused then 0 else dt*speed
    if blendFrom then
     blendTime+=elapsed
     local u=math.clamp(blendTime/blendLength,0,1)
     if u>=1 then blendFrom=nil else
      local weight=u*u*(3-2*u)
      cam.CFrame=viewFrom:Lerp(cam.CFrame,weight) cam.Focus=focusFrom:Lerp(cam.Focus,weight)
      if (poseFrom.Position-origin).Magnitude<math.max(long,tall)*.7 then
       model:PivotTo(poseFrom:Lerp(model:GetPivot(),weight))
      end
      for b,cf in blendFrom do if b.Parent then b.Transform=cf:Lerp(b.Transform,weight) end end
     end
    end
    presence.step(model,if book then st.clip else move,clock,elapsed,cycle,serial,if book then book.impact/book.fps else nil,surfaces[terrain],origin.Y,if ocean then "creature_elephant_ocean_forge" else nil)
   end
   if checking and monitor and not warm and os.clock()-lastRead>.04 then
    lastRead=os.clock()
    local summary,issue=monitor(solved)
    if issue~="" then lastIssue=string.format("%.2fs   %s",clock,issue) holdUntil=lastRead+1.2 end
    local warning=lastRead<holdUntil
    local status=if model:GetAttribute("SkinFallback") then "Original weights" elseif model:GetAttribute("Benchmark") then "Benchmark skin" elseif model:GetAttribute("CleanWeights") then "Refined weights" else "Checking weights…"
    readout.Text=summary.."\n"..(if warning then lastIssue else status.."   /   No joint warnings")
    readout.TextColor3=if warning then rgb(255,184,110) else mint
   end
   for _,v in model.PrimaryPart:GetChildren() do
    if v.Name=="ClawTrace" then
     local on=anim=="attack" and t>.26 and t<.57
     if on then
      local hand=(bones.foot_fr or bones.leg_fr).bone.TransformedWorldCFrame.Position
      local size=tall*.023
      local tip=hand+Vector3.new(0,v:GetAttribute("Finger")*size,-size*2)
      v.Attachment0.WorldPosition=tip
      v.Attachment1.WorldPosition=tip+Vector3.yAxis*size*.38
     end
     v.Enabled=on
    end
   end
   if anim=="magic" then spells.step(model,bones,serial,t) elseif st then spells.step(model,bones,serial,t,anim) elseif anim=="attack" then spells.step(model,bones,serial,t,true) end
  elseif state and barn(model,t) then wild.step(model,anim,t,t,true) else
   local _,bones,phase=clips.pose(model,anim,t,t)
   if bones then
    wild.step(model,anim,t,t,false,phase)
    if anim=="magic" then spells.step(model,bones,serial,t)
    elseif st then spells.step(model,bones,serial,t,anim)
    elseif anim=="attack" then spells.step(model,bones,serial,t,true) end
   end
  end
 end
 run:BindToRenderStep("AdminMotionPreview",Enum.RenderPriority.Camera.Value+20,function(dt)
  local ok,err=pcall(frame,dt) if not ok then warn(err) stop() end
 end)
 hub.compare=function() bespoke=not bespoke selectAnimal(asset) end
 hub.preview=play hub.choose=selectAnimal
end
return hub
