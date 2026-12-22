-- Studio motion review. The caller owns the camera, playback clock and ScreenGui.
local Input = game:GetService("UserInputService")
local Panel = {}
local V, U = Vector2.new, UDim2.fromOffset
local rgb = Color3.fromRGB
local ink, keycap, highlight = rgb(15,31,41), rgb(37,58,70), rgb(67,99,106)
local white, dim, gold, mint = rgb(255,248,232), rgb(180,205,211), rgb(255,191,99), rgb(127,216,201)
local phases = {"Anticipation","Load","Release","Contact","Follow-through","Recovery","Return"}
local groups = {
 {"idle","walk","Trot","Run","Sprint","Accel","Brake","Stop","Reverse","Left","Right","Sharp","Turn","Jump","Land"},
 {"Alert","Drowsy","Watch","Sniff","Yawn","Stretch","Shake","Habit","Groom","Scratch","Rest","Lie","Sleep","Wake","LieCurl","SleepCurl","Rise","Drink","Sip","Eat","Chew"},
 {"Battle","Guard","attack","Claw","Heavy","magic","hit","pounce","flare","sunfall","RecoilR","Knockout","die","win"}
}
local categories = {"Movement","Living","Combat"}
local power = {pounce=true,flare=true,sunfall=true}
local views = {"Both rigs","New rig","Current rig"}
local levels = {1,.5,.25,1.5}
local zooms = {1,.82,1.2}

local function caption(k)
 local species,variant = k:match("^([^_]+)_?(.*)$")
 if variant=="blackhole" then variant="black hole" end
 if variant=="gemshell" then variant="gem shell" end
 return string.upper(if variant~="" then variant.." "..species else species)
end

local function rect(parent,name,x,y,w,h,color,radius,class)
 local b=Instance.new(class or "Frame")
 b.Name=name
 b.Position=U(x,y)
 b.Size=U(w,h)
 b.BorderSizePixel=0
 if color then b.BackgroundColor3=color else b.BackgroundTransparency=1 end
 if radius then
  local round=Instance.new("UICorner")
  round.CornerRadius=UDim.new(0,radius)
  round.Parent=b
 end
 b.Parent=parent
 return b
end

local function text(parent,name,x,y,w,h,title,size,bg,handler)
 local t=rect(parent,name,x,y,w,h,bg,if bg then 7 else nil,if handler then "TextButton" else "TextLabel")
 t.Text=title
 t.Font=Enum.Font.GothamBold
 t.TextColor3=white
 t.TextSize=size
 t.TextTruncate=Enum.TextTruncate.AtEnd
 if handler then t.Activated:Connect(handler) end
 return t
end

local function strip(parent,name,x,y,w,h)
 local row=rect(parent,name,x,y,w,h,nil,nil,"ScrollingFrame")
 row.ScrollingDirection=Enum.ScrollingDirection.X
 row.ScrollBarThickness=3
 row.ScrollBarImageColor3=mint
 row.ScrollingEnabled=false
 row.CanvasSize=U(w,h)
 row.ClipsDescendants=true
 return row
end

local function style(o,bg,fg)
 o.BackgroundColor3=bg
 o.TextColor3=fg
end

