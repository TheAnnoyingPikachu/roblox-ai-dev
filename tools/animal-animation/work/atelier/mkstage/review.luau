local Run=game:GetService("RunService")
if not Run:IsStudio() then return end
local ui=script.Parent
local Http=game:GetService("HttpService")
local Codec=game:GetService("EncodingService")
local Input=game:GetService("UserInputService")
local Light=game:GetService("Lighting")
local V,C,A,rgb=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local tw,dim,sage,ink,stone=rgb(249,246,235),rgb(176,195,198),rgb(248,202,132),rgb(21,33,42),rgb(42,58,67)
local function label(name,t,x,y,w,h,size,col,isButton)
 local o=Instance.new(if isButton then 'TextButton' else 'TextLabel')
 o.Name=name o.AnchorPoint=Vector2.new(.5,.5)
 o.Position=UDim2.new(.5,x,0,y) o.Size=UDim2.fromOffset(w,h)
 o.BackgroundColor3=stone o.BackgroundTransparency=if isButton then 0 else 1
 o.BorderSizePixel=0 o.TextColor3=col or tw o.TextSize=size
 o.ZIndex=3 o.Font=Enum.Font.GothamMedium o.Text=t o.Parent=ui
 if isButton then Instance.new('UICorner',o).CornerRadius=UDim.new(0,8) end
 return o
end
local function strip(name)
 local f=Instance.new("Frame")
 f.Name=name f.BorderSizePixel=0 f.BackgroundColor3=ink f.ZIndex=1 f.Parent=ui
 return f
end
local top,bottom=strip("Header"),strip("Deck")
local title=label("Title","MEERKAT     /     MOTION REVIEW",0,30,440,30,15,tw)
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

local studio=Instance.new('Folder') studio.Name="Meerkat" studio.Parent=workspace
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
local floor=plate(rgb(39,54,63),V(1300,1,1300),C(0,-.71,0))
local back=plate(rgb(52,67,77),V(550,220,1),C(0,10,-25))
local views={}
for i,p in {pack,pack.B} do
 local config=if i==1 then cfg else p.config

 local m,b,release,em,points=Carve.create('meerkat',config,inflate(p.skin),inflate(p.surface))
 m.Parent=studio
 m.PrimaryPart.Color=rgb(255,255,255)
 m.Name=if i==1 then 'A    Earlier study' else 'B    Refined original'
 local base={} for name,o in b do base[name]=o.CFrame:Inverse() end
 local pad=plate(rgb(65,83,90),V(.09,4.88,4.88),C(),Enum.PartType.Cylinder)
 local trim=plate(if i==1 then rgb(146,162,168) else rgb(225,171,90),V(.047,4.90,4.90),C(),Enum.PartType.Cylinder)
 local tag=label("Model"..i,if i==1 then "A     EARLIER RIG" else "B     REFINED RIG",0,90,250,23,14,if i==1 then dim else sage)
 views[i]={config=config,model=m,bones=b,mesh=em,points=points,base=base,center=C(V(table.unpack(config.center))),pad=pad,trim=trim,tag=tag}
end
busy:Destroy()
local eyeMesh=views[2].mesh
local eyes=if pack.B.eye then inflate(pack.B.eye) else nil
local offset=pack.B.body
local stops=pack.B.stops or 1
local count=if eyes then buffer.len(eyes)/(12*(stops+1)) else 0
local function blinkEye(t)
 local f=math.clamp(t,0,1)*stops
 local h=math.min(stops-1,math.floor(f))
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
local bindPose,paused,solo,hands=false,false,false,false
local speed,angle,pitch,time,zoom=1,145,7,0,1
local list=pack.takes
local index=table.find(list,"Groom") or 1
local rows,key,duration,refrows
local bars,fast={},{}
local function btn(id,t,x,y,w,fn)
 local b=label(id,t,x,y,w,35,14,tw,true)
 table.insert(bars,{b,x,y,w})
 b.Activated:Connect(fn) return b
end
local function tint(b,on)
 b.BackgroundColor3=if on then sage else stone
 b.TextColor3=if on then ink else tw
end
local name=label('Take','',0,0,220,38,17,tw)
local hint=label('Hint','Drag to orbit    ·    Wheel to zoom    ·    Space to pause    ·    H for hands    ·    1 / 2 / 3 powers',0,0,660,24,12,dim)
local track=strip('Timeline')
track.BackgroundColor3=stone track.ZIndex=3
local fill=Instance.new('Frame') fill.BackgroundColor3=sage fill.BorderSizePixel=0 fill.ZIndex=4 fill.Parent=track
local play,view,rate,detail,rest
local function clearBind()
 bindPose=false
 rest.Text="Bind pose"
 tint(rest,false)
end
local function choose(id)
 index=(id-1)%#list+1 key=list[index] time=0
 rows=decode(pack.B[key],pack.B.config)
 refrows=decode(pack[key],cfg)
 clearBind()
 duration=cfg.clips[key][2]
 ui:SetAttribute('Action',key)
 name.Text=string.format("%02d    /    %s",index,pack.B.config.clips[key][1])
 for clip,b in fast do tint(b,clip==key) end
