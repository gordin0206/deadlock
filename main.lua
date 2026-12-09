local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")

local function runServer()
    if not RunService:IsStudio() then
        return
    end

    local remote = Instance.new("RemoteEvent")
    remote.Name = "PantherGod"
    remote.Parent = ReplicatedStorage

    local GOD_HEALTH = 1e9
    local godPlayers = {}
    local savedMax = {}
    local stateLocked = {}

    local function getHumanoid(player)
        local character = player.Character
        return character and character:FindFirstChildOfClass("Humanoid"), character
    end

    local function protect(player)
        local humanoid, character = getHumanoid(player)
        if not humanoid or not character then
            return
        end

        if savedMax[humanoid] == nil and humanoid.MaxHealth ~= GOD_HEALTH then
            savedMax[humanoid] = humanoid.MaxHealth
        end

        if humanoid.MaxHealth ~= GOD_HEALTH then
            humanoid.MaxHealth = GOD_HEALTH
        end
        if humanoid.Health < GOD_HEALTH then
            humanoid.Health = GOD_HEALTH
        end

        if not stateLocked[humanoid] then
            stateLocked[humanoid] = true
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
        end

        if not character:FindFirstChildOfClass("ForceField") then
            local forceField = Instance.new("ForceField")
            forceField.Visible = false
            forceField.Parent = character
        end
    end

    local function release(player)
        local humanoid, character = getHumanoid(player)
        if humanoid then
            humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
            stateLocked[humanoid] = nil
            local maxHealth = savedMax[humanoid] or 100
            humanoid.MaxHealth = maxHealth
            humanoid.Health = maxHealth
            savedMax[humanoid] = nil
        end
        if character then
            for _, child in ipairs(character:GetChildren()) do
                if child:IsA("ForceField") then
                    child:Destroy()
                end
            end
        end
    end

    remote.OnServerEvent:Connect(function(player, value)
        if typeof(value) ~= "boolean" then
            return
        end
        godPlayers[player] = value or nil
        if value then
            protect(player)
        else
            release(player)
        end
    end)

    RunService.Heartbeat:Connect(function()
        for player in pairs(godPlayers) do
            protect(player)
        end
    end)

    local invisRemote = Instance.new("RemoteEvent")
    invisRemote.Name = "PantherInvis"
    invisRemote.Parent = ReplicatedStorage

    local invisPlayers = {}
    local invisSaved = {}
    local nameSaved = {}

    local function hideCharacter(player)
        local character = player.Character
        if not character then
            return
        end

        local saved = invisSaved[player]
        if not saved then
            saved = {}
            invisSaved[player] = saved
        end

        for _, d in ipairs(character:GetDescendants()) do
            if (d:IsA("BasePart") or d:IsA("Decal")) and d.Name ~= "HumanoidRootPart" then
                if saved[d] == nil then
                    saved[d] = d.Transparency
                end
                d.Transparency = 1
            end
        end

        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            if nameSaved[player] == nil then
                nameSaved[player] = humanoid.DisplayDistanceType
            end
            humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        end
    end

    local function showCharacter(player)
        local saved = invisSaved[player]
        if saved then
            for inst, value in pairs(saved) do
                if inst.Parent then
                    inst.Transparency = value
                end
            end
        end
        invisSaved[player] = nil

        local humanoid = getHumanoid(player)
        if humanoid and nameSaved[player] ~= nil then
            humanoid.DisplayDistanceType = nameSaved[player]
        end
        nameSaved[player] = nil
    end

    invisRemote.OnServerEvent:Connect(function(player, value)
        if typeof(value) ~= "boolean" then
            return
        end
        invisPlayers[player] = value or nil
        if value then
            hideCharacter(player)
        else
            showCharacter(player)
        end
    end)

    task.spawn(function()
        while true do
            for player in pairs(invisPlayers) do
                hideCharacter(player)
            end
            task.wait(0.25)
        end
    end)

    local wallRemote = Instance.new("RemoteEvent")
    wallRemote.Name = "PantherWall"
    wallRemote.Parent = ReplicatedStorage

    pcall(function() PhysicsService:RegisterCollisionGroup("PantherWorld") end)
    pcall(function() PhysicsService:RegisterCollisionGroup("PantherProj") end)
    pcall(function()
        PhysicsService:CollisionGroupSetCollidable("PantherWorld", "PantherProj", false)
    end)

    local wallPlayers = {}
    local wallActive = false
    local wallSaved = {}
    local wallConnection

    local function isCharacterPart(part)
        local model = part:FindFirstAncestorOfClass("Model")
        while model do
            if model:FindFirstChildOfClass("Humanoid") then
                return true
            end
            local parent = model.Parent
            model = parent and parent:FindFirstAncestorOfClass("Model")
        end
        return false
    end

    local function applyWall(part, fromScan)
        if not part:IsA("BasePart") or wallSaved[part] or isCharacterPart(part) then
            return
        end

        if part.Anchored then
            wallSaved[part] = {
                CanQuery = part.CanQuery,
                CanTouch = part.CanTouch,
                CollisionGroup = part.CollisionGroup,
            }
            part.CanQuery = false
            part.CanTouch = false
            part.CollisionGroup = "PantherWorld"
        elseif not fromScan then
            wallSaved[part] = { CollisionGroup = part.CollisionGroup }
            part.CollisionGroup = "PantherProj"
        end
    end

    local function setWall(enabled)
        if enabled == wallActive then
            return
        end
        wallActive = enabled

        if enabled then
            for _, d in ipairs(Workspace:GetDescendants()) do
                applyWall(d, true)
            end
            wallConnection = Workspace.DescendantAdded:Connect(function(d)
                applyWall(d, false)
            end)
        else
            if wallConnection then
                wallConnection:Disconnect()
                wallConnection = nil
            end
            for part, props in pairs(wallSaved) do
                if part.Parent then
                    for name, value in pairs(props) do
                        part[name] = value
                    end
                end
            end
            wallSaved = {}
        end
    end

    wallRemote.OnServerEvent:Connect(function(player, value)
        if typeof(value) ~= "boolean" then
            return
        end
        wallPlayers[player] = value or nil
        setWall(next(wallPlayers) ~= nil)
    end)

    Players.PlayerRemoving:Connect(function(player)
        godPlayers[player] = nil
        invisPlayers[player] = nil
        invisSaved[player] = nil
        nameSaved[player] = nil
        wallPlayers[player] = nil
        setWall(next(wallPlayers) ~= nil)
    end)
end

if RunService:IsServer() then
    runServer()
    return
end

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local LOGO_ID = ""
local DISCORD_URL = "https://discord.gg/cNKrWQdbs"
local DISCORD_TEXT = "discord.gg/cNKrWQdbs"
local THICKNESS = 1.5
local RAINBOW_SPEED = 0.3
local RAINBOW_OFFSET = 0.07

