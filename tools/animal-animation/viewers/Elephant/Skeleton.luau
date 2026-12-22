-- Client-only skeleton inspection for the Elephant comparison.
-- Call step after updating the model pivot and all Bone.Transform values.
local Skeleton = {}
Skeleton.__index = Skeleton

local gold = Color3.fromRGB(255, 173, 49)
local cyan = Color3.fromRGB(46, 216, 242)
local aqua = Color3.fromRGB(70, 247, 198)
local ivory = Color3.fromRGB(255, 247, 213)
local cylinderAxis = CFrame.Angles(0, math.pi * .5, 0)

local function marker(folder, name, shape, color, diameter)
    local p = Instance.new("Part")
    p.Name = name
    p.Shape = shape
    p.Size = Vector3.one * diameter
    p.Material = Enum.Material.Neon
    p.Color = color
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = false
    p.Parent = folder
    return p
end

local function build(self)
    local folder = Instance.new("Folder")
    folder.Name = "Elephant skeleton"
    self.folder = folder
    local byName = {}
    local function chain(color, width, path)
        local previous
        for _, name in path do
            local entry = self.named[name]
            local bone = entry and entry.bone
            if not bone then continue end
            local joint = byName[name]
            if not joint then
                joint = {
                    bone = bone, offset=entry.offset,
                    dot = marker(folder, name, Enum.PartType.Ball, ivory, width * 2.05),
                }
                byName[name] = joint
                table.insert(self.joints, joint)
            end
            if previous then
                table.insert(self.links, {
                    a = previous, b = joint, width = width,
                    line = marker(folder, "To " .. name, Enum.PartType.Cylinder, color, width),
                })
            end
            previous = joint
        end
    end

    -- Root is the floor pivot. The visible axial chain starts at the pelvis.
    chain(gold, .092, {"body", "Lumbar", "spine", "Thorax", "chest", "neck1", "Atlas", "head"})
    chain(gold, .072, {"body", "tail", "tail2", "tail3", "tail4"})
    chain(gold, .066, {"head", "Muzzle"})
    chain(cyan, .056, {"head", "Jaw"})
    chain(cyan, .056, {"EarL", "ear_l", "head","ear_r", "EarR"})
    chain(gold,.1,{"head","trunk1","TrunkA","trunk2","TrunkB","trunk3","TrunkC","trunk4","TrunkD","TrunkTip"})
    chain(aqua, .084, {"chest", "ScapulaL", "leg_fl", "lower_fl", "Wrist_fl", "foot_fl", "Toe_fl"})
    chain(aqua, .084, {"body", "leg_bl", "lower_bl", "Hock_bl", "foot_bl", "Toe_bl"})
    chain(cyan, .084, {"chest", "ScapulaR", "leg_fr", "lower_fr", "Wrist_fr", "foot_fr", "Toe_fr"})
    chain(cyan, .084, {"body", "leg_br", "lower_br", "Hock_br", "foot_br", "Toe_br"})
end

function Skeleton.new(model, stage, named)
    return setmetatable({
        model = model, stage = stage, named = named,
        joints = {}, links = {}, original = {}, active = false,
    }, Skeleton)
end

function Skeleton:step()
    if not self.active then return end
    for _, joint in self.joints do
        local pos = (joint.bone.TransformedWorldCFrame*joint.offset).Position
        joint.position = pos
        joint.dot.Position = pos
    end
    for _, link in self.links do
        local a, b = link.a.position, link.b.position
        local delta = b - a
        local length = delta.Magnitude
        local line = link.line
        if length < .009 then
            line.Transparency = 1
        else
            local up = if math.abs(delta.Y) > .99 * length then Vector3.zAxis else Vector3.yAxis
            line.Size = Vector3.new(length, link.width, link.width)
            line.CFrame = CFrame.lookAt((a + b) * .5, b, up) * cylinderAxis
            line.Transparency = 0
        end
    end
end

function Skeleton:set(enabled)
    if self.destroyed or self.active == enabled then return end
    if enabled then
        if not self.folder then build(self) end
        for _, part in self.model:GetDescendants() do
            if part:IsA("BasePart") and part.Transparency < 1 then
                self.original[part] = part.LocalTransparencyModifier
                part.LocalTransparencyModifier = math.max(.72, self.original[part])
            end
        end
        self.active = true
        self:step()
        self.folder.Parent = self.stage
    else
        self.active = false
        self.folder.Parent = nil
        for part, initial in self.original do
            if part.Parent then part.LocalTransparencyModifier = initial end
        end
        table.clear(self.original)
    end
end

function Skeleton:destroy()
    if self.destroyed then return end
    self:set(false)
    self.destroyed = true
    if self.folder then self.folder:Destroy() end
    table.clear(self.links)
    table.clear(self.joints)
    self.folder, self.model, self.stage, self.named = nil, nil, nil, nil
end

return Skeleton