end
local function pause()
 clearBind()
 paused=not paused play.Text=if paused then 'Play' else 'Pause'
end
local function toggle()
 solo=not solo zoom=1 view.Text=if solo then 'Compare' else 'Solo B'
 tint(view,solo)
end
local function closeup()
 hands=not hands zoom=1 detail.Text=if hands then "Full body" else "Hands"
 tint(detail,hands)
 ui:SetAttribute("Hands",hands)
end
local function slow()
 speed=if speed==1 then .35 elseif speed==.35 then .15 else 1
 rate.Text=if speed==1 then '1×' elseif speed==.35 then '0.35×' else '0.15×'
 tint(rate,speed<1)
end
local function bindMode()
 bindPose=not bindPose
 rest.Text=if bindPose then "Motion" else "Bind pose"
 tint(rest,bindPose)
end
btn('Prev','‹',-301,113,46,function() choose(index-1) end)
play=btn('Play','Pause',-236,113,70,pause)
rate=btn('Rate','1×',-159,113,70,slow)
detail=btn('Hands','Hands',129,113,90,closeup)
view=btn('View','Solo B',226,113,90,toggle)
btn('Next','›',301,113,46,function() choose(index+1) end)
rest=label("Bind","Bind pose",0,26,102,32,14,tw,true)
rest.Activated:Connect(bindMode)
local shortcuts={{'idle','Idle'},{'Run','Run'},{'Lie','Lie down'},{'Wake','Rise'},{'Groom','Groom'},{'attack','Jab'},{'sunfall','Power'}}
for i,data in shortcuts do
 local key0=data[1]
 fast[key0]=btn('Go'..i,data[2],(i-4)*94,58,84,function() choose(table.find(list,key0)) end)
end
local dragging,scrub=nil,false
local function seek(x)
 clearBind()
 time=math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1)*duration