local TEXT_COLOR = Color3.fromRGB(235, 235, 235)
local MUTED_COLOR = Color3.fromRGB(140, 140, 140)
local ROW_COLOR = Color3.fromRGB(26, 26, 26)
local OFF_COLOR = Color3.fromRGB(58, 58, 58)
local DEFAULT_ACCENT = Color3.fromRGB(255, 255, 255)

local PALETTE = {
    { color = nil },
    { color = Color3.fromRGB(255, 255, 255) },
    { color = Color3.fromRGB(150, 150, 150) },
    { color = Color3.fromRGB(255, 40, 40) },
    { color = Color3.fromRGB(255, 140, 30) },
    { color = Color3.fromRGB(255, 230, 40) },
    { color = Color3.fromRGB(60, 255, 90) },
    { color = Color3.fromRGB(40, 230, 255) },
    { color = Color3.fromRGB(60, 110, 255) },
    { color = Color3.fromRGB(170, 70, 255) },
    { color = Color3.fromRGB(255, 80, 200) },
}

local State = {
    Aimbot = false,
    ShowFov = true,
    AimHead = true,
    Fov = 120,
    Smooth = 30,
    ESP = false,
    Line = false,
    Box = false,
    Skeleton = false,
    NPCs = true,
    God = false,
    NoWall = false,
    Invis = false,
    Range = 500,
    ESPColor = "rainbow",
    UIColor = DEFAULT_ACCENT,
}

local Friends = {}

for _, name in ipairs({ "PantherOverlay", "PantherPanel" }) do
    local old = PlayerGui:FindFirstChild(name)
    if old then
        old:Destroy()
    end
end
pcall(function()
    RunService:UnbindFromRenderStep("PantherAimbot")
end)

local running = true
local connections = {}
local accents = {}
local toggleViews = {}
local orderCounter = 0

local function bind(signal, fn)
    local connection = signal:Connect(fn)
    table.insert(connections, connection)
    return connection
end

local function nextOrder()
    orderCounter += 1
    return orderCounter
end

local function resolveColor(mode, offset)
    if mode == "rainbow" then
        return Color3.fromHSV((tick() * RAINBOW_SPEED + (offset or 0)) % 1, 1, 1)
    end
    return mode
end

local function contrastColor(color)
    local lum = color.R * 0.299 + color.G * 0.587 + color.B * 0.114
    return lum > 0.6 and Color3.fromRGB(10, 10, 10) or Color3.new(1, 1, 1)
end

local function accent(instance, property)
    table.insert(accents, { instance, property })
end

local function make(class, props, parent)
    local instance = Instance.new(class)
    for key, value in pairs(props) do
        instance[key] = value
    end
    instance.Parent = parent
    return instance
end

local function corner(instance, radius)
    return make("UICorner", { CornerRadius = UDim.new(0, radius) }, instance)
end

local LOGO_W = 96
local LOGO_H = 53

local LOGO_PALETTE = {
    Color3.fromRGB(255, 255, 255),
    Color3.fromRGB(225, 225, 225),
    Color3.fromRGB(195, 195, 195),
    Color3.fromRGB(165, 165, 165),
    Color3.fromRGB(130, 130, 130),
    Color3.fromRGB(90, 90, 90),
    Color3.fromRGB(50, 50, 50),
    Color3.fromRGB(0, 0, 0),
}

