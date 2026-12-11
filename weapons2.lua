--[[ Destroy SCP Monsters - boosted weapons, low lag build ]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TS = game:GetService("TweenService")
local WS = game:GetService("Workspace")
local LP = Players.LocalPlayer
local V3 = Vector3.new
local C3 = Color3.fromRGB

local VER = "2.0"
local function log(m) pcall(function() print("[scpw2] " .. tostring(m)) end) end

local CFG = {
    dmgMult = 8,
    countMult = 2,
    fireDelay = 0.12,
    burstTime = 0.75,
    waveRadius = 42,
    wavePush = 230,
    waveEvery = 0.3,
}

local SABER = { "saber", "sword", "katana", "blade" }
local LAUNCH = { "triple", "launcher", "launch", "rocket", "grenade", "bomb" }
local CD_WORDS = { "cooldown", "cd", "delay", "recharge", "interval" }
local DMG_WORDS = { "damage", "power", "force", "push", "knock", "blast", "explosion", "radius", "range", "strength" }
local CNT_WORDS = { "count", "shots", "bullets", "amount", "pellets" }

local function has(name, words)
    local low = string.lower(name)
    for _, x in ipairs(words) do
        if string.find(low, x, 1, true) then return true end
    end
    return false
end

local function containers()
    local t = {}
    local bp = LP:FindFirstChild("Backpack")
    if bp then table.insert(t, bp) end
    if LP.Character then table.insert(t, LP.Character) end
    table.insert(t, game:GetService("StarterPack"))
    table.insert(t, RS)
    return t
end

local function findTool(words)
    for _, c in ipairs(containers()) do
        for _, d in ipairs(c:GetChildren()) do
            if d:IsA("Tool") and has(d.Name, words) then return d end
        end
    end
    for _, c in ipairs(containers()) do
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("Tool") and has(d.Name, words) then return d end
        end
    end
    return nil
end

local function boost(tool)
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            if has(d.Name, CD_WORDS) then
                pcall(function() d.Value = 0 end)
            elseif has(d.Name, CNT_WORDS) then
                local v = d.Value
                if type(v) == "number" and v > 0 and v < 60 then
                    pcall(function() d.Value = math.min(v * CFG.countMult, 12) end)
                end
            elseif has(d.Name, DMG_WORDS) then
                local v = d.Value
                if type(v) == "number" and v > 0 then
                    pcall(function() d.Value = v * CFG.dmgMult end)
                end
            end
        end
    end
    for k, v in pairs(tool:GetAttributes()) do
        if type(v) == "number" then
            if has(k, CD_WORDS) then
                pcall(function() tool:SetAttribute(k, 0) end)
            elseif has(k, DMG_WORDS) and v > 0 then
                pcall(function() tool:SetAttribute(k, v * CFG.dmgMult) end)
            end
        end
    end
end

-- cheap monster lookup: a box overlap, not a full workspace walk
local function nearbyMonsters(pos, radius)
    local found = {}
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    if LP.Character then params.FilterDescendantsInstances = { LP.Character } end
    local ok, parts = pcall(function()
        return WS:GetPartBoundsInBox(
            CFrame.new(pos),
            V3(radius * 2, radius * 1.6, radius * 2),
            params
        )
    end)
    if not ok or not parts then return found end
    local seen = {}
    for _, part in ipairs(parts) do
        local model = part:FindFirstAncestorOfClass("Model")
        if model and model ~= LP.Character and not seen[model] then
            local hum = model:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                seen[model] = true
                table.insert(found, model)
            end
        end
    end
    return found
end

local lastWave = 0
local function shockwave(pos)
    local now = os.clock()
    if now - lastWave < CFG.waveEvery then return end
    lastWave = now

    local ring = Instance.new("Part")
    ring.Shape = Enum.PartType.Cylinder
    ring.Size = V3(1, 6, 6)
    ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
    ring.Anchored = true
    ring.CanCollide = false
    ring.Material = Enum.Material.Neon
    ring.Color = C3(120, 220, 255)
    ring.Transparency = 0.2
    ring.Parent = WS
    TS:Create(ring, TweenInfo.new(0.5), {
        Size = V3(1, CFG.waveRadius * 2, CFG.waveRadius * 2),
        Transparency = 1,
    }):Play()
    task.delay(0.6, function() pcall(function() ring:Destroy() end) end)

    for _, model in ipairs(nearbyMonsters(pos, CFG.waveRadius)) do
        local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
        if hrp then
            local delta = hrp.Position - pos
            if delta.Magnitude > 0.1 then
                local b = Instance.new("BodyVelocity")
                b.MaxForce = V3(1e6, 1e6, 1e6)
                b.Velocity = delta.Unit * CFG.wavePush + V3(0, 45, 0)
                b.Parent = hrp
                task.delay(0.4, function() pcall(function() b:Destroy() end) end)
            end
        end
    end
end

-- one burst at a time, extra taps are ignored instead of stacking
local bursting = false
local function burst(tool, isSaber)
    if bursting then return end
    bursting = true
    task.spawn(function()
        local remote = nil
        for _, d in ipairs(tool:GetDescendants()) do
            if d:IsA("RemoteEvent") then remote = d break end
        end
        local stopAt = os.clock() + CFG.burstTime
        while os.clock() < stopAt do
            local char = LP.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not root then break end
            if remote then pcall(function() remote:FireServer() end) end
            if isSaber then
                shockwave(root.Position + root.CFrame.LookVector * 5)
            end
            task.wait(CFG.fireDelay)
        end
        task.wait(0.05)
        bursting = false
    end)
end

local function equip(tool)
    local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
    if hum and tool then pcall(function() hum:EquipTool(tool) end) end
end

local function makeCopy(tool, isSaber)
    local existing = LP:FindFirstChild("Backpack") and LP.Backpack:FindFirstChild("★ " .. (isSaber and "Saber" or "Launcher"))
    if existing then return existing, false end
    local clone = tool:Clone()
    clone.Name = "★ " .. (isSaber and "Saber" or "Launcher")
    boost(clone)
    clone.Parent = LP:FindFirstChild("Backpack")
    clone.Activated:Connect(function() burst(clone, isSaber) end)
    return clone, true
end

-- ui
local gui = Instance.new("ScreenGui")
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
gui.ResetOnSpawn = false
local box = Instance.new("Frame")
box.Size = UDim2.new(0, 196, 0, 190)
box.Position = UDim2.new(0, 16, 0, 100)
box.BackgroundColor3 = C3(14, 15, 20)
box.BackgroundTransparency = 0.05
box.BorderSizePixel = 0
box.Active = true
box.Parent = gui
local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(0, 12)
bc.Parent = box
local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 22)
title.Position = UDim2.new(0, 10, 0, 4)
title.BackgroundTransparency = 1
title.Text = "SCP kit low lag"
title.TextColor3 = C3(232, 236, 242)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Parent = box
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 40)
status.Position = UDim2.new(0, 10, 0, 26)
status.BackgroundTransparency = 1
status.Text = " claim a weapon first"
status.TextColor3 = C3(150, 156, 166)
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.Font = Enum.Font.Code
status.TextSize = 10
status.Parent = box
local function say(t, col)
    pcall(function()
        status.Text = " " .. tostring(t)
        status.TextColor3 = col or C3(150, 156, 166)
    end)
