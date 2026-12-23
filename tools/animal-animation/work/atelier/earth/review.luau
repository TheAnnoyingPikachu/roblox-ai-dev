local Run=game:GetService("RunService")
if not Run:IsStudio() then return end
local ui=script.Parent
local Http=game:GetService("HttpService")
local Codec=game:GetService("EncodingService")
local Input=game:GetService("UserInputService")
local Light=game:GetService("Lighting")
local V,C,A,rgb=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local tw,dim,sage,ink,stone=rgb(249,246,235),rgb(176,195,198),rgb(167,230,189),rgb(21,33,42),rgb(42,58,67)
local function label(name,t,x,y,w,h,size,col,isButton)
 local o=Instance.new(if isButton then 'TextButton' else 'TextLabel')
 o.Name=name o.AnchorPoint=Vector2.new(.5,.5)
 o.Position=UDim2.new(.5,x,0,y) o.Size=UDim2.fromOffset(w,h)
 o.BackgroundColor3=stone o.BackgroundTransparency=if isButton then 0 else 1
 o.BorderSizePixel=0 o.TextColor3=col or tw o.TextSize=size
 o.Font=Enum.Font.GothamMedium o.Text=t o.Parent=ui
 if isButton then Instance.new('UICorner',o).CornerRadius=UDim.new(0,8) end
 return o
end
local title=label("Title","EARTH RHINO     /     ORIGINAL ART     ·     MOTION REVIEW",0,30,440,30,15,tw)
local busy=label("Loading","Fitting both models…",0,106,460,40,16,sage)
local Carve=require(script:WaitForChild('Carve'))
local packets=script:WaitForChild('Bank')
local strs={}
for i=1,#packets:GetChildren() do strs[i]=packets:WaitForChild(tostring(i)).Value end
local pack=Http:JSONDecode(table.concat(strs))
local cfg=Http:JSONDecode(pack.config)
local function inflate(s)
 return Codec:DecompressBuffer(Codec:Base64Decode(buffer.fromstring(s)),Enum.CompressionAlgorithm.Zstd)