local LOGO_DATA = [=[
0.3.33.1.0 1.4.35.1.0 2.4.12.1.0 2.22.19.1.0 2.69.1.2.0 3.5.11.1.0 3.26.1.1.1 3.27.15.1.0 3.58.1.8.0 3.70.1.3.0
4.5.9.1.0 4.18.1.1.3 4.29.14.1.0 4.57.1.7.0 4.59.1.8.0 4.71.1.17.0 4.85.1.13.1 4.86.4.2.0 4.90.1.19.1 5.5.5.1.0
5.32.12.1.0 5.56.1.8.0 5.72.1.11.0 6.5.4.1.0 6.34.10.1.0 6.44.1.1.1 6.60.1.8.0 6.70.1.1.1 6.73.1.10.0 6.86.1.11.0
6.87.2.5.1 6.89.1.14.0 7.5.2.1.0 7.10.2.1.1 7.36.9.1.0 7.55.1.7.0 7.70.1.3.0 7.74.1.10.0 8.5.1.6.0 8.6.1.2.1
8.8.2.1.0 8.10.1.1.1 8.37.6.1.0 8.43.1.12.1 8.44.1.1.0 8.45.1.2.1 8.54.1.1.1 8.61.1.7.0 8.75.1.8.0 9.7.2.1.0
9.9.1.1.1 9.38.2.1.0 9.40.3.1.1 9.44.1.11.1 9.54.1.7.0 9.62.1.1.1 9.76.1.5.0 9.77.1.1.1 10.6.2.1.0 10.8.1.1.1
10.17.1.2.5 10.21.1.1.2 10.31.1.1.1 10.32.1.2.0 10.39.2.1.0 10.41.2.5.1 10.45.1.1.0 10.46.1.2.1 10.53.1.7.0 10.62.1.7.0
10.70.1.5.1 10.77.2.5.0 11.6.1.1.0 11.7.1.1.1 11.15.1.1.4 11.16.1.1.5 11.20.2.1.1 11.33.2.2.0 11.40.1.2.0 11.45.1.8.1
11.57.1.1.2 11.58.1.1.5 11.63.1.4.0 11.79.1.6.0 11.87.2.6.0 12.6.1.1.1 12.13.1.1.3 12.20.1.2.1 12.35.1.1.1 12.46.1.6.2
12.52.1.5.0 12.57.1.1.6 12.58.1.4.7 12.59.1.1.2 12.80.1.6.0 13.11.1.1.1 13.40.1.1.1 13.51.1.1.1 13.56.1.1.3 13.57.1.3.7
13.59.1.1.6 13.64.1.3.0 13.81.1.6.0 14.5.1.1.1 14.20.1.1.2 14.51.1.2.0 14.55.1.1.1 14.56.1.2.7 14.59.1.2.7 14.60.1.1.3
14.65.1.1.1 14.76.1.1.1 14.82.1.2.0 15.42.1.2.1 15.50.1.2.0 15.55.1.1.5 15.60.1.1.7 15.61.1.1.1 15.63.1.4.1 15.65.1.2.0
15.70.1.2.0 15.78.1.1.0 15.83.1.2.0 16.49.1.1.1 16.51.1.6.1 16.54.1.1.2 16.55.1.1.6 16.56.2.1.5 16.58.3.1.6 16.61.1.1.3
16.64.1.6.1 16.66.1.1.1 16.72.2.8.1 16.75.1.9.1 16.82.1.2.1 16.84.1.1.0 17.49.1.2.0 17.50.1.4.1 17.52.3.2.1 17.55.6.1.0
17.61.2.2.1 17.65.1.7.1 17.66.1.1.0 17.74.1.9.1 17.83.2.2.1 17.85.1.1.0 17.86.1.6.1 17.87.1.1.0 17.88.1.8.1 18.48.1.1.1
18.55.6.1.1 18.66.2.1.1 18.82.1.1.0 18.85.1.3.1 18.87.1.6.1 19.42.1.2.1 19.45.1.1.2 19.47.1.2.1 19.48.1.1.0 19.49.1.4.1
19.52.12.1.0 19.66.1.6.1 19.67.1.1.0 19.68.1.5.1 19.82.1.1.1 19.83.1.1.0 19.84.1.1.1 20.25.6.1.1 20.41.1.3.1 20.43.2.1.2
20.48.1.4.1 20.52.1.1.1 20.63.1.1.1 20.67.1.4.1 20.83.1.1.1 20.84.1.1.0 20.89.1.6.1 21.26.6.1.1 21.40.1.2.1 21.42.1.1.2
21.43.1.1.1 21.44.1.1.2 21.46.1.1.1 21.47.1.1.0 21.50.1.1.0 21.69.1.5.1 21.71.1.1.1 21.84.1.1.1 21.85.1.1.0 22.12.1.1.2
22.27.4.1.1 22.31.1.1.0 22.32.1.9.1 22.39.1.3.1 22.42.1.2.1 22.43.1.1.2 22.45.1.1.1 22.46.1.1.0 22.47.1.2.1 22.50.1.2.1
22.85.1.1.1 23.10.1.1.1 23.11.1.1.2 23.28.1.1.1 23.29.1.2.0 23.30.2.1.1 23.38.1.5.1 23.40.2.1.2 23.45.1.2.0 23.46.1.1.1
23.49.1.1.0 23.70.1.1.1 23.90.1.1.2 24.8.2.1.1 24.30.1.2.0 24.31.1.2.1 24.33.1.1.1 24.37.1.5.1 24.40.1.1.2 24.41.1.1.1
24.42.1.1.2 24.44.1.1.1 24.46.3.1.0 24.49.1.1.1 24.67.2.1.0 24.70.1.1.0 24.71.1.1.2 24.73.1.1.1 24.90.1.1.1 25.7.2.1.1
25.19.3.3.0 25.22.2.1.1 25.29.1.1.1 25.33.1.1.0 25.34.3.5.1 25.39.1.1.2 25.40.1.1.1 25.41.1.1.2 25.67.2.1.1 25.70.2.1.1
25.75.1.1.2 25.90.1.1.2 26.6.2.1.0 26.17.2.3.0 26.22.3.1.0 26.25.2.5.1 26.30.1.6.1 26.31.1.2.0 26.33.1.5.1 26.39.1.1.1
26.40.1.1.2 27.6.1.1.0 27.7.1.1.1 27.15.2.3.0 27.22.3.4.1 27.27.2.2.1 27.39.1.1.2 27.42.10.4.0 27.53.1.5.1 27.54.2.6.0
27.56.1.1.1 27.62.4.1.0 27.68.3.2.0 27.71.6.1.1 27.77.2.1.0 27.81.2.8.0 27.83.5.1.1 27.88.2.2.0 28.5.1.2.0 28.6.1.2.1
28.14.1.2.0 28.19.1.1.0 28.20.2.3.1 28.29.1.4.1 28.31.1.3.1 28.38.1.1.2 28.41.1.3.0 28.56.1.1.0 28.62.1.6.1 28.63.3.5.0
28.71.7.2.0 28.78.1.1.1 28.80.1.2.0 28.83.5.2.0 28.90.1.2.0 28.91.1.1.1 29.13.1.2.0 29.17.3.1.1 29.27.1.2.1 29.28.1.1.2
29.40.1.2.0 29.56.1.3.1 29.68.1.8.0 29.69.1.1.1 29.70.1.5.0 29.88.1.1.0 29.89.1.1.1 29.91.1.2.0 30.4.1.1.0 30.5.1.3.1
30.12.1.2.0 30.14.4.1.1 30.18.1.4.2 30.19.1.1.1 30.28.1.1.1 30.34.1.1.1 30.39.1.1.0 30.69.1.4.0 30.71.1.8.1 30.80.1.9.1
30.83.1.1.1 30.84.4.1.5 30.88.1.1.3 30.89.1.1.0 30.90.1.1.1 30.92.1.1.1 31.4.1.3.1 31.11.1.2.1 31.13.3.1.1 31.16.2.4.2
31.19.10.1.2 31.44.4.2.0 31.83.1.2.2 31.84.5.3.7 31.89.1.1.3 31.90.1.3.0 31.91.1.3.1 31.92.1.2.0 32.10.1.2.1 32.12.1.1.2
32.13.2.12.1 32.15.1.2.2 32.53.1.5.0 32.56.1.1.0 32.89.1.1.5 33.12.1.1.1 33.44.3.1.0 33.47.1.5.1 33.54.1.6.1 33.55.1.1.0
33.56.1.5.1 33.63.1.1.0 33.64.1.6.1 33.65.1.3.0 33.83.1.1.1 33.89.1.1.3 33.92.1.2.1 34.4.1.1.2 34.9.1.1.1 34.12.1.1.0
34.15.1.11.1 34.18.1.10.1 34.44.1.1.0 34.45.1.5.1 34.46.1.1.0 34.55.1.6.1 34.57.6.1.0 34.63.1.6.1 34.69.2.5.1 34.72.1.1.0
34.73.4.1.1 34.77.1.1.0 34.83.1.2.2 34.84.1.1.7 34.85.1.1.6 34.86.2.1.4 34.88.1.1.2 34.89.1.1.0 34.90.1.1.1 34.91.1.1.0
35.8.1.1.1 35.11.2.1.1 35.16.1.8.1 35.17.1.1.2 35.44.1.10.1 35.46.1.4.1 35.57.6.2.1 35.72.4.2.1 35.76.1.2.0 35.77.1.1.1
35.81.1.4.1 35.82.1.1.0 35.84.1.1.4 35.85.4.1.0 35.89.1.1.1 35.90.1.1.0 35.91.1.1.1 36.7.1.2.1 36.10.1.2.1 36.11.1.1.0
36.12.1.9.1 36.17.1.6.1 36.65.1.9.1 36.82.2.3.1 36.84.1.1.0 36.85.4.4.1 36.89.1.1.0 36.90.1.1.1 37.11.1.10.1 37.53.1.8.1
37.62.1.1.1 37.68.1.8.1 37.84.1.1.1 38.6.1.1.1 38.9.1.1.1 38.10.1.1.0 38.47.1.5.2 38.56.1.7.2 38.62.1.6.2 38.71.1.6.2
38.89.1.1.2 39.9.1.2.0 39.10.1.9.1 39.45.2.5.2 39.54.1.6.2 39.64.1.6.2 39.69.1.6.2 39.70.1.2.1 39.80.2.1.2 39.82.1.1.1
39.83.1.6.2 39.89.1.5.1 39.90.1.1.2 40.8.1.1.1 40.55.1.4.2 40.63.1.4.2 40.80.1.2.2 40.81.1.5.1 40.82.1.3.2 40.86.3.1.1
40.90.1.5.1 41.7.1.1.1 41.8.1.1.0 41.9.1.8.1 41.70.1.4.2 41.72.4.2.1 41.76.1.1.2 41.77.2.1.1 41.87.2.1.1 41.91.1.4.1
42.7.1.2.0 42.8.1.7.1 42.17.1.1.2 42.76.2.1.1 42.78.1.2.2 42.80.1.2.1 42.88.1.1.1 42.92.1.3.1 43.6.1.1.1 43.16.1.1.2
43.17.1.1.1 43.47.1.2.1 43.72.5.1.2 43.77.1.1.1 43.82.1.2.1 43.93.1.2.1 44.6.1.2.0 44.7.1.6.1 44.13.1.2.1 44.14.1.1.2
44.16.1.1.1 44.17.1.1.2 44.45.2.1.1 44.55.1.1.1 44.62.2.1.1 44.71.6.1.1 44.77.1.1.2 44.78.1.1.1 44.94.1.2.1 45.5.1.2.0
45.12.1.2.2 45.14.1.1.1 45.15.1.1.2 46.4.1.1.1 46.6.1.4.1 46.13.1.1.2 47.4.1.3.0 47.5.1.2.1 47.11.1.1.2 48.3.1.3.0
49.2.1.1.1 49.5.1.1.0 50.2.1.2.0 50.4.1.1.1 51.1.1.1.0 52.0.1.1.1
]=]

