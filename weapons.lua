--[[ Destroy SCP Monsters - boosted weapon copies ]]
-- clones the real saber and triple launcher so their own scripts fire the real remotes
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TS = game:GetService("TweenService")
local WS = game:GetService("Workspace")
local LP = Players.LocalPlayer
local V3 = Vector3.new
local C3 = Color3.fromRGB

local VER = "1.0"
local ERRS = 0
local function log(m) pcall(function() print("[scpw] " .. tostring(m)) end) end
local function guard(fn)
    return function(...)
        local r = table.pack(pcall(fn, ...))
        if not r[1] then ERRS = ERRS + 1; log(r[2]) end
        return table.unpack(r, 2, r.n)
    end
end

local CFG = {
    mult = 10,          -- how much stronger copies hit
    rapidDelay = 0.07,  -- our own fire rate, the tool's cooldown is irrelevant
    burst = 1.4,        -- how long a tap keeps firing
    waveRadius = 55,
    wavePush = 260,
    waveEvery = 0.16,
}

local SABER_WORDS = { "saber", "sword", "katana", "blade", "shock" }
local LAUNCH_WORDS = { "triple", "launcher", "launch", "rocket", "grenade", "bomb", "rpg" }
local CD_WORDS = { "cooldown", "cooldown", "cd", "delay", "rate", "interval", "timer", "recharge", "wait" }
local POW_WORDS = {
    "damage", "power", "force", "push", "knock", "knockback", "range", "radius",
    "size", "scale", "blast", "explosion", "speed", "count", "shots", "bullets",
    "amount", "intensity", "strength", "impact",
}

local function nameHas(name, words)
    local low = string.lower(name)
    for _, w in ipairs(words) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end

-- containers the game keeps tools in
local function containers()
    local list = {}
    local bp = LP:FindFirstChild("Backpack")
    if bp then table.insert(list, bp) end
    if LP.Character then table.insert(list, LP.Character) end
    local sp = game:GetService("StarterPack")
    if sp then table.insert(list, sp) end
    table.insert(list, RS)
    return list
end

local function findTool(words)
    for _, c in ipairs(containers()) do
        for _, d in ipairs(c:GetChildren()) do
            if d:IsA("Tool") and nameHas(d.Name, words) then
                return d
            end
        end
    end
    -- deeper search as a last resort
    for _, c in ipairs(containers()) do
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("Tool") and nameHas(d.Name, words) then
                return d
            end
        end
    end
    return nil
end