end
local function decode(s,config)
 local data=inflate(s)
 local n=buffer.len(data)/(14*#config.names)
 assert(n>1 and n%1==0,"Invalid clip")
 local rows=table.create(n)
 for j=1,n do rows[j]={} end
 local c={}
 local stride=n*2
 for i,name in config.names do
  local offset=(i-1)*stride*7
  for l=1,7 do c[l]=0 end
  for j=1,n do
   for l=1,7 do
    c[l]=(c[l]+buffer.readi16(data,offset+(j-1)*2+(l-1)*stride)+32768)%65536-32768
   end
   local a=config.precision
   rows[j][name]=C(c[1]/a,c[2]/a,c[3]/a,c[5]/30000,c[6]/30000,c[7]/30000,c[4]/30000)
  end
 end
 return rows
end

local studio=Instance.new('Folder') studio.Name="Earth Rhino" studio.Parent=workspace
local camera=workspace.CurrentCamera
camera.CameraType=Enum.CameraType.Scriptable
local function plate(col,s,cf,shape)
 local p=Instance.new("Part") p.Name="Stage" p.Anchored=true p.Size=s p.CFrame=cf
 p.CanTouch=false p.CanCollide=false p.CanQuery=false p.Color=col
 p.Material=Enum.Material.SmoothPlastic p.CastShadow=false p.Shape=shape or Enum.PartType.Block p.Parent=studio
 return p
end
Light.Brightness=2.1 Light.Ambient=rgb(157,158,169) Light.OutdoorAmbient=rgb(169,165,166)
Light.ClockTime=13.5 Light.GlobalShadows=true Light.GeographicLatitude=26
Light.EnvironmentDiffuseScale=.23 Light.EnvironmentSpecularScale=.16
local floor=plate(rgb(39,54,63),V(1300,1,1300),C(0,-.96,0))
local back=plate(rgb(31,45,55),V(550,220,1),C(0,10,-82))
local views={}
for i,p in {pack,pack.B} do
 local config=if i==1 then cfg else p.config

 local m,b,release,em,points=Carve.create('rhino_earth',config,inflate(p.skin),inflate(p.surface))
 m.Parent=studio
 m.PrimaryPart.Color=rgb(255,255,255)
 m.Name=if i==1 then 'A    Earlier study' else 'B    Refined original'
 local base={} for name,o in b do base[name]=o.CFrame:Inverse() end
 local pad=plate(rgb(65,83,90),V(.24,22,22),C(),Enum.PartType.Cylinder)
 local trim=plate(if i==1 then rgb(146,162,168) else rgb(133,206,162),V(.10,22.08,22.08),C(),Enum.PartType.Cylinder)
 local tag=label("Model"..i,if i==1 then "A     EARLIER RIG" else "B     REFINED RIG",0,90,250,23,14,if i==1 then dim else sage)
 views[i]={model=m,bones=b,mesh=em,points=points,base=base,center=C(V(table.unpack(config.center))),pad=pad,trim=trim,tag=tag}
end
busy:Destroy()
local eyeMesh=views[2].mesh
local eyes=inflate(pack.B.eye)
local offset=pack.B.body
local count=buffer.len(eyes)/60
local function blinkEye(t)
 local f=math.clamp(t,0,1)*4
 local h=math.min(3,math.floor(f))
 local blend=f-h
 local delta=count*12
 for i=1,count do
  local j=h*delta+(i-1)*12
  local function val(n)
   local a=buffer.readf32(eyes,j+n)
   return a+(buffer.readf32(eyes,j+n+delta)-a)*blend
  end
  eyeMesh:SetPosition(views[2].points[offset+i],V(val(0),val(4),val(8)))
 end
end
local lastBlink=0
local bindPose=false
local restLabel
local list=pack.takes
local index=2
local paused=false
local speed=1
local angle=133
local time=0
local solo=false
local zoom=1
local rows,key,duration,refrows
local bars={}
local function btn(id,t,x,y,w,fn)
 local b=label(id,t,x,y,w,35,14,tw,true)
 table.insert(bars,{b,x,y,w})
 b.Activated:Connect(fn) return b
end
local name=label('Take','',0,0,300,38,17,tw)
local hint=label('Hint','Drag to orbit    ·    Scroll to zoom    ·    Space pauses    ·    1 / 2 / 3 powers',0,0,490,24,12,dim)
local track=Instance.new('Frame') track.Name='Timeline' track.Parent=ui track.BackgroundColor3=stone track.BorderSizePixel=0
local fill=Instance.new('Frame') fill.BackgroundColor3=sage fill.BorderSizePixel=0 fill.Parent=track
local function choose(id)
 index=(id-1)%#list+1 key=list[index] time=0
 rows=decode(pack.B[key],pack.B.config)
 refrows=decode(pack[key],cfg)
 bindPose=false
 if restLabel then restLabel.Text='Bind pose' end
 duration=cfg.clips[key][2]
 ui:SetAttribute('Action',key)
 name.Text=string.format("%02d    /    %s",index,cfg.clips[key][1])
end
local play,view,rate
local function pause() paused=not paused play.Text=if paused then 'Play' else 'Pause' end
local function toggle() solo=not solo zoom=1 view.Text=if solo then 'Compare' else 'Solo B' end
btn('Prev','‹',-251,113,48,function() choose(index-1) end)
btn('Next','›',251,113,48,function() choose(index+1) end)
play=btn('Play','Pause',-190,113,67,pause)
view=btn('View','Solo B',178,113,86,toggle)
rate=btn('Rate','1×',-245,58,60,function() speed=if speed==1 then .35 else 1 rate.Text=if speed==1 then '1×' else '0.35×' end)
local function bindMode()
 bindPose=not bindPose
 restLabel.Text=if bindPose then 'Motion' else 'Bind pose'
end
restLabel=label("Bind","Bind pose",0,33,104,32,14,tw,true)
restLabel.Activated:Connect(bindMode)
local shortcuts={{'walk','Walk'},{'Sprint','Run'},{'Lie','Lie down'},{'Wake','Rise'},{'Groom','Groom'},{'sunfall','Power'}}
for i,data in shortcuts do
 local key0=data[1]
 btn('Go'..i,data[2],-169+81*(i-1),58,76,function() choose(table.find(list,key0)) end)
end
local dragging,scrub=false,false
local function seek(x) time=math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)*duration end
Input.InputBegan:Connect(function(o,captured)
 if captured then return end
 if o.UserInputType==Enum.UserInputType.MouseButton1 then
  if math.abs(o.Position.Y-track.AbsolutePosition.Y)<9 then scrub=true seek(o.Position.X)
  else dragging=o.Position.X end
 elseif o.KeyCode==Enum.KeyCode.Space then pause()
 elseif o.KeyCode==Enum.KeyCode.Right then choose(index+1)
 elseif o.KeyCode==Enum.KeyCode.Left then choose(index-1)
 elseif o.KeyCode==Enum.KeyCode.B then toggle()
 elseif o.KeyCode==Enum.KeyCode.T then bindMode()
 elseif o.KeyCode==Enum.KeyCode.One then choose(table.find(list,'pounce'))
 elseif o.KeyCode==Enum.KeyCode.Two then choose(table.find(list,'flare'))
 elseif o.KeyCode==Enum.KeyCode.Three then choose(table.find(list,'sunfall')) end
end)
Input.InputEnded:Connect(function(o) if o.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false scrub=false end end)
Input.InputChanged:Connect(function(o)
 if o.UserInputType==Enum.UserInputType.MouseMovement then
  if dragging then angle+=(o.Position.X-dragging)*.5 dragging=o.Position.X end
  if scrub then seek(o.Position.X) end
 elseif o.UserInputType==Enum.UserInputType.MouseWheel then zoom=math.clamp(zoom*1.1^o.Position.Z,.75,2.2) end
end)
local function layout()
 local w,h=camera.ViewportSize.X,camera.ViewportSize.Y
 local s=math.min(1,w/574,h/500)
 local span=math.max((solo and 25 or 48)*h/w,(solo and 14.9 or 17.4)*h/math.max(h-197*s,100))/zoom
 local focus=V(0,4.86-27*s*span/h,0)
 local a=math.rad(12)
 local dist=span*.5/math.tan(math.rad(5.5))
 camera.CameraType=Enum.CameraType.Scriptable camera.FieldOfView=11
 camera.CFrame=CFrame.lookAt(focus+V(0,dist*math.sin(a),dist*math.cos(a)),focus)
 camera.Focus=C(focus)
 for i,o in views do
  local x=if solo then (if i==1 then -300 else 0) else (i-1.5)*23.6
  o.pad.CFrame=C(x,-.13,0)*A(0,0,math.pi/2) o.trim.CFrame=C(x,-.3,0)*A(0,0,math.pi/2)
  o.model:PivotTo(C(x,0,0)*A(0,math.rad(angle),0))
  o.tag.Visible=not solo or i==2
  o.tag.Position=UDim2.new(.5,x*h/span,0,math.max(66*s,h*.48-8*h/span-22*s))
  o.tag.TextSize=math.max(11,14*s)
 end
 title.Position=UDim2.new(.5,0,0,29*s)
 title.TextSize=math.min(15,math.max(10,w/47))
 restLabel.Position=UDim2.new(1,-64,0,29*s)
 restLabel.Visible=w>665
 for _,b in bars do
  b[1].Position=UDim2.new(.5,b[2]*s,1,-b[3]*s)
  b[1].Size=UDim2.fromOffset(b[4]*s,35*s)
  b[1].TextSize=math.max(11,14*s)
 end
 name.Position=UDim2.new(.5,-9*s,1,-113*s) name.TextSize=math.max(11,16*s)
 hint.Position=UDim2.new(.5,0,1,-19*s)
 track.Size=UDim2.fromOffset(550*s,4) track.Position=UDim2.new(.5,-275*s,1,-87*s)