local function createLogo(parent, size, position)
    local holder = make("Frame", {
        Size = size,
        Position = position,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)

    if LOGO_ID ~= "" then
        make("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Image = LOGO_ID,
            ScaleType = Enum.ScaleType.Fit,
        }, holder)
        return holder
    end

    local ratio = LOGO_W / LOGO_H
    local canvas = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, holder)
    make("UIAspectRatioConstraint", { AspectRatio = ratio, AspectType = Enum.AspectType.FitWithinMaxSize }, canvas)

    for y, x, w, h, c in string.gmatch(LOGO_DATA, "(%d+)%.(%d+)%.(%d+)%.(%d+)%.(%d+)") do
        make("Frame", {
            Position = UDim2.fromScale(tonumber(x) / LOGO_W, tonumber(y) / LOGO_H),
            Size = UDim2.new(tonumber(w) / LOGO_W, 1, tonumber(h) / LOGO_H, 1),
            BackgroundColor3 = LOGO_PALETTE[tonumber(c) + 1],
            BorderSizePixel = 0,
        }, canvas)
    end

    return holder
end

local DISCORD_W = 30
local DISCORD_H = 22

local DISCORD_DATA = [=[
2.6.5.1 2.19.5.1 3.5.20.1 4.4.22.3 7.3.24.1 8.3.6.1 8.11.8.1 8.21.6.1 9.3.5.1 9.12.6.4 9.22.5.1 10.2.6.2
10.22.6.2 12.2.7.1 12.21.7.1 13.1.28.3 16.2.26.1 17.2.7.1 17.21.7.1 18.3.5.1 18.22.5.1
]=]

local function createDiscordIcon(parent, size, position, color, transparency)
    local holder = make("Frame", {
        Size = size,
        Position = position,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)

    local canvas = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, holder)
    make("UIAspectRatioConstraint", {
        AspectRatio = DISCORD_W / DISCORD_H,
        AspectType = Enum.AspectType.FitWithinMaxSize,
    }, canvas)

    for y, x, w, h in string.gmatch(DISCORD_DATA, "(%d+)%.(%d+)%.(%d+)%.(%d+)") do
        make("Frame", {
            Position = UDim2.fromScale(tonumber(x) / DISCORD_W, tonumber(y) / DISCORD_H),
            Size = UDim2.new(tonumber(w) / DISCORD_W, 0, tonumber(h) / DISCORD_H, 0),
            BackgroundColor3 = color,
            BackgroundTransparency = transparency,
            BorderSizePixel = 0,
        }, canvas)
    end

    return holder
end

local overlayGui = make("ScreenGui", {
    Name = "PantherOverlay",
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    DisplayOrder = 5,
}, PlayerGui)

local panelGui = make("ScreenGui", {
    Name = "PantherPanel",
    IgnoreGuiInset = true,
    ResetOnSpawn = false,
    DisplayOrder = 10,
}, PlayerGui)

local R15_BONES = {
    { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}

local R6_BONES = {
    { "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
    { "Torso", "Left Leg" }, { "Torso", "Right Leg" },
}

local MAX_BONES = #R15_BONES
local objects = {}
local targets = {}

local function newLine()
    return make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BorderSizePixel = 0,
        Visible = false,
    }, overlayGui)
end

local function createObject()
    local obj = { tracer = newLine(), box = {}, bones = {} }
    for i = 1, 4 do
        obj.box[i] = newLine()
    end
    for i = 1, MAX_BONES do
        obj.bones[i] = newLine()
    end
    return obj
end

local function destroyObject(obj)
    obj.tracer:Destroy()
    for _, frame in ipairs(obj.box) do
        frame:Destroy()
    end
    for _, frame in ipairs(obj.bones) do
        frame:Destroy()
    end
end

local function hideObject(obj)
    obj.tracer.Visible = false
    for _, frame in ipairs(obj.box) do
        frame.Visible = false
    end
    for _, frame in ipairs(obj.bones) do
        frame.Visible = false
    end
end

local function drawLine(frame, a, b, color)
    local delta = b - a
    frame.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
    frame.Size = UDim2.fromOffset(delta.Magnitude, THICKNESS)
    frame.Rotation = math.deg(math.atan2(delta.Y, delta.X))
    frame.BackgroundColor3 = color
    frame.Visible = true
end

local function toScreen(camera, position)
    local point = camera:WorldToViewportPoint(position)
    return Vector2.new(point.X, point.Y), point.Z > 0
end

local function getRoot(model)
    return model:FindFirstChild("HumanoidRootPart")
        or model.PrimaryPart
        or model:FindFirstChild("Torso")
        or model:FindFirstChild("UpperTorso")
end

