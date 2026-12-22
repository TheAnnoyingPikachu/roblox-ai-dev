-- Spatial creature vocals and contact foley. All tracks respect the existing Effects bus.
-- Short cuts from the free ProSoundEffects catalogue. Related animal sounds are stylised for the fantasy species.
local F={}
local pool=setmetatable({},{__mode="k"})
local count=0
local rng=Random.new()
local bus=require(script.Parent:WaitForChild("Style")).group("Effects")
local tweens=game:GetService("TweenService")
local debris=game:GetService("Debris")
-- Each line contains footstep rate, footstep gain, attack/call, then resting call.
-- A sample specifies its id, in point, length in seconds, pitch and level.
local voices={
 lion={.79,1,{9116302511,.06,1.01,.94,.21},{9113971531,.18,1.07,1.06,.13}},
 cheetah={1.23,.78,{9113783476,.21,.99,1.09,.22},{9113783296,.05,.68,1.15,.092}},
 jackal={1.08,.81,{9113950627,.53,.78,1.22,.39},{9113955372,0,.39,1.11,.27}},
 meerkat={1.65,.44,{9118058248,.05,.4,1.19,.42},{9118058248,.08,.28,1.39,.27}},
 flamingo={1.39,.51,{9117257446,1.08,.77,1.13,.17},{9117257446,.045,.54,1.12,.12}},
 rhino={.58,1.06,{9113636194,.03,.92,.8,.38},{9113630351,.06,.68,.79,.24}},
 elephant={.49,1.12,{9114300941,.62,.99,.93,.22},{9113172728,.2,.64,.95,.096}},
 giraffe={.89,.78,{9114535371,.13,.84,1.18,.37},{9113629973,.05,.52,1.12,.21}},
 tortoise={.71,.51,{9114808824,.63,1.04,.83,.25},{9114808824,.87,.67,1.02,.105}}
}
local levels={3,6,10}
-- Warm only the species currently close enough to hear. Keep a template for each
-- short clip so the first footfall does not have to wait for an asset request.
local provider=game:GetService("ContentProvider")
local bank=Instance.new("Folder")
bank.Name="AnimalSounds" bank.Parent=game:GetService("SoundService")
local templates={}
local warmed={}
local function template(id,create)
 local list=templates[id] or {}
 templates[id]=list
 if not create then
  for _,s in list do if s.Parent==bank then return s end end
 end
 local s=Instance.new("Sound")
 s.SoundId=if type(id)=="number" then "rbxassetid://"..id else "rbxasset://sounds/"..id
 s.SoundGroup=bus s.Volume=0 s.Parent=bank
 if #list<3 then table.insert(list,s) else s:SetAttribute("Transient",true) end
 return s
end
function F.prepare(species)
 local v=voices[species]
 if not v or warmed[species] then return end
 warmed[species]=true
 local clips={template(v[3][1]),template(v[4][1])}
 if not warmed.contacts then
  warmed.contacts=true
  for _,id in {9114127217,9117940443,"action_footsteps_plastic.mp3","action_jump_land.mp3"} do
   table.insert(clips,template(id)) table.insert(clips,template(id,true))
  end
 end
 task.defer(function() pcall(provider.PreloadAsync,provider,clips) end)
end
local function tone(at,id,start,pitch,volume,life)
 if not at.Parent then return end
 local s=template(id)
 s.Volume=volume s.PlaybackSpeed=pitch s.SoundGroup=bus
 s.RollOffMode=Enum.RollOffMode.LinearSquare s.RollOffMinDistance=16 s.RollOffMaxDistance=85
 s.Parent=at s.TimePosition=start s:Play()
 local fade
 task.delay(life*.61,function()
  if s.Parent~=at then return end
  fade=tweens:Create(s,TweenInfo.new(life*.38),{Volume=0}) fade:Play()
 end)
 task.delay(life,function()
  if s.Parent~=at then return end
  if fade then fade:Cancel() end
  s:Stop()
  if s:GetAttribute("Transient") then s:Destroy() else s.Parent=bank end
 end)
end
function F.emit(model,asset,species,event,position,q)
 local cam=workspace.CurrentCamera
 if not cam or not model or count>=levels[q] or bus.Volume<=0 or typeof(position)~="Vector3" then return false end
 if (cam.CFrame.Position-position).Magnitude>math.min(85,38+q*20) then return false end
 local v=voices[species]
 if not v then return false end
 local id,rate,vol,gap,group,life,start="action_footsteps_plastic.mp3",v[1],.067*v[2],.21,"foot",.17,0
 if event=="Run" or event=="Step" then
  if species=="giraffe" or species=="rhino" or species=="elephant" then
   id=9114127217 start=.27 vol=.128*v[2] life=.24
  end
  if event=="Run" then rate*=1.11 vol*=1.24 gap=.145 life*=.87 end
 elseif event=="Splash" then id=9117940443 start=.15 rate=.8+v[1]*.2 vol=.26 gap=.29 group="water" life=.59
 elseif event=="Impact" or event=="Land" then id="action_jump_land.mp3" rate*=.89 vol=.21*v[2] gap=.22 group="hit" life=.36
 else
  local call=if event=="Idle" then v[4] else v[3]
  id,start,life,rate,vol=table.unpack(call)
  if event=="Call" then rate*=.93 end
  gap=if event=="Idle" then 3 else 1.03 group="voice"
 end
 local last=pool[model] or {} local now=os.clock()
 if now<(last[group] or 0) then return false end
 last[group]=now+gap pool[model]=last
 local at=Instance.new("Attachment") at.Name="AnimalFoley" at.Parent=workspace.Terrain at.WorldPosition=position
 count+=1 at.Destroying:Once(function() count=math.max(0,count-1) end)
 local echo=species=="meerkat" and event=="Call" and q>1
 local length=life+(if echo then .26 else 0)
 debris:AddItem(at,length+1)
 task.delay(length+.06,function() if at.Parent then at:Destroy() end end)
 tone(at,id,start,rate*rng:NextNumber(.95,1.05),vol,life)
 if echo then
  task.delay(.26,function()
   if model.Parent then tone(at,id,start,rate*.83,vol*.57,life) end
  end)
 end
 return true
end
return F