end
local function btn(txt, y, col, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 28)
    b.Position = UDim2.new(0, 10, 0, y)
    b.BackgroundColor3 = col
    b.BorderSizePixel = 0
    b.Text = txt
    b.TextColor3 = C3(255, 255, 255)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.Parent = box
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 8)
    c.Parent = b
    b.MouseButton1Click:Connect(function() pcall(fn) end)
    return b
end
btn("copy SABER", 70, C3(40, 90, 150), function()
    local t = findTool(SABER)
    if not t then say("no saber. claim one", C3(255, 170, 120)) return end
    local c, fresh = makeCopy(t, true)
    if c then
        equip(c)
        say(fresh and "saber copied. tap once, wait" or "saber already copied", C3(140, 230, 255))
    end
end)
btn("copy LAUNCHER", 102, C3(150, 90, 40), function()
    local t = findTool(LAUNCH)
    if not t then say("no launcher. claim one", C3(255, 170, 120)) return end
    local c, fresh = makeCopy(t, false)
    if c then
        equip(c)
        say(fresh and "launcher copied. tap once, wait" or "launcher already copied", C3(255, 200, 140))
    end
end)
btn("boost my held tool", 134, C3(40, 120, 80), function()
    local char = LP.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not tool then say("hold the weapon first", C3(255, 170, 120)) return end
    boost(tool)
    local isSaber = has(tool.Name, SABER)
    tool.Activated:Connect(function() burst(tool, isSaber) end)
    say("boosted in place", C3(140, 255, 170))
end)
local function drag(frame)
    local held, sp, si = false, nil, nil
    frame.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            held, sp, si = true, frame.Position, i.Position
        end
    end)
    game:GetService("UserInputService").InputChanged:Connect(function(i)
        if not held then return end
        if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
            local d = i.Position - si
            frame.Position = UDim2.new(0, sp.X.Offset + d.X, 0, sp.Y.Offset + d.Y)
        end
    end)
    game:GetService("UserInputService").InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            held = false
        end
    end)
end
drag(box)
say("ready v" .. VER, C3(140, 255, 170))
log("loaded")