local function refreshTargets()
    local set = {}

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and not Friends[player.UserId] then
            set[player.Character] = true
        end
    end

    if State.NPCs then
        for _, descendant in ipairs(Workspace:GetDescendants()) do
            if descendant:IsA("Humanoid") then
                local model = descendant.Parent
                if model and model:IsA("Model") and not Players:GetPlayerFromCharacter(model) then
                    set[model] = true
                end
            end
        end
    end

    targets = set

    for model, obj in pairs(objects) do
        if not set[model] or not model.Parent then
            destroyObject(obj)
            objects[model] = nil
        end
    end
end

task.spawn(function()
    while running do
        refreshTargets()
        task.wait(1)
    end
end)

local main = make("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(640, 380),
    Position = UDim2.new(0.5, -320, 0.5, -190),
    BackgroundColor3 = Color3.fromRGB(6, 6, 6),
    BackgroundTransparency = 0.2,
    BorderSizePixel = 0,
    Active = true,
}, panelGui)
corner(main, 10)

local mainStroke = make("UIStroke", { Thickness = 1.5, Color = DEFAULT_ACCENT }, main)
accent(mainStroke, "Color")

local topBar = make("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundTransparency = 1,
}, main)

createLogo(topBar, UDim2.fromOffset(72, 42), UDim2.fromOffset(10, 1))

local minimizeButton = make("TextButton", {
    Size = UDim2.fromOffset(28, 28),
    Position = UDim2.new(1, -38, 0, 8),
    BackgroundColor3 = ROW_COLOR,
    BackgroundTransparency = 0.2,
    Text = "-",
    Font = Enum.Font.GothamBold,
    TextSize = 20,
    TextColor3 = DEFAULT_ACCENT,
    AutoButtonColor = true,
}, topBar)
corner(minimizeButton, 6)
accent(minimizeButton, "TextColor3")

local divider = make("Frame", {
    Size = UDim2.new(1, -20, 0, 1),
    Position = UDim2.fromOffset(10, 44),
    BackgroundColor3 = DEFAULT_ACCENT,
    BackgroundTransparency = 0.5,
    BorderSizePixel = 0,
}, main)
accent(divider, "BackgroundColor3")

local sidebar = make("Frame", {
    Size = UDim2.fromOffset(130, 316),
    Position = UDim2.fromOffset(10, 54),
    BackgroundColor3 = Color3.new(0, 0, 0),
    BackgroundTransparency = 0.45,
    BorderSizePixel = 0,
}, main)
corner(sidebar, 8)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
make("UIPadding", {
    PaddingTop = UDim.new(0, 8),
    PaddingLeft = UDim.new(0, 8),
    PaddingRight = UDim.new(0, 8),
}, sidebar)

local content = make("Frame", {
    Size = UDim2.new(1, -160, 1, -84),
    Position = UDim2.fromOffset(150, 54),
    BackgroundTransparency = 1,
}, main)

local watermark = make("Frame", {
    Size = UDim2.fromOffset(190, 16),
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -14, 1, -8),
    BackgroundTransparency = 1,
}, main)
make("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Right,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, watermark)

local watermarkIcon = createDiscordIcon(watermark, UDim2.fromOffset(17, 12), UDim2.new(), Color3.fromRGB(170, 170, 170), 0.45)
watermarkIcon.LayoutOrder = 1

make("TextLabel", {
    Size = UDim2.fromOffset(0, 16),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1,
    Text = DISCORD_TEXT,
    Font = Enum.Font.GothamMedium,
    TextSize = 12,
    TextColor3 = Color3.fromRGB(170, 170, 170),
    TextTransparency = 0.45,
    LayoutOrder = 2,
}, watermark)

local tabs = {}

local function selectTab(name)
    for tabName, tab in pairs(tabs) do
        local selected = tabName == name
        tab.page.Visible = selected
        tab.indicator.Visible = selected
        tab.button.BackgroundTransparency = selected and 0.3 or 1
        tab.button.TextColor3 = selected and TEXT_COLOR or MUTED_COLOR
    end
end

local function createTab(name, order)
    local button = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = ROW_COLOR,
        BackgroundTransparency = 1,
        Text = name,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = MUTED_COLOR,
        AutoButtonColor = false,
        LayoutOrder = order,
    }, sidebar)
    corner(button, 6)

    local indicator = make("Frame", {
        Size = UDim2.new(0, 3, 0.6, 0),
        Position = UDim2.new(0, 0, 0.2, 0),
        BackgroundColor3 = DEFAULT_ACCENT,
        BorderSizePixel = 0,
        Visible = false,
    }, button)
    accent(indicator, "BackgroundColor3")

    local page = make("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, content)
    accent(page, "ScrollBarImageColor3")
    make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    make("UIPadding", { PaddingRight = UDim.new(0, 8) }, page)

    tabs[name] = { button = button, indicator = indicator, page = page }
    button.MouseButton1Click:Connect(function()
        selectTab(name)
    end)
    return page
end

local function createRow(parent, height)
    local row = make("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = ROW_COLOR,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        LayoutOrder = nextOrder(),
    }, parent)
    corner(row, 6)
    return row
end

local function createLabel(parent, text, position, size, alignment)
    return make("TextLabel", {
        Size = size,
        Position = position,
        BackgroundTransparency = 1,
        Text = text,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        TextColor3 = TEXT_COLOR,
        TextXAlignment = alignment or Enum.TextXAlignment.Left,
    }, parent)
end

local function createHeader(parent, text)
    make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20),
        BackgroundTransparency = 1,
        Text = string.upper(text),
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = MUTED_COLOR,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(),
    }, parent)
end

local function createGroup(parent, hint)
    local hintLabel = make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18),
        BackgroundTransparency = 1,
        Text = hint,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = MUTED_COLOR,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = nextOrder(),
    }, parent)

    local group = make("CanvasGroup", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        GroupTransparency = 0.55,
        LayoutOrder = nextOrder(),
    }, parent)
    make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, group)

    local function setLocked(locked)
        hintLabel.Visible = locked
        group.GroupTransparency = locked and 0.55 or 0
    end

    return group, setLocked
end

local function createToggle(parent, text, key, onChange, requires)
    local row = createRow(parent, 36)
    createLabel(row, text, UDim2.fromOffset(12, 0), UDim2.new(1, -70, 1, 0))

    local switch = make("Frame", {
        Size = UDim2.fromOffset(40, 20),
        Position = UDim2.new(1, -52, 0.5, -10),
        BackgroundColor3 = OFF_COLOR,
        BorderSizePixel = 0,
    }, row)
    corner(switch, 10)

    local knob = make("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, switch)
    corner(knob, 7)

    table.insert(toggleViews, { key = key, switch = switch, knob = knob })

    local hit = make("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
    }, row)

    hit.MouseButton1Click:Connect(function()
        if requires and not requires() then
            return
        end
        State[key] = not State[key]
        if onChange then
            onChange(State[key])
        end
    end)