end
local function stepFrame(direction)
 if not paused then pause() else clearBind() end
 local freq=(#rows-1)/duration
 time=math.clamp((math.round(time*freq)+direction)/freq,0,duration)
end
Input.InputBegan:Connect(function(o,captured)
 if captured or Input:GetFocusedTextBox() then return end
 if o.UserInputType==Enum.UserInputType.MouseButton1 then
  if math.abs(o.Position.Y-track.AbsolutePosition.Y)<10 and o.Position.X>=track.AbsolutePosition.X and o.Position.X<=track.AbsolutePosition.X+track.AbsoluteSize.X then
   scrub=true seek(o.Position.X)
  elseif o.Position.Y>top.AbsoluteSize.Y and o.Position.Y<bottom.AbsolutePosition.Y then dragging=o.Position end
 elseif o.KeyCode==Enum.KeyCode.Space then pause()
 elseif o.KeyCode==Enum.KeyCode.Right then choose(index+1)
 elseif o.KeyCode==Enum.KeyCode.Left then choose(index-1)
 elseif o.KeyCode==Enum.KeyCode.B then toggle()
 elseif o.KeyCode==Enum.KeyCode.H then closeup()
 elseif o.KeyCode==Enum.KeyCode.T then bindMode()
 elseif o.KeyCode==Enum.KeyCode.Comma then stepFrame(-1)
 elseif o.KeyCode==Enum.KeyCode.Period then stepFrame(1)
 elseif o.KeyCode==Enum.KeyCode.One then choose(table.find(list,'pounce'))
 elseif o.KeyCode==Enum.KeyCode.Two then choose(table.find(list,'flare'))
 elseif o.KeyCode==Enum.KeyCode.Three then choose(table.find(list,'sunfall')) end
end)
Input.InputEnded:Connect(function(o) if o.UserInputType==Enum.UserInputType.MouseButton1 then dragging=nil scrub=false end end)
Input.InputChanged:Connect(function(o)
 if o.UserInputType==Enum.UserInputType.MouseMovement then
  if dragging then
   angle+=(o.Position.X-dragging.X)*.45
   pitch=math.clamp(pitch+(o.Position.Y-dragging.Y)*.24,-12,50)
   dragging=o.Position
  end
  if scrub then seek(o.Position.X) end
 elseif o.UserInputType==Enum.UserInputType.MouseWheel then zoom=math.clamp(zoom*1.1^o.Position.Z,.75,2.15) end
end)
local function framing()
 local w,h=math.max(1,camera.ViewportSize.X),math.max(1,camera.ViewportSize.Y)
 local s=math.min(1,w/680,h/490)
 local slot=math.max(1,h-224*s)
 local tall=if hands then 2.48 else 5.72
 local wide=if hands then 3.97 else 5.68
 local span=math.max((solo and wide or 2*wide)*h/w,tall*h/slot)/zoom
 local spacing=math.clamp(w*span/h*.205,wide*.32,wide*.73)
 if not solo then spacing=math.min(spacing,w*span/h*.25) end
 local mid=2.32
 local focus=V(0,mid-30*s*span/h,0)
 floor.Transparency=if hands then 1 else 0
 local a=math.rad(if hands then pitch-4 else math.max(pitch,1))
 local dist=span*.5/math.tan(math.rad(4))
 camera.CameraType=Enum.CameraType.Scriptable camera.FieldOfView=8
 camera.CFrame=CFrame.lookAt(focus+V(0,dist*math.sin(a),dist*math.cos(a)),focus)
 camera.Focus=C(focus)
 local rot=A(0,math.rad(angle),0)
 for i,o in views do
  local x=if solo then (if i==1 then -300 else 0) else (2*i-3)*spacing
  local place=C(x,0,0)*rot
  if hands then
   local function anchor(n)
    if bindPose then return o.rest[n] end
    return o.pose[n] and o.pose[n].Position
   end
   local chest=anchor('chest') or V(0,2.72,-.65)
   local handL=anchor('HandL') or anchor('WristL') or anchor('ForearmL') or chest
   local handR=anchor('HandR') or anchor('WristR') or anchor('ForearmR') or chest
   local target=chest*.56+(handL+handR)*.22+V(0,-.12,0)
   place=C(x,mid,0)*rot*C(-target)
  end
  o.pad.Transparency=if hands then 1 else 0
  o.trim.Transparency=o.pad.Transparency
  o.pad.CFrame=C(x,-.047,0)*A(0,0,math.pi/2)
  o.trim.CFrame=C(x,-.113,0)*A(0,0,math.pi/2)
  o.model:PivotTo(place)
  o.tag.Visible=not solo or i==2
  o.tag.Position=UDim2.new(.5,x*h/span,0,60*s)
  o.tag.TextSize=math.max(9,14*s)
 end
 top.Size=UDim2.new(1,0,0,82*s)
 bottom.Size=UDim2.new(1,0,0,142*s)
 bottom.Position=UDim2.new(0,0,1,-142*s)
 title.Position=UDim2.new(.5,0,0,25*s)
 title.TextSize=math.max(9,15*s)
 rest.Position=UDim2.new(1,-63*s,0,25*s)
 rest.Size=UDim2.fromOffset(102*s,32*s)
 rest.TextSize=math.max(8,14*s)
 for _,b in bars do
  b[1].Position=UDim2.new(.5,b[2]*s,1,-b[3]*s)
  b[1].Size=UDim2.fromOffset(b[4]*s,35*s)
  b[1].TextSize=math.max(8,14*s)
 end
 name.Position=UDim2.new(.5,-20*s,1,-113*s)
 name.Size=UDim2.fromOffset(206*s,35*s)
 name.TextSize=math.max(8,16*s)
 name.TextTruncate=Enum.TextTruncate.AtEnd
 hint.Position=UDim2.new(.5,0,1,-19*s)
 hint.TextSize=math.max(7,12*s)
 hint.Visible=w>415
 track.Size=UDim2.fromOffset(648*s,4) track.Position=UDim2.new(.5,-324*s,1,-86*s)
end
choose(index)
for _,v in views do
 v.rest={} v.pose={}
 for i,n in v.config.names do v.rest[n]=V(table.unpack(v.config.pivots[i])) end
end
local nextcue={Lie='Sleep',Wake='idle',LieCurl='SleepCurl',Rise='idle',Jump='Land',Accel='Run',Brake='Stop'}
local function sample(t,n)
 local f=t*(n-1)
 local j=math.min(math.floor(f)+1,n-1)
 return j,f-j+1
end
Run:BindToRenderStep('MeerkatReview',Enum.RenderPriority.Camera.Value+2,function(dt)
 if not paused and not scrub and not bindPose then
  time+=math.min(dt,.12)*speed
  if time>duration then
   if nextcue[key] then choose(table.find(list,nextcue[key])) else time%=duration end
  end
 end
 local t=math.clamp(time/duration,0,1)
 fill.Size=UDim2.fromScale(t,1)
 local blink=if pack.lids then pack.lids[key] else nil
 local close=0
 if eyes and blink and not bindPose then
  local j,alpha=sample(t,#blink)
  close=math.clamp(blink[j]+(blink[j+1]-blink[j])*alpha,0,1)
 end
 if close~=lastBlink then
  blinkEye(close)
  lastBlink=close
 end
 for i,v in views do
  local action=if i==1 then refrows else rows
  local j,alpha=sample(t,#action)
  local pose=v.pose
  for _,n in v.config.names do
   pose[n]=action[j][n]:Lerp(action[j+1][n],alpha)
   local parent=pose[v.config.parents[n]] or v.center
   v.bones[n].Transform=if bindPose then CFrame.identity else v.base[n]*parent:ToObjectSpace(pose[n])
  end
 end
 framing()
end)
ui:SetAttribute('Ready',true)
ui:SetAttribute('Hands',false)
print('Meerkat ready',#list,views[1].model:GetAttribute('PaintedPoints'),views[2].model:GetAttribute('PaintedPoints'),#cfg.names,#pack.B.config.names)