function Panel.new(gui,config,api)
 local views=if config.static then {"Side by side","New rig","Original pose"} else views
 local root=rect(gui,"MotionPanel",0,0,1,1)
 root.Size=UDim2.fromScale(1,1)
 local function dock(name,anchor)
  local f=rect(root,name,0,0,1,1,ink,12)
  f.AnchorPoint=V(.5,anchor)
  local s=Instance.new("UIScale")
  s.Parent=f
  return f,s
 end
 local top,ts=dock("Transport",0)
 local bar,bs=dock("Library",1)
 top.Position=UDim2.new(.5,0,0,10)
 bar.Position=UDim2.new(.5,0,1,-10)
 local drawer=rect(top,"Animals",6,64,264,300,ink,10)
 drawer.Visible=false drawer.ZIndex=8
 local list=rect(drawer,"Roster",6,6,252,288,nil,nil,"ScrollingFrame")
 list.ZIndex=9 list.ScrollBarThickness=4 list.ScrollBarImageColor3=mint
 list.CanvasSize=U(0,#config.roster*32) list.ScrollingDirection=Enum.ScrollingDirection.Y
 for i,id in config.roster do
  local option=text(list,id,0,(i-1)*32,242,29,caption(id),13,if id==config.k then gold else keycap,function()
   drawer.Visible=false api.animal(id)
  end)
  option.ZIndex=10
  if id==config.k then option.TextColor3=ink end
 end
 local title=text(top,"Creature",16,6,230,19,(config.title or caption(config.k)).."   [change]",13,nil,function()
  drawer.Visible=not drawer.Visible
  if drawer.Visible then
   local index=table.find(config.roster,config.k) or 1
   list.CanvasPosition=V(0,math.max(0,index-5)*32)
  end
 end)
 title.TextXAlignment=Enum.TextXAlignment.Left
 title.TextColor3=mint
 local playing=text(top,"Clip",16,24,230,30,"",19)
 playing.TextXAlignment=Enum.TextXAlignment.Left
 local clock=text(top,"Clock",260,6,125,23,"",14)
 clock.Font=Enum.Font.Code
 clock.TextXAlignment=Enum.TextXAlignment.Left
 local phase=text(top,"Phase",400,6,150,23,"",13)
 phase.TextColor3=gold
 phase.TextXAlignment=Enum.TextXAlignment.Right
 local rail=rect(top,"Timeline",260,38,290,6,highlight,3)
 local fill=rect(rail,"Elapsed",0,0,1,6,gold,3)
 local pin=rect(rail,"Contact",0,-4,2,14,white,1)
 pin.Visible=false
 local thumb=rect(rail,"Cursor",0,-3,12,12,gold,6)
 local pick=text(top,"Seek",250,26,310,31,"",10,nil,function() end)
 pick.AutoButtonColor=false
 local hub=text(top,"Hub",0,11,123,38,"Animation hub",14,keycap,api.hub)
 local close=text(top,"Close",0,11,65,38,"Close",14,keycap,api.close)
 local tool=strip(bar,"Tools",10,9,1200,39)
 local sheet=strip(bar,"Takes",141,53,1050,96)
 local tabs,buttons,clips={},{},config.clips
 local selected,active,running=nil,1,nil
 local currentLength=0
 local nextX=0
 local function control(name,w,label,action)
  local b=text(tool,name,nextX,0,w,34,label,14,keycap,action)
  nextX+=w+6
  return b
 end
 local speedIndex,mode,zoomIndex,angle=1,2,1,-55
 local speed,view,sequence,zoom
 local pause=control("Pause",76,"Pause",api.pause)
 style(pause,mint,ink)
 speed=control("Speed",63,"1x",function()
  speedIndex=speedIndex%#levels+1
  speed.Text=tostring(levels[speedIndex]).."x"
  api.speed(levels[speedIndex])
 end)
 view=control("Compare",119,views[mode],function()
  mode=mode%3+1
  view.Text=views[mode]
  api.mode(mode)
 end)
 local function orbit(value)
  angle=value%360
  api.angle(angle)
 end
 control("OrbitLeft",80,"Orbit -",function() orbit(angle-22.5) end)
 control("OrbitRight",80,"Orbit +",function() orbit(angle+22.5) end)
 control("Profile",62,"Side",function() orbit(-90) end)
 zoom=control("Zoom",82,"Zoom",function()
  zoomIndex=zoomIndex%#zooms+1
  zoom.Text=({"Zoom","Closer","Wider"})[zoomIndex]
  api.zoom(zooms[zoomIndex])
 end)
 control("Reset",65,"Reset",function()
  zoomIndex=1
  zoom.Text="Zoom"
  api.zoom(1)
  orbit(-55)
 end)
 local function toggle(name,w,value,callback)
  local b
  local function set(enabled)
   value=enabled
   style(b,if value then mint else keycap,if value then ink else white)
   if name=="FX" then b.Text=if value then "FX on" else "FX off" end
  end
  b=control(name,w,name,function()
   set(not value)
   callback(value)
  end)
  set(value)
  return set
 end
 toggle("FX",67,true,api.fx)
 toggle("Skeleton",88,false,api.skeleton)
 local terrain,slope
 terrain=toggle("Terrain",82,false,function(on)
  if on then slope(false) api.slope(false) end
  api.ground(on)
 end)
 slope=toggle("Slope",66,false,function(on)
  if on then terrain(false) api.ground(false) end
  api.slope(on)
 end)
 local function sequenceState(tab)
  running=tab
  sequence.Text=if tab then "End sequence" else "Sequence"
  style(sequence,if tab then gold else keycap,if tab then ink else mint)
 end
 sequence=control("Sequence",128,"Sequence",function()
  sequenceState(if running then nil else active)
  api.sequence(running)
 end)
 sequenceState(nil)
 local perRow={8,11,7}
 local canvasWidth=0
 local function place()
  local cols=perRow[active]
  local available=math.max(canvasWidth,({840,1028,910})[active])
  local width=(available-6*(cols-1))/cols
  sheet.ScrollingEnabled=available>canvasWidth+1
  sheet.CanvasSize=U(available,90)
  for j,key in groups[active] do
   local b=buttons[key]
   b.Position=U((j-1)%cols*(width+6),math.floor((j-1)/cols)*47)
   b.Size=U(width,41)
   b.TextSize=if #b.Text>17 then 12 else 14
  end
 end
 local function paint(key)
  local b=buttons[key]
  if not b then return end
  if key==selected then style(b,gold,ink)
  elseif power[key] then style(b,rgb(73,57,43),gold)
  else style(b,keycap,white) end
 end
 local function selectTab(tab)
  active=tab
  for i,keys in groups do
   style(tabs[i],if tab==i then mint else keycap,if tab==i then ink else dim)
   for _,key in keys do buttons[key].Visible=tab==i end
  end
  sheet.CanvasPosition=V(0,0)
  place()
 end
 for i,keys in groups do
  tabs[i]=text(bar,"Tab"..i,10,52+(i-1)*31,119,27,categories[i],14,keycap,function()
   selectTab(i)
  end)
  for _,key in keys do
   local clip=clips[key]
   local label=clip.label or clip[1]
   local b=text(sheet,key,0,0,100,41,label,14,keycap,function()
    if running then sequenceState(nil) api.sequence(nil) end
    api.play(key)
   end)
   b.TextWrapped=true
   buttons[key]=b
   paint(key)
  end
 end
 local function layout()
  local size=root.AbsoluteSize
  local width,height=math.max(size.X,120),math.max(size.Y,120)
  local scale=math.clamp(math.min(width/1200,height/680),.62,1.2)
  local ww=math.max(477,math.min(1220,(width-20)/scale))
  bs.Scale=math.min(scale,(width-20)/ww)
  bar.Size=U(ww,150)
  tool.Size=U(ww-20,39)
  tool.CanvasSize=U(nextX-6,34)
  tool.ScrollingEnabled=nextX-6>ww-20
  canvasWidth=ww-151
  sheet.Size=U(canvasWidth,96)
  place()
  local tw=math.clamp((width-20)/scale,610,864)
  ts.Scale=math.max(.05,math.min(scale,(width-20)/tw))
  top.Size=U(tw,60)
  local available=math.clamp((height-20)/ts.Scale-76,100,300)
  drawer.Size=U(264,available) list.Size=U(252,available-12)
  local labelWidth=if tw<760 then 185 else 238
  title.Size=U(labelWidth,19)
  playing.Size=U(labelWidth,30)
  playing.TextSize=if tw<760 then 16 else 19
  hub.Position=U(tw-209,11)
  close.Position=U(tw-77,11)
  local x=labelWidth+30
  local span=tw-229-x
  clock.Position=U(x,6)
  phase.Position=U(x+124,6)
  phase.Size=U(span-124,23)
  phase.Visible=span>=245
  rail.Position=U(x,38)
  rail.Size=U(span,6)
  pick.Position=U(x-8,26)
  pick.Size=U(span+16,31)
 end
 selectTab(1)
 layout()
 local links={}
 local dragging=nil
 local function seek(x)
  if currentLength<=0 or rail.AbsoluteSize.X<=0 then return end
  local f=math.clamp((x-rail.AbsolutePosition.X)/rail.AbsoluteSize.X,0,1)
  api.scrub(f*currentLength)
 end
 pick.InputBegan:Connect(function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   dragging=input
   seek(input.Position.X)
  end
 end)
 links[1]=Input.InputChanged:Connect(function(input)
  if not dragging then return end
  if input==dragging or (dragging.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement) then
   seek(input.Position.X)
  end
 end)
 links[2]=Input.InputEnded:Connect(function(input)
  if input==dragging then dragging=nil end
 end)
 links[3]=root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

 local controller={}
 function controller:step(key,t,length,paused)
  if not root.Parent then return end
  currentLength=length
  local beats=config.markers and config.markers[key]
  if selected~=key then
   local previous=selected
   selected=key
   paint(previous)
   paint(key)
   playing.Text=buttons[key].Text
   for i,keys in groups do
    if table.find(keys,key) then
     if active~=i then selectTab(i) end
     break
    end
   end
   if running and active~=running then sequenceState(nil) end
   pin.Visible=beats~=nil and beats[4]~=nil
   if pin.Visible then pin.Position=UDim2.new(beats[4]/length,-1,0,-4) end
   if sheet.ScrollingEnabled then
    local button=buttons[key]
    local left=button.Position.X.Offset
    local right=left+button.Size.X.Offset
    local start=sheet.CanvasPosition.X
    if left<start or right>start+canvasWidth then sheet.CanvasPosition=V(math.max(0,right-canvasWidth),0) end
   end
  end
  local f=math.clamp(t/math.max(.001,length),0,1)
  fill.Size=UDim2.new(f,0,0,6)
  thumb.Position=UDim2.new(f,-6,0,-3)
  pause.Text=if not paused then "Pause" elseif f>=.99999 then "Replay" else "Play"
  clock.Text=string.format("%.2f / %.2f s",t,length)
  local phrase=""
  if beats then
   for j,at in beats do
    if t>=at then phrase=phases[j] or "" end
   end
  elseif running then phrase="Sequence"
  elseif mode==1 then phrase="Current  /  New" end
  phase.Text=phrase
 end
 function controller:sequenceEnded()
  sequenceState(nil)
 end
 function controller:destroy()
  dragging=nil
  for _,link in links do link:Disconnect() end
  table.clear(links)
  root:Destroy()
 end
 return controller
end

return Panel