end

local function createSlider(parent, text, key, min, max, suffix, requires)
    local row = createRow(parent, 52)
    createLabel(row, text, UDim2.fromOffset(12, 4), UDim2.new(1, -90, 0, 22))
    local valueLabel = createLabel(row, "", UDim2.new(1, -82, 0, 4), UDim2.fromOffset(70, 22), Enum.TextXAlignment.Right)

    local track = make("Frame", {
        Size = UDim2.new(1, -24, 0, 6),
        Position = UDim2.new(0, 12, 0, 34),
        BackgroundColor3 = OFF_COLOR,
        BorderSizePixel = 0,
    }, row)
    corner(track, 3)

    local fill = make("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = DEFAULT_ACCENT,
        BorderSizePixel = 0,
    }, track)
    corner(fill, 3)
    accent(fill, "BackgroundColor3")

    local knob = make("Frame", {
        Size = UDim2.fromOffset(12, 12),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    }, track)
    corner(knob, 6)
    make("UIStroke", { Thickness = 1, Color = Color3.fromRGB(20, 20, 20) }, knob)

    local function apply(ratio)
        ratio = math.clamp(ratio, 0, 1)
        local value = math.floor(min + (max - min) * ratio + 0.5)
        State[key] = value
        valueLabel.Text = value .. suffix
        fill.Size = UDim2.fromScale(ratio, 1)
        knob.Position = UDim2.new(ratio, 0, 0.5, 0)
    end

    apply((State[key] - min) / (max - min))

    local hit = make("TextButton", {
        Size = UDim2.new(1, -24, 0, 22),
        Position = UDim2.fromOffset(12, 26),
        BackgroundTransparency = 1,
        Text = "",
    }, row)

    local dragging = false

    local function fromInput(input)
        apply((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X)
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            if requires and not requires() then
                return
            end
            dragging = true
            fromInput(input)
        end
    end)

    bind(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            fromInput(input)
        end
    end)

    bind(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local function createColorRow(parent, text, key, requires)
    local row = createRow(parent, 68)
    createLabel(row, text, UDim2.fromOffset(12, 4), UDim2.new(1, -24, 0, 22))

    local holder = make("Frame", {
        Size = UDim2.new(1, -24, 0, 26),
        Position = UDim2.fromOffset(12, 32),
        BackgroundTransparency = 1,
    }, row)
    make("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
    }, holder)

    local views = {}

    local function refresh()
        for _, view in ipairs(views) do
            view.stroke.Enabled = State[key] == view.value
        end
    end

    for _, entry in ipairs(PALETTE) do
        local value = entry.color or "rainbow"
        local swatch = make("TextButton", {
            Size = UDim2.fromOffset(24, 24),
            BackgroundColor3 = entry.color or Color3.new(1, 1, 1),
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
        }, holder)
        corner(swatch, 12)

        if not entry.color then
            make("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
                    ColorSequenceKeypoint.new(0.2, Color3.fromHSV(0.2, 1, 1)),
                    ColorSequenceKeypoint.new(0.4, Color3.fromHSV(0.4, 1, 1)),
                    ColorSequenceKeypoint.new(0.6, Color3.fromHSV(0.6, 1, 1)),
                    ColorSequenceKeypoint.new(0.8, Color3.fromHSV(0.8, 1, 1)),
                    ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
                }),
                Rotation = 45,
            }, swatch)
        end

        local stroke = make("UIStroke", {
            Thickness = 2,
            Color = Color3.new(1, 1, 1),
            Enabled = false,
        }, swatch)

        table.insert(views, { value = value, stroke = stroke })

        swatch.MouseButton1Click:Connect(function()
            if requires and not requires() then
                return
            end
            State[key] = value
            refresh()
        end)
    end

    refresh()
end

local function createButton(parent, text, callback)
    local button = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Color3.fromRGB(45, 45, 45),
        BackgroundTransparency = 0.3,
        BorderSizePixel = 0,
        Text = text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextColor3 = TEXT_COLOR,
        LayoutOrder = nextOrder(),
    }, parent)
    corner(button, 6)
    button.MouseButton1Click:Connect(callback)
end

local weaponPage = createTab("Weapon", 1)
local espPage = createTab("ESP", 2)
local playersPage = createTab("Players", 3)
local exploitPage = createTab("Exploit", 4)
local configPage = createTab("Config", 5)

createHeader(weaponPage, "Aimbot")
local setAimLocked
createToggle(weaponPage, "Aimbot", "Aimbot", function(value)
    if setAimLocked then
        setAimLocked(not value)
    end
end)
local aimGroup
aimGroup, setAimLocked = createGroup(weaponPage, "Ative o Aimbot para liberar as opções")

local function aimOn()
    return State.Aimbot
end

createToggle(aimGroup, "Mostrar FOV", "ShowFov", nil, aimOn)
createToggle(aimGroup, "Mirar na cabeça", "AimHead", nil, aimOn)
createSlider(aimGroup, "Tamanho do FOV", "Fov", 20, 500, " px", aimOn)
createSlider(aimGroup, "Suavização", "Smooth", 0, 95, "%", aimOn)
setAimLocked(true)

createHeader(espPage, "ESP")
local setEspLocked
createToggle(espPage, "Ativar ESP", "ESP", function(value)
    if setEspLocked then
        setEspLocked(not value)
    end
end)
local espGroup
espGroup, setEspLocked = createGroup(espPage, "Ative o ESP para liberar as opções")

local function espOn()
    return State.ESP
end

createToggle(espGroup, "ESP Line", "Line", nil, espOn)
createToggle(espGroup, "ESP Box", "Box", nil, espOn)
createToggle(espGroup, "ESP Skeleton", "Skeleton", nil, espOn)
createColorRow(espGroup, "Cor do ESP", "ESPColor", espOn)
setEspLocked(true)

createHeader(playersPage, "Players")
createSlider(playersPage, "Alcance", "Range", 50, 2000, " studs")

local selectedPlayer

local cardRow = createRow(playersPage, 78)
cardRow.Visible = false
local cardName = createLabel(cardRow, "", UDim2.fromOffset(12, 4), UDim2.new(1, -24, 0, 22))
local cardInfo = createLabel(cardRow, "", UDim2.fromOffset(12, 26), UDim2.new(1, -24, 0, 18))
cardInfo.TextSize = 12
cardInfo.TextColor3 = MUTED_COLOR

local friendButton = make("TextButton", {
    Size = UDim2.new(1, -24, 0, 26),
    Position = UDim2.fromOffset(12, 46),
    BackgroundColor3 = Color3.fromRGB(45, 45, 45),
    BackgroundTransparency = 0.3,
    BorderSizePixel = 0,
    Text = "Friend",
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = TEXT_COLOR,
}, cardRow)
corner(friendButton, 6)