-- kill cooldowns and inflate every power number on the clone
local function boost(clone)
    for _, d in ipairs(clone:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            if nameHas(d.Name, CD_WORDS) then
                pcall(function() d.Value = 0 end)
            elseif nameHas(d.Name, POW_WORDS) then
                local v = d.Value
                if type(v) == "number" and v > 0 then
                    pcall(function() d.Value = v * CFG.mult end)
                end
            end
        end
    end
    for k, v in pairs(clone:GetAttributes()) do
        if type(v) == "number" then
            if nameHas(k, CD_WORDS) then
                pcall(function() clone:SetAttribute(k, 0) end)
            elseif nameHas(k, POW_WORDS) and v > 0 then
                pcall(function() clone:SetAttribute(k, v * CFG.mult) end)
            end
        end
    end
    -- the tool script itself often holds the wait, so shorten any found
    for _, d in ipairs(clone:GetDescendants()) do
        if d:IsA("LocalScript") or d:IsA("Script") then
            pcall(function() d.Disabled = false end)
        end
    end
end

local function remoteOf(tool)
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("RemoteEvent") then return d end
    end
    return nil
end

local lastWave = 0
local function shockwave(pos, colour)
    local now = os.clock()
    if now - lastWave < CFG.waveEvery then return end
    lastWave = now
    local ring = Instance.new("Part")
    ring.Shape = Enum.PartType.Cylinder
    ring.Size = V3(0.8, 8, 8)
    ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
    ring.Anchored = true
    ring.CanCollide = false
    ring.Material = Enum.Material.Neon
    ring.Color = colour or C3(120, 220, 255)
    ring.Transparency = 0.15
    ring.Parent = WS
    TS:Create(ring, TweenInfo.new(0.6), {
        Size = V3(0.8, CFG.waveRadius * 2, CFG.waveRadius * 2),
        Transparency = 1,
    }):Play()
    task.delay(0.8, function() pcall(function() ring:Destroy() end) end)

    for _, m in ipairs(WS:GetDescendants()) do
        if m:IsA("Model") and m ~= LP.Character then
            local hum = m:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local hrp = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
                if hrp then
                    local delta = hrp.Position - pos
                    local dist = delta.Magnitude
                    if dist < CFG.waveRadius and dist > 0.1 then
                        local b = Instance.new("BodyVelocity")
                        b.MaxForce = V3(1e6, 1e6, 1e6)
                        b.Velocity = delta.Unit * CFG.wavePush + V3(0, 55, 0)
                        b.Parent = hrp
                        task.delay(0.45, function() pcall(function() b:Destroy() end) end)
                    end
                end
            end
        end
    end
end

local function burstFire(tool, isSaber)
    task.spawn(function()
        local remote = remoteOf(tool)
        local stop = os.clock() + CFG.burst
        while os.clock() < stop do
            local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            if not root then break end
            if remote then
                pcall(function() remote:FireServer() end)
            end
            pcall(function() tool:Activate() end)
            if isSaber then
                shockwave(root.Position + root.CFrame.LookVector * 6)
            end
            task.wait(CFG.rapidDelay)
        end
    end)
end

local function cloneBoosted(tool, isSaber, tag)
    local clone = tool:Clone()
    clone.Name = (isSaber and "Saber" or "Launcher") .. " x" .. CFG.mult .. " " .. tag
    boost(clone)
    local bp = LP:FindFirstChild("Backpack")
    if not bp then return nil end
    clone.Parent = bp
    clone.Activated:Connect(guard(function()
        burstFire(clone, isSaber)
    end))
    return clone
end

local function equip(tool)
    local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
    if hum and tool then pcall(function() hum:EquipTool(tool) end) end
end

-- ui
local gui = Instance.new("ScreenGui")
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
gui.ResetOnSpawn = false
local box = Instance.new("Frame")
box.Size = UDim2.new(0, 200, 0, 178)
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
title.Text = "SCP weapons x" .. CFG.mult
title.TextColor3 = C3(232, 236, 242)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Parent = box
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 34)
status.Position = UDim2.new(0, 10, 0, 26)
status.BackgroundTransparency = 1
status.Text = " claim a saber and a launcher first"
status.TextColor3 = C3(150, 156, 166)
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.Font = Enum.Font.Code
status.TextSize = 10
status.Parent = box
local function btn(txt, y, col, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 30)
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
    b.MouseButton1Click:Connect(guard(fn))
    return b
end
local function say(t, col)
    pcall(function()
        status.Text = " " .. tostring(t)
        status.TextColor3 = col or C3(150, 156, 166)
    end)
end
btn("copy SABER", 64, C3(40, 90, 150), function()
    local t = findTool(SABER_WORDS)
    if not t then say("no saber found. claim one first", C3(255, 170, 120)); return end
    local c = cloneBoosted(t, true, "A")
    if c then
        equip(c)
        say("saber copied, no cooldown, hold to smash", C3(140, 230, 255))
    else
        say("backpack missing", C3(255, 140, 130))
    end
end)
btn("copy LAUNCHER", 100, C3(150, 90, 40), function()
    local t = findTool(LAUNCH_WORDS)
    if not t then say("no launcher found. claim one first", C3(255, 170, 120)); return end
    local c = cloneBoosted(t, false, "B")
    if c then
        equip(c)
        say("launcher copied, triple bomb x" .. CFG.mult, C3(255, 200, 140))
    else
        say("backpack missing", C3(255, 140, 130))
    end
end)
btn("copy BOTH", 136, C3(40, 120, 80), function()
    local s = findTool(SABER_WORDS)
    local l = findTool(LAUNCH_WORDS)
    local made = 0
    if s then if cloneBoosted(s, true, "A") then made = made + 1 end end
    if l then if cloneBoosted(l, false, "B") then made = made + 1 end end
    say(made .. " copied. hold attack for the burst", made > 0 and C3(140, 255, 170) or C3(255, 170, 120))
end)
local function drag(frame)
    local held, sp, si = false, nil, nil
    frame.InputBegan:Connect(guard(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            held, sp, si = true, frame.Position, i.Position
        end
    end))
    game:GetService("UserInputService").InputChanged:Connect(guard(function(i)
        if not held then return end
        if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
            local d = i.Position - si
            frame.Position = UDim2.new(0, sp.X.Offset + d.X, 0, sp.Y.Offset + d.Y)
        end
    end))
    game:GetService("UserInputService").InputEnded:Connect(guard(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            held = false
        end
    end))
end
drag(box)
say("ready v" .. VER, C3(140, 255, 170))
log("loaded")
