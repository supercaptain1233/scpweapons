--[[ Destroy SCP Monsters - copy without claiming ]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local TS = game:GetService("TweenService")
local LP = Players.LocalPlayer
local V3 = Vector3.new
local C3 = Color3.fromRGB

local VER = "3.0"
local function log(m) pcall(function() print("[scpw3] " .. tostring(m)) end) end

local CFG = {
    dmgMult = 8,
    countMult = 2,
    fireDelay = 0.12,
    burstTime = 0.75,
    waveRadius = 42,
    wavePush = 230,
    waveEvery = 0.3,
}

local SABER = { "saber", "sword", "katana", "blade", "shock" }
local LAUNCH = { "triple", "launcher", "launch", "rocket", "grenade", "bomb", "rpg" }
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

local function roots()
    local t = {}
    local bp = LP:FindFirstChild("Backpack")
    if bp then table.insert(t, bp) end
    if LP.Character then table.insert(t, LP.Character) end
    table.insert(t, game:GetService("StarterPack"))
    table.insert(t, RS)
    table.insert(t, WS)
    return t
end

-- every tool in the game, wherever it lives
local function scanTools()
    local found = {}
    local seen = {}
    for _, root in ipairs(roots()) do
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("Tool") and not seen[d.Name] then
                seen[d.Name] = true
                table.insert(found, d)
            end
        end
    end
    return found
end

local function fireClaim()
    local names = {
        "claim", "buy", "purchase", "unlock", "give", "getweapon",
        "claimweapon", "weaponclaim", "redeem", "spin",
    }
    local fired = 0
    for _, root in ipairs({ RS, WS }) do
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                local low = string.lower(d.Name)
                for _, n in ipairs(names) do
                    if string.find(low, n, 1, true) then
                        for i = 1, 8 do
                            pcall(function()
                                if d:IsA("RemoteEvent") then
                                    d:FireServer(i)
                                else
                                    d:InvokeServer(i)
                                end
                            end)
                        end
                        pcall(function()
                            if d:IsA("RemoteEvent") then
                                d:FireServer()
                            else
                                d:InvokeServer()
                            end
                        end)
                        fired = fired + 1
                        break
                    end
                end
            end
        end
    end
    return fired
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

local function nearbyMonsters(pos, radius)
    local found = {}
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    if LP.Character then params.FilterDescendantsInstances = { LP.Character } end
    local ok, parts = pcall(function()
        return WS:GetPartBoundsInBox(CFrame.new(pos), V3(radius * 2, radius * 1.6, radius * 2), params)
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
            if isSaber then shockwave(root.Position + root.CFrame.LookVector * 5) end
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

local function copyTool(tool)
    local bp = LP:FindFirstChild("Backpack")
    if not bp then return nil end
    local isSaber = has(tool.Name, SABER)
    local clone = tool:Clone()
    clone.Name = "★ " .. tool.Name
    boost(clone)
    clone.Parent = bp
    clone.Activated:Connect(function() burst(clone, isSaber) end)
    return clone, isSaber
end

-- ui
local gui = Instance.new("ScreenGui")
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
gui.ResetOnSpawn = false
local box = Instance.new("Frame")
box.Size = UDim2.new(0, 210, 0, 300)
box.Position = UDim2.new(0, 16, 0, 90)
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
title.Text = "SCP kit - no claim"
title.TextColor3 = C3(232, 236, 242)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.Parent = box
local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 30)
status.Position = UDim2.new(0, 10, 0, 26)
status.BackgroundTransparency = 1
status.Text = " scanning game..."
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
local function btn(txt, y, h, col, fn)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, h)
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
btn("GRAB CLAIMED WEAPONS NOW", 60, 28, C3(150, 90, 40), function()
    local n = fireClaim()
    say("fired " .. n .. " claim remotes", C3(255, 200, 140))
    task.delay(1.5, function() pcall(function() refresh() end) end)
end)
local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(1, -20, 0, 132)
listFrame.Position = UDim2.new(0, 10, 0, 94)
listFrame.BackgroundColor3 = C3(8, 9, 12)
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 3
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.Parent = box
local lc = Instance.new("UICorner")
lc.CornerRadius = UDim.new(0, 8)
lc.Parent = listFrame
local llist = Instance.new("UIListLayout")
llist.Padding = UDim.new(0, 2)
llist.Parent = listFrame
local lpad = Instance.new("UIPadding")
lpad.PaddingTop = UDim.new(0, 4)
lpad.PaddingLeft = UDim.new(0, 4)
lpad.PaddingRight = UDim.new(0, 4)
lpad.Parent = listFrame

local found = {}
local function refresh()
    for _, c in ipairs(listFrame:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    found = scanTools()
    if #found == 0 then
        say("no tools found yet", C3(255, 170, 120))
        return
    end
    say(#found .. " tools found. tap to copy", C3(140, 255, 170))
    for i, t in ipairs(found) do
        if i > 40 then break end
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, -8, 0, 22)
        b.BackgroundColor3 = has(t.Name, SABER) and C3(30, 60, 100) or C3(24, 26, 32)
        b.BorderSizePixel = 0
        b.Text = "  " .. t.Name
        b.TextColor3 = C3(226, 232, 240)
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.Font = Enum.Font.Gotham
        b.TextSize = 10
        b.LayoutOrder = i
        b.Parent = listFrame
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = b
        b.MouseButton1Click:Connect(function()
            pcall(function()
                local clone, isSaber = copyTool(t)
                if clone then
                    equip(clone)
                    say("copied " .. t.Name, C3(140, 230, 255))
                    if isSaber then say("saber ready. tap once, let burst end", C3(140, 230, 255)) end
                else
                    say("no backpack", C3(255, 140, 130))
                end
            end)
        end)
    end
end
btn("rescan", 232, 24, C3(40, 70, 110), refresh)
btn("boost my held tool", 260, 24, C3(40, 120, 80), function()
    local char = LP.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not tool then say("hold a weapon first", C3(255, 170, 120)) return end
    boost(tool)
    tool.Activated:Connect(function() burst(tool, has(tool.Name, SABER)) end)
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
task.spawn(function()
    task.wait(0.5)
    pcall(refresh)
end)
log("loaded v" .. VER)