local emptyLabel = make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 24),
    BackgroundTransparency = 1,
    Text = "Nenhum player por perto",
    Font = Enum.Font.Gotham,
    TextSize = 12,
    TextColor3 = MUTED_COLOR,
    TextXAlignment = Enum.TextXAlignment.Left,
    LayoutOrder = 1000,
}, playersPage)

local FRIEND_COLOR = Color3.fromRGB(80, 255, 120)
local playerRows = {}

local function getDistance(player)
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if root and myRoot then
        return (root.Position - myRoot.Position).Magnitude
    end
    return nil
end

local updatePlayers

local function createPlayerRow(player)
    local row = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = ROW_COLOR,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = true,
    }, playersPage)
    corner(row, 6)

    local nameLabel = createLabel(row, "", UDim2.fromOffset(12, 0), UDim2.new(1, -110, 1, 0))
    nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
    local distLabel = createLabel(row, "", UDim2.new(1, -98, 0, 0), UDim2.fromOffset(86, 32), Enum.TextXAlignment.Right)
    distLabel.TextColor3 = MUTED_COLOR
    distLabel.TextSize = 12

    row.MouseButton1Click:Connect(function()
        selectedPlayer = player
        cardRow.Visible = true
        updatePlayers()
    end)

    return { row = row, name = nameLabel, dist = distLabel }
end

updatePlayers = function()
    local list = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local distance = getDistance(player)
            if distance and distance <= State.Range then
                table.insert(list, { player = player, dist = distance })
            end
        end
    end
    table.sort(list, function(a, b)
        return a.dist < b.dist
    end)

    local seen = {}
    for i, entry in ipairs(list) do
        local player = entry.player
        seen[player] = true

        local view = playerRows[player]
        if not view then
            view = createPlayerRow(player)
            playerRows[player] = view
        end

        local isFriend = Friends[player.UserId] == true
        view.row.LayoutOrder = 100 + i
        view.name.Text = player.DisplayName .. (isFriend and "  [Friend]" or "")
        view.name.TextColor3 = isFriend and FRIEND_COLOR or TEXT_COLOR
        view.dist.Text = math.floor(entry.dist + 0.5) .. " studs"
    end

    for player, view in pairs(playerRows) do
        if not seen[player] then
            view.row:Destroy()
            playerRows[player] = nil
        end
    end

    emptyLabel.Visible = #list == 0

    if selectedPlayer then
        if selectedPlayer.Parent == nil then
            selectedPlayer = nil
            cardRow.Visible = false
        else
            local distance = getDistance(selectedPlayer)
            local isFriend = Friends[selectedPlayer.UserId] == true
            cardName.Text = selectedPlayer.DisplayName .. " (@" .. selectedPlayer.Name .. ")"
            cardInfo.Text = distance and (math.floor(distance + 0.5) .. " studs") or "fora de alcance"
            friendButton.Text = isFriend and "Remover Friend" or "Friend"
            friendButton.BackgroundColor3 = isFriend and Color3.fromRGB(30, 130, 60) or Color3.fromRGB(45, 45, 45)
        end
    end
end

friendButton.MouseButton1Click:Connect(function()
    if not selectedPlayer then
        return
    end
    local userId = selectedPlayer.UserId
    Friends[userId] = (not Friends[userId]) or nil
    refreshTargets()
    updatePlayers()
end)

task.spawn(function()
    while running do
        pcall(updatePlayers)
        task.wait(0.3)
    end
end)

createHeader(exploitPage, "Exploit")

local function fireExploit(remoteName, key, value)
    local remote = ReplicatedStorage:FindFirstChild(remoteName) or ReplicatedStorage:WaitForChild(remoteName, 2)
    if remote then
        remote:FireServer(value)
    else
        State[key] = false
    end
end

createToggle(exploitPage, "Godmode", "God", function(value)
    fireExploit("PantherGod", "God", value)
end)

createToggle(exploitPage, "Sem Parede", "NoWall", function(value)
    fireExploit("PantherWall", "NoWall", value)
end)

createToggle(exploitPage, "Invisível", "Invis", function(value)
    fireExploit("PantherInvis", "Invis", value)
end)

createHeader(configPage, "Interface")
createColorRow(configPage, "Cor do painel", "UIColor")
createToggle(configPage, "Incluir NPCs / Dummies", "NPCs", function()
    refreshTargets()
end)

createHeader(configPage, "Comunidade")
local discordRow = createRow(configPage, 44)
createLabel(discordRow, "Entrar no Discord", UDim2.fromOffset(12, 0), UDim2.new(1, -90, 1, 0))

local discordButton = make("TextButton", {
    Size = UDim2.fromOffset(44, 30),
    Position = UDim2.new(1, -56, 0.5, -15),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = true,
}, discordRow)
corner(discordButton, 8)
createDiscordIcon(discordButton, UDim2.new(1, -14, 1, -10), UDim2.fromOffset(7, 5), Color3.new(0, 0, 0), 0)

local linkRow = createRow(configPage, 62)
linkRow.Visible = false
local linkHint = createLabel(linkRow, "", UDim2.fromOffset(12, 4), UDim2.new(1, -24, 0, 20))
linkHint.TextSize = 12
linkHint.TextColor3 = MUTED_COLOR

local linkBox = make("TextBox", {
    Size = UDim2.new(1, -24, 0, 26),
    Position = UDim2.fromOffset(12, 28),
    BackgroundColor3 = Color3.fromRGB(14, 14, 14),
    BorderSizePixel = 0,
    Text = DISCORD_URL,
    Font = Enum.Font.Gotham,
    TextSize = 13,
    TextColor3 = TEXT_COLOR,
    ClearTextOnFocus = false,
    TextXAlignment = Enum.TextXAlignment.Left,
}, linkRow)
corner(linkBox, 6)
linkBox.FocusLost:Connect(function()
    linkBox.Text = DISCORD_URL
end)

discordButton.MouseButton1Click:Connect(function()
    local copied = false
    if typeof(setclipboard) == "function" then
        copied = pcall(setclipboard, DISCORD_URL)
    end
    local opened = pcall(function()
        GuiService:OpenBrowserWindow(DISCORD_URL)
    end)

    linkRow.Visible = true
    linkBox.Text = DISCORD_URL
    if copied then
        linkHint.Text = "Link copiado! Cole no navegador."
    elseif opened then
        linkHint.Text = "Abrindo o Discord..."
    else
        linkHint.Text = "Selecione o link abaixo, copie (Ctrl+C) e cole no navegador."
    end
end)

local function unload()
    running = false
    pcall(function()
        RunService:UnbindFromRenderStep("PantherAimbot")
    end)
    for _, connection in ipairs(connections) do
        connection:Disconnect()
    end
    overlayGui:Destroy()
    panelGui:Destroy()