end
choose(index)
local state={}
local ref={}
local nextcue={Lie='Sleep',Wake='idle',LieCurl='SleepCurl',Rise='idle',Jump='Land',Accel='Run',Brake='Stop'}
Run:BindToRenderStep('EarthRhino',Enum.RenderPriority.Camera.Value+2,function(dt)
 if not paused and not scrub and not bindPose then
  time+=math.min(dt,.12)*speed
  if time>duration then
   if nextcue[key] then choose(table.find(list,nextcue[key])) else time%=duration end
  end
 end
 layout()
 fill.Size=UDim2.fromScale(time/duration,1)
 local f=math.clamp(time/duration,0,1)*(#rows-1)
 local j=math.min(math.floor(f)+1,#rows-1)
 local alpha=f-j+1
 for _,n in cfg.names do state[n]=rows[j][n]:Lerp(rows[j+1][n],alpha) end
 local blink=pack.lids[key]
 local close=if blink then math.clamp(blink[j]+(blink[j+1]-blink[j])*alpha,0,1) else 0
 if bindPose then close=0 end
 if close~=lastBlink then
  blinkEye(close)
  lastBlink=close
 end
 local q=math.clamp(time/duration,0,1)*(#refrows-1)
 local prev=math.min(math.floor(q)+1,#refrows-1)
 for _,n in cfg.names do ref[n]=refrows[prev][n]:Lerp(refrows[prev+1][n],q-prev+1) end
 for i,v in views do
  local pose=if i==1 then ref else state
  for _,n in cfg.names do
   v.bones[n].Transform=if bindPose then CFrame.identity else v.base[n]*(pose[cfg.parents[n]] or v.center):ToObjectSpace(pose[n])
  end
 end
end)
ui:SetAttribute('Ready',true)
print('Earth Rhino ready',#list,views[1].model:GetAttribute('PaintedPoints'),views[2].model:GetAttribute('PaintedPoints'))