end

createButton(configPage, "Descarregar painel", unload)

selectTab("Weapon")

local bubble = make("TextButton", {
    Name = "Logo",
    Size = UDim2.fromOffset(84, 60),
    BackgroundColor3 = Color3.fromRGB(6, 6, 6),
    BackgroundTransparency = 0.3,
    BorderSizePixel = 0,
    Text = "",
    Font = Enum.Font.GothamBlack,
    TextSize = 14,
    TextColor3 = DEFAULT_ACCENT,
    AutoButtonColor = false,
    Visible = false,
}, panelGui)
corner(bubble, 12)

local bubbleStroke = make("UIStroke", { Thickness = 2, Color = DEFAULT_ACCENT }, bubble)
accent(bubbleStroke, "Color")

createLogo(bubble, UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4))

local function minimize()
    bubble.Position = UDim2.fromOffset(main.AbsolutePosition.X, main.AbsolutePosition.Y)
    main.Visible = false
    bubble.Visible = true
end

local function restore()
    local camera = Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
    local x = math.clamp(bubble.AbsolutePosition.X, 0, math.max(0, viewport.X - main.AbsoluteSize.X))
    local y = math.clamp(bubble.AbsolutePosition.Y, 0, math.max(0, viewport.Y - main.AbsoluteSize.Y))
    main.Position = UDim2.fromOffset(x, y)
    bubble.Visible = false
    main.Visible = true
end

minimizeButton.MouseButton1Click:Connect(minimize)

do
    local dragging, dragStart, startPos
    topBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    bind(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
    bind(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

do
    local pressing, moved, startInput, startPos
    bubble.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            pressing = true
            moved = false
            startInput = input.Position
            startPos = bubble.Position
        end
    end)
    bind(UserInputService.InputChanged, function(input)
        if pressing and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - startInput
            if delta.Magnitude > 6 then
                moved = true
            end
            if moved then
                bubble.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + delta.X,
                    startPos.Y.Scale, startPos.Y.Offset + delta.Y
                )
            end
        end
    end)
    bind(UserInputService.InputEnded, function(input)
        if pressing and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            pressing = false
            if not moved then
                restore()
            end
        end
    end)
end

local fovCircle = make("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Size = UDim2.fromOffset(240, 240),
    Visible = false,
}, overlayGui)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, fovCircle)
local fovStroke = make("UIStroke", { Thickness = 1.5, Color = DEFAULT_ACCENT }, fovCircle)
accent(fovStroke, "Color")

local function getAimTarget(camera, center)
    local best
    local bestDistance = State.Fov

    for model in pairs(targets) do
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then
            local part = State.AimHead and model:FindFirstChild("Head") or getRoot(model)
            if part then
                local position, front = toScreen(camera, part.Position)
                if front then
                    local distance = (position - center).Magnitude
                    if distance < bestDistance then
                        best = part
                        bestDistance = distance
                    end
                end
            end
        end
    end

    return best
end

RunService:BindToRenderStep("PantherAimbot", Enum.RenderPriority.Camera.Value + 1, function()
    if not State.Aimbot then
        return
    end

    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    local target = getAimTarget(camera, camera.ViewportSize / 2)
    if target then
        local goal = CFrame.lookAt(camera.CFrame.Position, target.Position)
        local alpha = math.clamp(1 - State.Smooth / 100, 0.03, 1)
        camera.CFrame = camera.CFrame:Lerp(goal, alpha)
    end
end)

bind(RunService.RenderStepped, function()
    local camera = Workspace.CurrentCamera
    if not camera then
        return
    end

    local uiColor = resolveColor(State.UIColor)
    for _, entry in ipairs(accents) do
        entry[1][entry[2]] = uiColor
    end

    for _, view in ipairs(toggleViews) do
        local on = State[view.key]
        view.switch.BackgroundColor3 = on and uiColor or OFF_COLOR
        view.knob.BackgroundColor3 = (on and contrastColor(uiColor)) or Color3.new(1, 1, 1)
        view.knob.Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
    end

    local viewport = camera.ViewportSize
    fovCircle.Visible = State.Aimbot and State.ShowFov
    fovCircle.Size = UDim2.fromOffset(State.Fov * 2, State.Fov * 2)
    fovCircle.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)

    local drawEsp = State.ESP and (State.Line or State.Box or State.Skeleton)
    local origin = Vector2.new(viewport.X / 2, viewport.Y)
    local index = 0

    for model in pairs(targets) do
        index += 1
        local obj = objects[model]
        if not obj then
            obj = createObject()
            objects[model] = obj
        end

        hideObject(obj)

        if drawEsp then
            local humanoid = model:FindFirstChildOfClass("Humanoid")
            local root = getRoot(model)

            if root and model.Parent and humanoid and humanoid.Health > 0 then
                local color = resolveColor(State.ESPColor, index * RAINBOW_OFFSET)
                local rootPosition, rootFront = toScreen(camera, root.Position)

                if State.Line and rootFront then
                    drawLine(obj.tracer, origin, rootPosition, color)
                end

                if State.Box then
                    local topPosition, topFront = toScreen(camera, root.Position + Vector3.new(0, 2.8, 0))
                    local bottomPosition, bottomFront = toScreen(camera, root.Position - Vector3.new(0, 3.2, 0))

                    if topFront and bottomFront then
                        local height = math.abs(bottomPosition.Y - topPosition.Y)
                        local width = height * 0.55
                        local centerX = (topPosition.X + bottomPosition.X) / 2
                        local top = math.min(topPosition.Y, bottomPosition.Y)
                        local bottom = top + height

                        local topLeft = Vector2.new(centerX - width / 2, top)
                        local topRight = Vector2.new(centerX + width / 2, top)
                        local bottomRight = Vector2.new(centerX + width / 2, bottom)
                        local bottomLeft = Vector2.new(centerX - width / 2, bottom)

                        drawLine(obj.box[1], topLeft, topRight, color)
                        drawLine(obj.box[2], topRight, bottomRight, color)
                        drawLine(obj.box[3], bottomRight, bottomLeft, color)
                        drawLine(obj.box[4], bottomLeft, topLeft, color)
                    end
                end

                if State.Skeleton then
                    local bones = humanoid.RigType == Enum.HumanoidRigType.R15 and R15_BONES or R6_BONES

                    for i, pair in ipairs(bones) do
                        local partA = model:FindFirstChild(pair[1])
                        local partB = model:FindFirstChild(pair[2])

                        if partA and partB then
                            local a, aFront = toScreen(camera, partA.Position)
                            local b, bFront = toScreen(camera, partB.Position)
                            if aFront and bFront then
                                drawLine(obj.bones[i], a, b, color)
                            end
                        end
                    end
                end
            end
        end
    end
end)
