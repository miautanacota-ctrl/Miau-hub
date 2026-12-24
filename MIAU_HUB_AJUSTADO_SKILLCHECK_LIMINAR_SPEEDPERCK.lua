local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Environment = _G
if type(getgenv) == "function" then
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" then
        Environment = env
    end
end

if type(Environment.MIAU_HUB_CLEANUP) == "function" then
    pcall(Environment.MIAU_HUB_CLEANUP)
end

local Session = {
    Alive = true,
    Connections = {},
    TabConnections = {},
    CleanupCallbacks = {}
}

local function TrackConnection(connection, tabConnection)
    if connection then
        table.insert(tabConnection and Session.TabConnections or Session.Connections, connection)
    end
    return connection
end

local function DisconnectList(list)
    for i = #list, 1, -1 do
        local connection = list[i]
        if connection then
            pcall(function()
                connection:Disconnect()
            end)
        end
        list[i] = nil
    end
end

local GUI
Environment.MIAU_HUB_CLEANUP = function()
    if not Session.Alive then
        return
    end
    Session.Alive = false
    DisconnectList(Session.TabConnections)
    DisconnectList(Session.Connections)
    for _, callback in ipairs(Session.CleanupCallbacks) do
        pcall(callback)
    end
    if GUI then
        pcall(function()
            GUI:Destroy()
        end)
    end
end

for _, oldName in ipairs({"MIAU_HUB_EXECUTOR", "TGKHub", "MiauHub", "MIAU_HUB"}) do
    local oldGui = PlayerGui:FindFirstChild(oldName)
    if oldGui then
        pcall(function()
            oldGui:Destroy()
        end)
    end
end

local CAT_IMAGE = "rbxassetid://98334096713487"
local CAT_THUMB = "rbxthumb://type=Asset&id=98334096713487&w=150&h=150"
local ESP_PLAYER = true
local ESP_NPC = true
local ESP_PNG = true
local AUTO_SKILLCHECK = false
local LIMINAR = false
local GENESP = false
local SPEEDPERCK = false

local MenuOpen = false
local HubReduced = false
local CatHidden = false
local CatLastInteraction = os.clock()
local CAT_HIDE_SECONDS = 50
local KILLER_ALERT_DISTANCE = 99
local KILLER_ZONE_DISTANCE = 99

local TrackedModels = {}
local PlayerConnections = {}
local PlayerHighlights = {}
local LiminarHighlights = {}
local GeneratorEffects = {}
local GeneratorProgressState = {}
local GeneratorBrokenState = {}
local GeneratorBrokenExpiry = {}
local GeneratorRevealExpiry = 0
local CachedGenerators = {}
local CachedObstacles = {}
local KillerStunState = {}

local SkillHeartbeatConnection
local SkillInitToken = 0
local SkillTriggered = false
local SkillCurrentCheck
local WarningBillboard
local WarningCharacter
local OpenButton
local CatImage
local CatImageLoaded = false
local CatFallback
local CatCircleStroke
local SpeedStateConnection
local SpeedCharacter
local SpeedHumanoid
local BaseWalkSpeed = 10
local RecentJumpUntil = 0
local LastAppliedSpeed
local ZoneBoostExpiry = 0
local StunBoostExpiry = 0
local VaultBoostExpiry = 0
local WasNearKiller = false
local WasVaultMotion = false
local LastVaultBoost = 0

local NPC_COLOR = Color3.fromRGB(255, 145, 0)
local GEN_COLOR = Color3.fromRGB(255, 145, 0)
local BROKEN_GEN_COLOR = Color3.fromRGB(255, 65, 65)

local function GetObjectValue(object, name)
    if not object then
        return nil
    end
    local okAttribute, attributeValue = pcall(function()
        return object:GetAttribute(name)
    end)
    if okAttribute and attributeValue ~= nil then
        return attributeValue
    end
    local child = object:FindFirstChild(name, true)
    if child then
        local okValue, value = pcall(function()
            return child.Value
        end)
        if okValue then
            return value
        end
    end
    return nil
end

local function IsTrue(value)
    if type(value) == "boolean" then
        return value
    end
    if type(value) == "number" then
        return value > 0
    end
    if type(value) == "string" then
        local lower = string.lower(value)
        return lower == "true" or lower == "1" or lower == "yes"
    end
    return false
end

local function GetHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid") or nil
end

local function GetRoot(character)
    if not character then
        return nil
    end
    return character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChildWhichIsA("BasePart")
end

local function GetPlayerFromModel(model)
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character == model then
            return player
        end
    end
    return nil
end

local function IsPNG(model)
    local lowerName = string.lower(model.Name)
    return string.find(lowerName, "png", 1, true) ~= nil
        or model:GetAttribute("PNG") == true
        or CollectionService:HasTag(model, "NPCs-PNG")
end

local function GetPlayerColor(player)
    if player and player.Team then
        return player.TeamColor.Color
    end
    return Color3.fromRGB(255, 255, 255)
end

local function RemovePlayerHighlight(model)
    local highlight = PlayerHighlights[model]
    if highlight then
        pcall(function()
            highlight:Destroy()
        end)
    end
    PlayerHighlights[model] = nil
end

local function RefreshModel(model)
    if not model or not model.Parent then
        RemovePlayerHighlight(model)
        return
    end
    local humanoid = GetHumanoid(model)
    if not humanoid or humanoid.Health <= 0 then
        RemovePlayerHighlight(model)
        return
    end
    local player = GetPlayerFromModel(model)
    if player == LocalPlayer then
        RemovePlayerHighlight(model)
        return
    end
    local png = not player and IsPNG(model)
    if (player and not ESP_PLAYER) or (not player and png and not ESP_PNG) or (not player and not png and not ESP_NPC) then
        RemovePlayerHighlight(model)
        return
    end
    local highlight = PlayerHighlights[model]
    if not highlight or not highlight.Parent then
        highlight = Instance.new("Highlight")
        highlight.Name = "MiauPlayerESP"
        highlight.Adornee = model
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = model
        PlayerHighlights[model] = highlight
    end
    highlight.OutlineColor = player and GetPlayerColor(player) or NPC_COLOR
end

local function RegisterModel(model)
    if not model or not model:IsA("Model") or not GetHumanoid(model) then
        return
    end
    if model == LocalPlayer.Character then
        return
    end
    TrackedModels[model] = true
    RefreshModel(model)
end

local function RefreshAllModels()
    for model in pairs(TrackedModels) do
        if not model.Parent then
            RemovePlayerHighlight(model)
            TrackedModels[model] = nil
        else
            RefreshModel(model)
        end
    end
end

local function ClearHighlightTable(storage)
    for object, highlight in pairs(storage) do
        if highlight then
            pcall(function()
                highlight:Destroy()
            end)
        end
        storage[object] = nil
    end
end

local function FindAdornee(object)
    if not object then
        return nil
    end
    if object:IsA("BasePart") then
        return object
    end
    if object:IsA("Model") then
        return object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
    end
    return object:FindFirstChildWhichIsA("BasePart", true)
end

local function GetKillerPlayers()
    local result = {}
    for _, player in ipairs(Players:GetPlayers()) do
        local teamName = player.Team and string.lower(player.Team.Name) or ""
        if string.find(teamName, "killer", 1, true) or string.find(teamName, "assassin", 1, true) then
            table.insert(result, player)
        end
    end
    return result
end

local function GetNearestKiller()
    local localRoot = GetRoot(LocalPlayer.Character)
    if not localRoot then
        return nil, math.huge
    end
    local nearestPlayer
    local nearestDistance = math.huge
    for _, killer in ipairs(GetKillerPlayers()) do
        local killerRoot = GetRoot(killer.Character)
        if killerRoot then
            local distance = (killerRoot.Position - localRoot.Position).Magnitude
            if distance < nearestDistance then
                nearestDistance = distance
                nearestPlayer = killer
            end
        end
    end
    return nearestPlayer, nearestDistance
end

local function IsLocalPlayerChased()
    local character = LocalPlayer.Character
    local humanoid = GetHumanoid(character)
    local chaseFlags = {
        "IsChased",
        "Chased",
        "BeingChased",
        "IsBeingChased",
        "InChase",
        "IsInChase"
    }

    for _, object in ipairs({LocalPlayer, character, humanoid}) do
        if object then
            for _, flagName in ipairs(chaseFlags) do
                if IsTrue(GetObjectValue(object, flagName)) then
                    return true
                end
            end
        end
    end

    return false
end

local function IsInKillerArea()
    local _, distance = GetNearestKiller()
    return IsLocalPlayerChased() or distance <= KILLER_ZONE_DISTANCE
end

local function IsBeingChasedOrNearKiller()
    local _, distance = GetNearestKiller()
    return IsLocalPlayerChased() or distance <= KILLER_ALERT_DISTANCE
end

local function CreateKillerWarning(character)
    if WarningBillboard then
        pcall(function()
            WarningBillboard:Destroy()
        end)
        WarningBillboard = nil
    end

    WarningCharacter = character
    if not character then
        return
    end

    local adornee = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head") or GetRoot(character)
    if not adornee then
        return
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "KillerWarn"
    billboard.Size = UDim2.fromOffset(50, 50)
    billboard.StudsOffset = Vector3.new(0, 4, 0)
    billboard.AlwaysOnTop = true
    billboard.Enabled = false
    billboard.Adornee = adornee
    billboard.Parent = adornee

    local label = Instance.new("TextLabel")
    label.Name = "WarningText"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = "!"
    label.TextColor3 = Color3.fromRGB(255, 0, 0)
    label.TextStrokeTransparency = 0
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 40
    label.TextWrapped = true
    label.Parent = billboard

    WarningBillboard = billboard
end
local function UpdateKillerWarning()
    local character = LocalPlayer.Character
    if character ~= WarningCharacter or not WarningBillboard or not WarningBillboard.Parent then
        CreateKillerWarning(character)
    end
    if not WarningBillboard or not WarningBillboard.Parent then
        return
    end
    local active = IsBeingChasedOrNearKiller()
    WarningBillboard.Enabled = active
end

local function SetModelHighlight(storage, object, name, color, fillTransparency)
    if not object or not object.Parent then
        return nil
    end
    local highlight = storage[object]
    if not highlight or not highlight.Parent then
        highlight = Instance.new("Highlight")
        highlight.Name = name
        highlight.Adornee = object
        highlight.FillTransparency = fillTransparency or 0.82
        highlight.OutlineTransparency = 0.05
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = object
        storage[object] = highlight
    end
    highlight.Adornee = object
    highlight.FillColor = color
    highlight.OutlineColor = color
    return highlight
end

local function UpdateLiminar()
    if not LIMINAR or not IsBeingChasedOrNearKiller() then
        ClearHighlightTable(LiminarHighlights)
        return
    end
    local stillPresent = {}
    for _, object in ipairs(CachedObstacles) do
        if object and object.Parent then
            local lowerName = string.lower(object.Name)
            if string.find(lowerName, "window", 1, true)
                or string.find(lowerName, "pallet", 1, true) then
                stillPresent[object] = true
                SetModelHighlight(LiminarHighlights, object, "MiauLiminar", Color3.fromRGB(255, 65, 65), 0.88)
            end
        end
    end
    for object, highlight in pairs(LiminarHighlights) do
        if not stillPresent[object] or not object.Parent then
            if highlight then
                highlight:Destroy()
            end
            LiminarHighlights[object] = nil
        end
    end
end

local function GetMapGenerators()
    local result = {}
    for _, object in ipairs(Workspace:GetDescendants()) do
        if string.lower(object.Name) == "generator" and object:IsA("Model") then
            table.insert(result, object)
        end
    end
    return result
end

local function ReadGeneratorProgress(generator)
    local value = GetObjectValue(generator, "RepairProgress")
    if value == nil then
        value = GetObjectValue(generator, "Progress")
    end
    if type(value) ~= "number" then
        return nil
    end
    if value > 0 and value <= 1 then
        value = value * 100
    end
    return math.clamp(value, 0, 100)
end

local function IsGeneratorComplete(generator, progress)
    return (progress ~= nil and progress >= 100)
        or IsTrue(GetObjectValue(generator, "Completed"))
        or IsTrue(GetObjectValue(generator, "IsCompleted"))
        or IsTrue(GetObjectValue(generator, "Finished"))
end

local function IsGeneratorBroken(generator)
    return IsTrue(GetObjectValue(generator, "IsBroken"))
        or IsTrue(GetObjectValue(generator, "Broken"))
        or IsTrue(GetObjectValue(generator, "GeneratorBroken"))
end

local function IsLocalPlayerNear(object, maxDistance)
    local localRoot = GetRoot(LocalPlayer.Character)
    local objectRoot = FindAdornee(object)
    if not localRoot or not objectRoot then
        return false
    end
    return (localRoot.Position - objectRoot.Position).Magnitude <= maxDistance
end

local function RemoveGeneratorEffect(generator)
    local effect = GeneratorEffects[generator]
    if not effect then
        return
    end
    if effect.Highlight then
        pcall(function()
            effect.Highlight:Destroy()
        end)
    end
    if effect.Billboard then
        pcall(function()
            effect.Billboard:Destroy()
        end)
    end
    GeneratorEffects[generator] = nil
end

local function EnsureGeneratorEffect(generator)
    local effect = GeneratorEffects[generator]
    if effect and effect.Highlight and effect.Highlight.Parent and effect.Billboard and effect.Billboard.Parent then
        return effect
    end
    RemoveGeneratorEffect(generator)
    local adornee = FindAdornee(generator)
    if not adornee then
        return nil
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "MiauGenESP"
    highlight.Adornee = generator
    highlight.FillTransparency = 0.90
    highlight.OutlineTransparency = 0.03
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillColor = GEN_COLOR
    highlight.OutlineColor = GEN_COLOR
    highlight.Parent = generator

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "MiauGenProgress"
    billboard.Adornee = adornee
    billboard.Size = UDim2.fromOffset(124, 38)
    billboard.StudsOffset = Vector3.new(0, 3.35, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 2500
    billboard.Parent = PlayerGui

    local card = Instance.new("Frame")
    card.Name = "Card"
    card.Size = UDim2.fromScale(1, 1)
    card.BackgroundColor3 = Color3.fromRGB(19, 21, 27)
    card.BackgroundTransparency = 0.06
    card.BorderSizePixel = 0
    card.Parent = billboard
    local cardCorner = Instance.new("UICorner")
    cardCorner.CornerRadius = UDim.new(0, 8)
    cardCorner.Parent = card
    local stroke = Instance.new("UIStroke")
    stroke.Color = GEN_COLOR
    stroke.Thickness = 1.25
    stroke.Transparency = 0.12
    stroke.Parent = card

    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Position = UDim2.fromOffset(8, 3)
    title.Size = UDim2.new(1, -16, 0, 11)
    title.BackgroundTransparency = 1
    title.Text = "GERADOR"
    title.TextColor3 = Color3.fromRGB(190, 196, 205)
    title.TextSize = 8
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = card

    local label = Instance.new("TextLabel")
    label.Name = "Progress"
    label.Position = UDim2.fromOffset(8, 12)
    label.Size = UDim2.new(1, -16, 0, 17)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextStrokeTransparency = 1
    label.TextSize = 15
    label.Font = Enum.Font.GothamBold
    label.Text = "--%"
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = card

    local barBack = Instance.new("Frame")
    barBack.Name = "ProgressTrack"
    barBack.Position = UDim2.new(0, 8, 1, -6)
    barBack.Size = UDim2.new(1, -16, 0, 3)
    barBack.BackgroundColor3 = Color3.fromRGB(55, 58, 66)
    barBack.BorderSizePixel = 0
    barBack.Parent = card
    local barBackCorner = Instance.new("UICorner")
    barBackCorner.CornerRadius = UDim.new(1, 0)
    barBackCorner.Parent = barBack

    local barFill = Instance.new("Frame")
    barFill.Name = "ProgressFill"
    barFill.Size = UDim2.fromScale(0, 1)
    barFill.BackgroundColor3 = GEN_COLOR
    barFill.BorderSizePixel = 0
    barFill.Parent = barBack
    local barFillCorner = Instance.new("UICorner")
    barFillCorner.CornerRadius = UDim.new(1, 0)
    barFillCorner.Parent = barFill
    local gradient = Instance.new("UIGradient")
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 125, 0)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 190, 75))
    })
    gradient.Parent = barFill

    effect = {Highlight = highlight, Billboard = billboard, Label = label, Stroke = stroke, BarFill = barFill}
    GeneratorEffects[generator] = effect
    return effect
end

local function ClearGeneratorEffects()
    for generator in pairs(GeneratorEffects) do
        RemoveGeneratorEffect(generator)
    end
end

local function UpdateGenESP(refreshCache)
    if not GENESP then
        ClearGeneratorEffects()
        table.clear(GeneratorProgressState)
        table.clear(GeneratorBrokenState)
        table.clear(GeneratorBrokenExpiry)
        GeneratorRevealExpiry = 0
        CachedGenerators = {}
        return
    end

    if refreshCache or #CachedGenerators == 0 then
        CachedGenerators = GetMapGenerators()
    end
    local now = os.clock()
    local isSurvivor = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) == "survivors"
    local aliveSet = {}

    for _, generator in ipairs(CachedGenerators) do
        aliveSet[generator] = true
        local progress = ReadGeneratorProgress(generator)
        local previousProgress = GeneratorProgressState[generator]
        local complete = IsGeneratorComplete(generator, progress)
        local broken = IsGeneratorBroken(generator)
        local wasBroken = GeneratorBrokenState[generator]

        if progress ~= nil and previousProgress ~= nil and previousProgress < 100 and progress >= 100 then
            if isSurvivor and IsLocalPlayerNear(generator, 38) then
                GeneratorRevealExpiry = math.max(GeneratorRevealExpiry, now + 10)
            end
        end
        if progress ~= nil then
            GeneratorProgressState[generator] = progress
        end

        if broken and wasBroken ~= true and not complete then
            GeneratorBrokenExpiry[generator] = now + 8
        end
        GeneratorBrokenState[generator] = broken

        local revealActive = now < GeneratorRevealExpiry and not complete
        local brokenActive = GeneratorBrokenExpiry[generator] ~= nil
            and now < GeneratorBrokenExpiry[generator]
            and not complete

        if complete then
            RemoveGeneratorEffect(generator)
            GeneratorBrokenExpiry[generator] = nil
        elseif revealActive or brokenActive then
            local effect = EnsureGeneratorEffect(generator)
            if effect then
                local color = brokenActive and BROKEN_GEN_COLOR or GEN_COLOR
                effect.Highlight.FillColor = color
                effect.Highlight.OutlineColor = color
                effect.Stroke.Color = color
                effect.Label.Text = progress ~= nil and (tostring(math.floor(progress + 0.5)) .. "%") or "--%"
                effect.BarFill.BackgroundColor3 = color
                effect.BarFill.Size = UDim2.new(progress ~= nil and progress / 100 or 0, 0, 1, 0)
            end
        else
            RemoveGeneratorEffect(generator)
            GeneratorBrokenExpiry[generator] = nil
        end
    end

    for generator in pairs(GeneratorProgressState) do
        if not aliveSet[generator] then
            GeneratorProgressState[generator] = nil
            GeneratorBrokenState[generator] = nil
            GeneratorBrokenExpiry[generator] = nil
            RemoveGeneratorEffect(generator)
        end
    end
    for generator in pairs(GeneratorBrokenState) do
        if not aliveSet[generator] then
            GeneratorBrokenState[generator] = nil
            GeneratorBrokenExpiry[generator] = nil
            RemoveGeneratorEffect(generator)
        end
    end
end

local VirtualInputManager
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local TouchID = 8822
local ActionPath = "Survivor-mob.Controls.action.check"

local function GuiIsVisible(object)
    local current = object
    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        end
        if current:IsA("ScreenGui") and not current.Enabled then
            return false
        end
        current = current.Parent
    end
    return true
end

local function GetActionTarget()
    local current = PlayerGui
    for segment in string.gmatch(ActionPath, "[^%.]+") do
        current = current and current:FindFirstChild(segment)
    end
    return current
end

local function TriggerMobileButton()
    local button = GetActionTarget()
    if not VirtualInputManager or not button or not button:IsA("GuiObject") then
        return false
    end

    local position = button.AbsolutePosition
    local size = button.AbsoluteSize
    local inset = GuiService:GetGuiInset()
    local x = position.X + (size.X / 2) + inset.X
    local y = position.Y + (size.Y / 2) + inset.Y

    local success = pcall(function()
        VirtualInputManager:SendTouchEvent(TouchID, 0, x, y)
        task.wait(0.01)
        VirtualInputManager:SendTouchEvent(TouchID, 2, x, y)
    end)
    return success
end

local function SendSkillCheckInput()
    if TriggerMobileButton() then
        return true
    end

    if not VirtualInputManager then
        return false
    end

    local success = pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
        task.wait(0.01)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
    end)
    return success
end

local function StopSkillCheck()
    if SkillHeartbeatConnection then
        pcall(function()
            SkillHeartbeatConnection:Disconnect()
        end)
        SkillHeartbeatConnection = nil
    end
    SkillTriggered = false
    SkillCurrentCheck = nil
end

local function FindSkillCheck()
    local prompt = PlayerGui:FindFirstChild("SkillCheckPromptGui", true)
    local roots = {}
    if prompt then
        table.insert(roots, prompt)
    end
    table.insert(roots, PlayerGui)

    local fallback
    local searched = {}

    for _, searchRoot in ipairs(roots) do
        if not searched[searchRoot] then
            searched[searchRoot] = true
            for _, candidate in ipairs(searchRoot:GetDescendants()) do
                if candidate.Name == "Check" and candidate:IsA("GuiObject") then
                    local line = candidate:FindFirstChild("Line", true)
                    local goal = candidate:FindFirstChild("Goal", true)
                    if line and goal and line:IsA("GuiObject") and goal:IsA("GuiObject") then
                        if candidate.Visible and GuiIsVisible(candidate) then
                            return candidate, line, goal
                        end
                        fallback = fallback or {candidate, line, goal}
                    end
                end
            end
        end
    end

    if fallback then
        return fallback[1], fallback[2], fallback[3]
    end
    return nil, nil, nil
end

local function StartSkillCheck(check, line, goal, token)
    StopSkillCheck()
    SkillCurrentCheck = check

    SkillHeartbeatConnection = RunService.Heartbeat:Connect(function()
        if not Session.Alive or not AUTO_SKILLCHECK or token ~= SkillInitToken then
            StopSkillCheck()
            return
        end

        if not check.Parent or not line.Parent or not goal.Parent then
            StopSkillCheck()
            return
        end

        if not check.Visible or not GuiIsVisible(check) then
            SkillTriggered = false
            return
        end

        local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
        if not string.find(teamName, "survivor", 1, true) then
            SkillTriggered = false
            return
        end

        local relativeAngle = (line.Rotation - goal.Rotation) % 360
        local inPerfectZone = relativeAngle >= 101 and relativeAngle <= 115

        if inPerfectZone and not SkillTriggered then
            SkillTriggered = true
            SendSkillCheckInput()
        elseif not inPerfectZone then
            SkillTriggered = false
        end
    end)

    TrackConnection(SkillHeartbeatConnection)
end

local function InitializeSkillCheck()
    StopSkillCheck()
    SkillInitToken = SkillInitToken + 1
    local token = SkillInitToken

    if not AUTO_SKILLCHECK then
        return
    end

    task.spawn(function()
        while Session.Alive and AUTO_SKILLCHECK and token == SkillInitToken do
            local check, line, goal = FindSkillCheck()

            if check and check.Visible and GuiIsVisible(check) then
                if SkillCurrentCheck ~= check or not SkillHeartbeatConnection then
                    StartSkillCheck(check, line, goal, token)
                end
            elseif SkillHeartbeatConnection then
                StopSkillCheck()
            end

            task.wait(0.03)
        end
    end)
end
local function ReadStunState(killer)
    local character = killer and killer.Character
    local humanoid = GetHumanoid(character)
    local names = {"Immobile", "IsStunned", "Stunned", "Stun", "IsStun", "StunActive", "StunTimer", "Staggered", "IsStaggered"}
    local objects = {}
    if killer then table.insert(objects, killer) end
    if character then table.insert(objects, character) end
    if humanoid then table.insert(objects, humanoid) end
    for _, object in ipairs(objects) do
        for _, name in ipairs(names) do
            if IsTrue(GetObjectValue(object, name)) then
                return true
            end
        end
    end
    if humanoid then
        if humanoid.PlatformStand then
            return true
        end
        if humanoid.WalkSpeed <= 1 then
            return true
        end
        if humanoid:GetState() == Enum.HumanoidStateType.Physics then
            return true
        end
    end
    return false
end

local function IsNearVaultObstacle(maxDistance)
    local root = GetRoot(LocalPlayer.Character)
    if not root then
        return false
    end
    maxDistance = maxDistance or 20
    for _, object in ipairs(CachedObstacles) do
        if object and object.Parent then
            local name = string.lower(object.Name)
            local isVaultObject = string.find(name, "pallet", 1, true)
                or string.find(name, "window", 1, true)
                or string.find(name, "vault", 1, true)
            if isVaultObject then
                local part = FindAdornee(object)
                if part and (part.Position - root.Position).Magnitude <= maxDistance then
                    return true
                end
            end
        end
    end
    return false
end

local function UpdateObstacleCache()
    local result = {}
    for _, object in ipairs(Workspace:GetDescendants()) do
        local lowerName = string.lower(object.Name)
        if (string.find(lowerName, "window", 1, true)
            or string.find(lowerName, "vault", 1, true)
            or string.find(lowerName, "pallet", 1, true))
            and (object:IsA("Model") or object:IsA("BasePart")) then
            table.insert(result, object)
        end
    end
    CachedObstacles = result
end


local function TriggerVaultBoost()
    local now = os.clock()
    if now - LastVaultBoost < 0.65 then
        return
    end
    LastVaultBoost = now
    VaultBoostExpiry = now + 4
end

local function ConnectSpeedCharacter(character)
    if not character then
        SpeedCharacter = nil
        SpeedHumanoid = nil
        if SpeedStateConnection then
            pcall(function()
                SpeedStateConnection:Disconnect()
            end)
            SpeedStateConnection = nil
        end
        return
    end
    SpeedCharacter = character
    SpeedHumanoid = GetHumanoid(character)
    BaseWalkSpeed = SpeedHumanoid and SpeedHumanoid.WalkSpeed or 10
    LastAppliedSpeed = nil
    WasVaultMotion = false
    RecentJumpUntil = 0
    if not SpeedHumanoid then
        task.spawn(function()
            local humanoid = character:WaitForChild("Humanoid", 10)
            if Session.Alive and character == LocalPlayer.Character and humanoid then
                ConnectSpeedCharacter(character)
            end
        end)
        return
    end

    if SpeedStateConnection then
        pcall(function()
            SpeedStateConnection:Disconnect()
        end)
        SpeedStateConnection = nil
    end
    SpeedStateConnection = SpeedHumanoid.StateChanged:Connect(function(_, newState)
        if not SPEEDPERCK then
            return
        end
        local now = os.clock()
        if newState == Enum.HumanoidStateType.Jumping then
            RecentJumpUntil = now + 0.9
            if IsNearVaultObstacle(22) then
                TriggerVaultBoost()
            end
        elseif newState == Enum.HumanoidStateType.Climbing then
            if IsNearVaultObstacle(24) then
                TriggerVaultBoost()
            end
        elseif newState == Enum.HumanoidStateType.Freefall and now <= RecentJumpUntil then
            if IsNearVaultObstacle(22) then
                TriggerVaultBoost()
            end
        end
    end)
    TrackConnection(SpeedStateConnection)
end

local function IsCharacterVaulting()
    local character = LocalPlayer.Character
    local humanoid = GetHumanoid(character)
    local names = {"IsVaulting", "Vaulting", "Vault"}
    for _, object in ipairs({LocalPlayer, character, humanoid}) do
        if object then
            for _, name in ipairs(names) do
                if IsTrue(GetObjectValue(object, name)) then
                    return true
                end
            end
        end
    end
    return false
end

local function UpdateSpeedPerck()
    local now = os.clock()

    if not SPEEDPERCK then
        WasNearKiller = false
        WasVaultMotion = false
        ZoneBoostExpiry = 0
        StunBoostExpiry = 0
        VaultBoostExpiry = 0
        table.clear(KillerStunState)

        if SpeedHumanoid and SpeedHumanoid.Parent then
            local current = SpeedHumanoid.WalkSpeed
            if LastAppliedSpeed and math.abs(current - LastAppliedSpeed) < 0.25 then
                SpeedHumanoid.WalkSpeed = BaseWalkSpeed
            elseif current > 1 then
                BaseWalkSpeed = current
            end
        end

        LastAppliedSpeed = nil
            return
    end

    local character = LocalPlayer.Character
    if character ~= SpeedCharacter then
        ConnectSpeedCharacter(character)
    end

    local humanoid = SpeedHumanoid
    if not humanoid or not humanoid.Parent or humanoid.Health <= 0 then
        return
    end

    local nearKiller = IsInKillerArea()
    if nearKiller then
        ZoneBoostExpiry = now + 10
    end
    WasNearKiller = nearKiller

    local vaultAttribute = IsCharacterVaulting()
    local humanoidState = humanoid:GetState()
    local movingThroughObstacle = IsNearVaultObstacle(26) and (
        humanoidState == Enum.HumanoidStateType.Jumping
        or humanoidState == Enum.HumanoidStateType.Climbing
        or (humanoidState == Enum.HumanoidStateType.Freefall and now <= RecentJumpUntil)
    )
    local vaulting = vaultAttribute or movingThroughObstacle
    if vaulting and not WasVaultMotion then
        TriggerVaultBoost()
    end
    WasVaultMotion = vaulting

    for _, killer in ipairs(GetKillerPlayers()) do
        local stunned = ReadStunState(killer)
        local previous = KillerStunState[killer]
        if stunned and previous ~= true then
            StunBoostExpiry = now + 4
        end
        KillerStunState[killer] = stunned
    end

    local multiplier = 1
    if now < ZoneBoostExpiry then
        multiplier = math.max(multiplier, 1.10)
    end
    if now < VaultBoostExpiry then
        multiplier = math.max(multiplier, 1.30)
    end
    if now < StunBoostExpiry then
        multiplier = math.max(multiplier, 1.50)
    end

    local currentSpeed = humanoid.WalkSpeed
    if currentSpeed > 1 then
        if not LastAppliedSpeed then
            BaseWalkSpeed = currentSpeed
        elseif math.abs(currentSpeed - LastAppliedSpeed) > 0.2
            and math.abs(currentSpeed - BaseWalkSpeed) > 0.2 then
            BaseWalkSpeed = currentSpeed
        end
    end

    BaseWalkSpeed = math.max(1, BaseWalkSpeed)
    local desiredSpeed = BaseWalkSpeed * multiplier

    if math.abs(currentSpeed - desiredSpeed) > 0.05 then
        humanoid.WalkSpeed = desiredSpeed
    end
    LastAppliedSpeed = desiredSpeed

    local root = GetRoot(character)
    local moveDirection = humanoid.MoveDirection
    if multiplier > 1 and root and moveDirection.Magnitude > 0.05 then
        local velocity = root.AssemblyLinearVelocity
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
        local direction = moveDirection.Unit
        local forwardSpeed = horizontal:Dot(direction)
        local targetSpeed = desiredSpeed

        if forwardSpeed < targetSpeed then
            local correction = math.min(targetSpeed - forwardSpeed, math.max(0.5, targetSpeed * 0.18))
            local corrected = horizontal + direction * correction
            root.AssemblyLinearVelocity = Vector3.new(corrected.X, velocity.Y, corrected.Z)
        end
    end
end
UpdateObstacleCache()

table.insert(Session.CleanupCallbacks, function()
    StopSkillCheck()
    ClearHighlightTable(PlayerHighlights)
    ClearHighlightTable(LiminarHighlights)
    ClearGeneratorEffects()
    if WarningBillboard then
        pcall(function()
            WarningBillboard:Destroy()
        end)
        WarningBillboard = nil
    end
    if SpeedHumanoid and SpeedHumanoid.Parent then
        pcall(function()
            SpeedHumanoid.WalkSpeed = BaseWalkSpeed
        end)
    end
    if SpeedStateConnection then
        pcall(function()
            SpeedStateConnection:Disconnect()
        end)
        SpeedStateConnection = nil
    end
end)

local function SetButtonState(button, title, enabled)
    button.Text = title .. "  |  " .. (enabled and "ON" or "OFF")
    button.BackgroundColor3 = enabled and Color3.fromRGB(34, 105, 69) or Color3.fromRGB(43, 43, 55)
end

local function CreateRounded(parent, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    corner.Parent = parent
    return corner
end

GUI = Instance.new("ScreenGui")
GUI.Name = "MIAU_HUB_EXECUTOR"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 1000000
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PlayerGui

local Overlay = Instance.new("Frame")
Overlay.Name = "SystemOverlay"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Overlay.BackgroundTransparency = 0.42
Overlay.BorderSizePixel = 0
Overlay.Visible = false
Overlay.ZIndex = 10
Overlay.Parent = GUI

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = UDim2.fromScale(0.5, 0.5)
MainFrame.Size = UDim2.new(0.86, 0, 0.76, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.ZIndex = 20
MainFrame.Parent = Overlay
local SizeConstraint = Instance.new("UISizeConstraint")
SizeConstraint.MinSize = Vector2.new(270, 305)
SizeConstraint.MaxSize = Vector2.new(620, 540)
SizeConstraint.Parent = MainFrame
CreateRounded(MainFrame, 12)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(90, 90, 108)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame
local MainScale = Instance.new("UIScale")
MainScale.Scale = 1
MainScale.Parent = MainFrame

local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 44)
Header.BackgroundColor3 = Color3.fromRGB(34, 34, 44)
Header.BorderSizePixel = 0
Header.Active = true
Header.ZIndex = 21
Header.Parent = MainFrame
CreateRounded(Header, 12)

local HeaderDrag = Instance.new("TextButton")
HeaderDrag.Name = "HeaderDrag"
HeaderDrag.Size = UDim2.new(1, -42, 1, 0)
HeaderDrag.BackgroundTransparency = 1
HeaderDrag.Text = "MIAU HUB"
HeaderDrag.TextColor3 = Color3.fromRGB(245, 245, 250)
HeaderDrag.TextSize = 15
HeaderDrag.Font = Enum.Font.GothamBold
HeaderDrag.TextXAlignment = Enum.TextXAlignment.Left
HeaderDrag.Position = UDim2.fromOffset(14, 0)
HeaderDrag.AutoButtonColor = false
HeaderDrag.Active = true
HeaderDrag.ZIndex = 22
HeaderDrag.Parent = Header

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "ResizeHub"
MinimizeButton.AnchorPoint = Vector2.new(0.5, 0)
MinimizeButton.Position = UDim2.new(0.5, 0, 0, 5)
MinimizeButton.Size = UDim2.fromOffset(30, 30)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(69, 69, 84)
MinimizeButton.BorderSizePixel = 0
MinimizeButton.Text = "-"
MinimizeButton.TextColor3 = Color3.new(1, 1, 1)
MinimizeButton.TextSize = 22
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.ZIndex = 23
MinimizeButton.Parent = Header
CreateRounded(MinimizeButton, 7)

local Tabs = Instance.new("Frame")
Tabs.Name = "Tabs"
Tabs.Position = UDim2.fromOffset(9, 53)
Tabs.Size = UDim2.new(1, -18, 0, 36)
Tabs.BackgroundTransparency = 1
Tabs.ZIndex = 21
Tabs.Parent = MainFrame

local function MakeTab(name, xScale)
    local button = Instance.new("TextButton")
    button.Name = name .. "Tab"
    button.Position = UDim2.new(xScale, 0, 0, 0)
    button.Size = UDim2.new(0.5, -4, 1, 0)
    button.BackgroundColor3 = Color3.fromRGB(43, 43, 55)
    button.BorderSizePixel = 0
    button.Text = name
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 13
    button.Font = Enum.Font.GothamBold
    button.ZIndex = 22
    button.Parent = Tabs
    CreateRounded(button, 7)
    return button
end

local ESPTab = MakeTab("UTL", 0)
local TGKTab = MakeTab("TGK", 0.5)

local Content = Instance.new("ScrollingFrame")
Content.Name = "Content"
Content.Position = UDim2.fromOffset(9, 98)
Content.Size = UDim2.new(1, -18, 1, -107)
Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 4
Content.ScrollBarImageColor3 = Color3.fromRGB(115, 105, 140)
Content.ScrollingDirection = Enum.ScrollingDirection.Y
Content.CanvasSize = UDim2.new(0, 0, 0, 0)
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.ZIndex = 21
Content.Parent = MainFrame

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding = UDim.new(0, 8)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent = Content
local ContentPadding = Instance.new("UIPadding")
ContentPadding.PaddingBottom = UDim.new(0, 8)
ContentPadding.PaddingRight = UDim.new(0, 4)
ContentPadding.Parent = Content

local function ClearContent()
    DisconnectList(Session.TabConnections)
    for _, child in ipairs(Content:GetChildren()) do
        if child ~= ContentLayout and child ~= ContentPadding then
            child:Destroy()
        end
    end
end

local function CreateSection(text)
    local label = Instance.new("TextLabel")
    label.Name = "Section"
    label.Size = UDim2.new(1, -2, 0, 27)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Color3.fromRGB(205, 195, 220)
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.GothamBold
    label.LayoutOrder = #Content:GetChildren() + 1
    label.ZIndex = 22
    label.Parent = Content
    return label
end

local function CreateInfo(text, height)
    local label = Instance.new("TextLabel")
    label.Name = "Info"
    label.Size = UDim2.new(1, -2, 0, height or 48)
    label.BackgroundColor3 = Color3.fromRGB(29, 29, 38)
    label.BackgroundTransparency = 0.15
    label.BorderSizePixel = 0
    label.Text = text
    label.TextColor3 = Color3.fromRGB(180, 180, 192)
    label.TextSize = 11
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.Font = Enum.Font.Gotham
    label.LayoutOrder = #Content:GetChildren() + 1
    label.ZIndex = 22
    label.Parent = Content
    CreateRounded(label, 7)
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 8)
    padding.Parent = label
    return label
end

local function CreateToggle(title, enabled, callback)
    local button = Instance.new("TextButton")
    button.Name = string.gsub(title, "%s+", "") .. "Toggle"
    button.Size = UDim2.new(1, -2, 0, 41)
    button.BackgroundColor3 = enabled and Color3.fromRGB(34, 105, 69) or Color3.fromRGB(43, 43, 55)
    button.BorderSizePixel = 0
    button.Text = title .. "  |  " .. (enabled and "ON" or "OFF")
    button.TextColor3 = Color3.new(1, 1, 1)
    button.TextSize = 12
    button.Font = Enum.Font.GothamBold
    button.LayoutOrder = #Content:GetChildren() + 1
    button.ZIndex = 22
    button.Parent = Content
    CreateRounded(button, 7)
    TrackConnection(button.Activated:Connect(function()
        enabled = not enabled
        SetButtonState(button, title, enabled)
        callback(enabled)
    end), true)
    return button
end

local function RenderESP()
    ClearContent()
    CreateSection("VISUAL")
    CreateToggle("ESP PLAYER", ESP_PLAYER, function(value)
        ESP_PLAYER = value
        RefreshAllModels()
    end)
    CreateToggle("ESP NPC", ESP_NPC, function(value)
        ESP_NPC = value
        RefreshAllModels()
    end)
    CreateToggle("ESP NPCs-PNG", ESP_PNG, function(value)
        ESP_PNG = value
        RefreshAllModels()
    end)
    CreateInfo("Players usam a cor do time. NPCs ficam laranja e NPCs-PNG usam o identificador do mapa. Paletas e janelas são destacadas pelo LIMINAR quando o assassino está perto.", 58)
end

local function RenderTGK()
    ClearContent()
    CreateSection("DISTRITO DA VIOLÊNCIA")
    CreateToggle("AUTO SKILLCHECK", AUTO_SKILLCHECK, function(value)
        AUTO_SKILLCHECK = value
        InitializeSkillCheck()
    end)
    CreateToggle("LIMINAR", LIMINAR, function(value)
        LIMINAR = value
        if not value then
            ClearHighlightTable(LiminarHighlights)
        end
    end)
    CreateToggle("GENESP", GENESP, function(value)
        GENESP = value
        if not value then
            ClearGeneratorEffects()
            table.clear(GeneratorProgressState)
            table.clear(GeneratorBrokenState)
            table.clear(GeneratorBrokenExpiry)
            GeneratorRevealExpiry = 0
        end
    end)
    CreateToggle("SPEEDPERCK", SPEEDPERCK, function(value)
        SPEEDPERCK = value
        if not value then
            UpdateSpeedPerck()
        elseif LocalPlayer.Character then
            ConnectSpeedCharacter(LocalPlayer.Character)
        end
    end)
    CreateInfo("GENESP: mostra geradores incompletos por 10s após concluir um gerador, com barra e porcentagem. Geradores concluídos não aparecem; quebrados ficam vermelhos por 8s.", 62)
    CreateInfo("SPEEDPERCK: entrar na área do assassino ativa +10% por 10s; atordoar o assassino ativa +50% por 4s; saltar/vault perto de janela ou pallet ativa +30% por 4s.", 72)
    CreateInfo("O alerta vermelho ! e o LIMINAR ativam quando o assassino está a até 99 studs ou quando o jogo marca IsChased.", 55)
end

local function RenderTab(tab)
    ESPTab.BackgroundColor3 = tab == "UTL" and Color3.fromRGB(76, 67, 97) or Color3.fromRGB(43, 43, 55)
    TGKTab.BackgroundColor3 = tab == "TGK" and Color3.fromRGB(76, 67, 97) or Color3.fromRGB(43, 43, 55)
    if tab == "UTL" then
        RenderESP()
    else
        RenderTGK()
    end
end

TrackConnection(ESPTab.Activated:Connect(function()
    RenderTab("UTL")
end))
TrackConnection(TGKTab.Activated:Connect(function()
    RenderTab("TGK")
end))

TrackConnection(MinimizeButton.Activated:Connect(function()
    HubReduced = not HubReduced
    MinimizeButton.Text = HubReduced and "+" or "-"
    local targetScale = HubReduced and 0.72 or 1
    TweenService:Create(MainScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Scale = targetScale
    }):Play()
end))

local function SetCatAppearance(visible)
    CatHidden = not visible
    if CatImage then
        CatImage.Visible = visible and CatImageLoaded
    end
    if CatFallback then
        CatFallback.Visible = false
    end
    if OpenButton then
        -- Keep an invisible, active hit area so the icon can be brought back by tapping its last position.
        OpenButton.Visible = true
        OpenButton.Active = true
        OpenButton.BackgroundTransparency = visible and 0.08 or 1
    end
    if CatCircleStroke then
        CatCircleStroke.Transparency = visible and 0.08 or 1
    end
end

local function ResetCatTimer()
    CatLastInteraction = os.clock()
    if CatHidden then
        SetCatAppearance(true)
    end
end

local function ToggleMenu()
    ResetCatTimer()
    MenuOpen = not MenuOpen
    Overlay.Visible = MenuOpen
    MainFrame.Visible = MenuOpen
end

-- Botão circular: a arte personalizada fica recortada dentro da bolinha.
OpenButton = Instance.new("ImageButton")
OpenButton.Name = "MiauOpenButton"
OpenButton.Size = UDim2.fromOffset(40, 40)
OpenButton.AnchorPoint = Vector2.new(0.5, 0.5)
OpenButton.Position = UDim2.new(0.5, 12, 0, 28)
OpenButton.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
OpenButton.BackgroundTransparency = 0.08
OpenButton.ImageTransparency = 1
OpenButton.AutoButtonColor = false
OpenButton.Active = true
OpenButton.Selectable = true
OpenButton.ClipsDescendants = true
OpenButton.ZIndex = 1000
OpenButton.Parent = GUI

local CatCircleCorner = Instance.new("UICorner")
CatCircleCorner.CornerRadius = UDim.new(1, 0)
CatCircleCorner.Parent = OpenButton

CatCircleStroke = Instance.new("UIStroke")
CatCircleStroke.Color = Color3.fromRGB(115, 115, 130)
CatCircleStroke.Thickness = 1.5
CatCircleStroke.Transparency = 0.08
CatCircleStroke.Parent = OpenButton

CatImage = Instance.new("ImageLabel")
CatImage.Name = "CustomCatArtwork"
CatImage.Size = UDim2.fromScale(1, 1)
CatImage.Position = UDim2.fromScale(0, 0)
CatImage.BackgroundTransparency = 1
CatImage.Image = CAT_IMAGE
CatImage.ScaleType = Enum.ScaleType.Crop
CatImage.ImageTransparency = 0
CatImage.Active = false
CatImage.ZIndex = 1001
CatImage.Visible = true
CatImage.Parent = OpenButton

local CatImageCorner = Instance.new("UICorner")
CatImageCorner.CornerRadius = UDim.new(1, 0)
CatImageCorner.Parent = CatImage

CatFallback = Instance.new("TextLabel")
CatFallback.Name = "CatFallback"
CatFallback.Size = UDim2.fromScale(1, 1)
CatFallback.BackgroundTransparency = 1
CatFallback.Text = ""
CatFallback.Visible = false
CatFallback.Active = false
CatFallback.ZIndex = 1002
CatFallback.Parent = OpenButton

local function CatArtworkIsLoaded()
    local loaded = false
    pcall(function()
        loaded = CatImage.IsLoaded
    end)
    return loaded == true
end

-- The prior version checked IsLoaded only once after 0.35s. A slow image
-- request left the emoji fallback on top forever. Retry the image and thumb.
task.spawn(function()
    local sources = {CAT_IMAGE, CAT_THUMB}
    for _, source in ipairs(sources) do
        if not Session.Alive then
            return
        end

        CatImage.Image = source
        CatImage.Visible = true
        CatImage.ImageTransparency = 0

        local fetchFinished = false
        task.spawn(function()
            pcall(function()
                ContentProvider:PreloadAsync({CatImage}, function(_, status)
                    if status == Enum.AssetFetchStatus.Success then
                        CatImageLoaded = true
                    end
                end)
            end)
            fetchFinished = true
        end)

        local deadline = os.clock() + 6
        repeat
            if CatArtworkIsLoaded() then
                CatImageLoaded = true
                break
            end
            task.wait(0.1)
        until os.clock() >= deadline or not Session.Alive

        if CatImageLoaded or CatArtworkIsLoaded() then
            CatImageLoaded = true
            CatImage.Visible = not CatHidden
            CatFallback.Visible = false
            return
        end

        if not fetchFinished then
            task.wait(0.15)
        end
    end

    CatImage.Visible = false
    CatFallback.Visible = false
    warn("MIAU HUB: a imagem personalizada do gato não carregou. Confira se o asset 98334096713487 continua público e liberado no Roblox.")
end)

local function IsVisibleThroughParents(object)
    local current = object
    while current and current ~= GUI do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        end
        if current:IsA("ScreenGui") and not current.Enabled then
            return false
        end
        current = current.Parent
    end
    return true
end

local function ToScreenVector2(inputPosition)
    return Vector2.new(inputPosition.X, inputPosition.Y)
end

local function IsPointInside(handle, point)
    if not handle or not handle.Parent or not IsVisibleThroughParents(handle) then
        return false
    end
    local position = handle.AbsolutePosition
    local size = handle.AbsoluteSize
    local localPoint = point - position

    if handle == OpenButton then
        local center = size / 2
        local radius = math.min(size.X, size.Y) / 2 + 5
        return (localPoint - center).Magnitude <= radius
    end

    return localPoint.X >= 0 and localPoint.Y >= 0
        and localPoint.X <= size.X and localPoint.Y <= size.Y
end

local function BindDrag(handle, target, onClick, onInteraction)
    if handle and handle:IsA("GuiObject") then
        handle.Active = true
    end
    local dragging = false
    local moved = false
    local pointerType = nil
    local touchId = nil
    local startPointer = nil
    local currentPointer = nil
    local startCenter = nil
    local dragThreshold = 5

    local function readTouchId(input)
        local ok, value = pcall(function()
            return input.TouchId
        end)
        return ok and value or nil
    end

    local function BeginDrag(input, fromGlobal)
        if dragging or not target or not target.Parent or not IsVisibleThroughParents(handle) then
            return
        end
        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
            return
        end
        local point = ToScreenVector2(input.Position)
        if fromGlobal and not IsPointInside(handle, point) then
            return
        end
        if handle == HeaderDrag and IsPointInside(MinimizeButton, point) then
            return
        end

        pointerType = inputType == Enum.UserInputType.Touch and "Touch" or "Mouse"
        touchId = pointerType == "Touch" and readTouchId(input) or nil
        startPointer = point
        currentPointer = point
        startCenter = target.AbsolutePosition + target.AbsoluteSize * 0.5
        target.AnchorPoint = Vector2.new(0.5, 0.5)
        dragging = true
        moved = false
        if onInteraction then
            onInteraction()
        end
    end

    local function UpdatePointer(input)
        if not dragging then
            return
        end
        if pointerType == "Mouse" and input.UserInputType == Enum.UserInputType.MouseMovement then
            currentPointer = ToScreenVector2(input.Position)
        elseif pointerType == "Touch" and input.UserInputType == Enum.UserInputType.Touch then
            local id = readTouchId(input)
            if touchId == nil or id == nil or id == touchId then
                currentPointer = ToScreenVector2(input.Position)
            end
        end
    end

    local function EndDrag(input)
        if not dragging then
            return
        end
        local ended = false
        if pointerType == "Mouse" and input.UserInputType == Enum.UserInputType.MouseButton1 then
            ended = true
        elseif pointerType == "Touch" and input.UserInputType == Enum.UserInputType.Touch then
            local id = readTouchId(input)
            ended = touchId == nil or id == nil or id == touchId
        end
        if not ended then
            return
        end

        local wasMoved = moved
        dragging = false
        moved = false
        pointerType = nil
        touchId = nil
        startPointer = nil
        currentPointer = nil
        startCenter = nil

        if wasMoved then
            if onInteraction then
                onInteraction()
            end
        elseif onClick then
            onClick()
        end
    end

    local function CancelDrag()
        dragging = false
        moved = false
        pointerType = nil
        touchId = nil
        startPointer = nil
        currentPointer = nil
        startCenter = nil
    end

    TrackConnection(UserInputService.InputBegan:Connect(function(input)
        BeginDrag(input, true)
    end))
    TrackConnection(handle.InputBegan:Connect(function(input)
        BeginDrag(input, false)
    end))
    TrackConnection(UserInputService.InputChanged:Connect(UpdatePointer))
    TrackConnection(UserInputService.TouchMoved:Connect(UpdatePointer))
    TrackConnection(UserInputService.InputEnded:Connect(EndDrag))
    TrackConnection(UserInputService.TouchEnded:Connect(EndDrag))

    TrackConnection(RunService.RenderStepped:Connect(function()
        if not dragging or not startPointer or not startCenter or not currentPointer then
            return
        end
        local delta = currentPointer - startPointer
        if not moved and delta.Magnitude >= dragThreshold then
            moved = true
        end
        if not moved then
            return
        end

        local camera = Workspace.CurrentCamera
        local parent = target.Parent
        local parentOrigin = Vector2.zero
        local parentSize = camera and camera.ViewportSize or Vector2.new(800, 600)
        if parent and parent:IsA("GuiObject") then
            parentOrigin = parent.AbsolutePosition
            parentSize = parent.AbsoluteSize
        end

        local half = target.AbsoluteSize * 0.5
        local minX = half.X + 3
        local minY = half.Y + 3
        local maxX = math.max(minX, parentSize.X - half.X - 3)
        local maxY = math.max(minY, parentSize.Y - half.Y - 3)
        local x = math.clamp(startCenter.X + delta.X - parentOrigin.X, minX, maxX)
        local y = math.clamp(startCenter.Y + delta.Y - parentOrigin.Y, minY, maxY)
        target.Position = UDim2.fromOffset(x, y)
    end))

    TrackConnection(UserInputService.WindowFocusReleased:Connect(CancelDrag))
end

BindDrag(OpenButton, OpenButton, ToggleMenu, ResetCatTimer)
BindDrag(HeaderDrag, MainFrame, nil, ResetCatTimer)

local function WatchPlayer(player)
    if player == LocalPlayer then
        return
    end
    if PlayerConnections[player] then
        pcall(function()
            PlayerConnections[player]:Disconnect()
        end)
    end
    PlayerConnections[player] = TrackConnection(player.CharacterAdded:Connect(function(character)
        task.wait(0.35)
        if Session.Alive then
            RegisterModel(character)
        end
    end))
    if player.Character then
        RegisterModel(player.Character)
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    WatchPlayer(player)
end

TrackConnection(Players.PlayerAdded:Connect(WatchPlayer))
TrackConnection(Players.PlayerRemoving:Connect(function(player)
    if PlayerConnections[player] then
        pcall(function()
            PlayerConnections[player]:Disconnect()
        end)
        PlayerConnections[player] = nil
    end
    if player.Character then
        RemovePlayerHighlight(player.Character)
        TrackedModels[player.Character] = nil
    end
    KillerStunState[player] = nil
end))

for _, object in ipairs(Workspace:GetDescendants()) do
    if object:IsA("Model") and GetHumanoid(object) then
        RegisterModel(object)
    end
end

TrackConnection(Workspace.DescendantAdded:Connect(function(object)
    if object:IsA("Humanoid") then
        task.defer(function()
            local model = object.Parent
            if model and model:IsA("Model") then
                RegisterModel(model)
            end
        end)
    elseif object:IsA("Model") then
        task.defer(function()
            RegisterModel(object)
        end)
    end
end))

TrackConnection(Workspace.DescendantRemoving:Connect(function(object)
    if TrackedModels[object] then
        RemovePlayerHighlight(object)
        TrackedModels[object] = nil
    end
    if GeneratorEffects[object] then
        RemoveGeneratorEffect(object)
    end
end))

TrackConnection(LocalPlayer.CharacterAdded:Connect(function(character)
    task.wait(0.4)
    if not Session.Alive then
        return
    end
    ConnectSpeedCharacter(character)
    if AUTO_SKILLCHECK then
        InitializeSkillCheck()
    end
    CreateKillerWarning(character)
end))

TrackConnection(PlayerGui.DescendantAdded:Connect(function(object)
    if AUTO_SKILLCHECK and Session.Alive then
        local name = object.Name
        if name == "SkillCheckPromptGui" or name == "Check" or name == "Line" or name == "Goal" then
            InitializeSkillCheck()
        end
    end
end))


if LocalPlayer.Character then
    ConnectSpeedCharacter(LocalPlayer.Character)
    CreateKillerWarning(LocalPlayer.Character)
end

RenderTab("UTL")

-- Hide only the cat image after inactivity; its transparent hit area remains clickable.
task.spawn(function()
    while Session.Alive do
        task.wait(0.25)
        if not Session.Alive then
            break
        end
        if not CatHidden and os.clock() - CatLastInteraction >= CAT_HIDE_SECONDS then
            SetCatAppearance(false)
        end
    end
end)

-- A single update loop keeps the local effects synchronized without creating duplicate loops.
task.spawn(function()
    local lastESPRefresh = 0
    local lastLiminar = 0
    local lastGenerators = 0
    local lastGeneratorScan = 0
    local lastObstacles = 0
    local lastSpeed = 0
    local lastWarning = 0

    while Session.Alive do
        task.wait(0.05)
        local now = os.clock()

        if now - lastWarning >= 0.18 then
            lastWarning = now
            UpdateKillerWarning()
        end
        if now - lastSpeed >= 0.05 then
            lastSpeed = now
            UpdateSpeedPerck()
        end
        if now - lastESPRefresh >= 1.1 then
            lastESPRefresh = now
            RefreshAllModels()
        end
        if now - lastLiminar >= 0.55 then
            lastLiminar = now
            if LIMINAR then
                UpdateLiminar()
            elseif next(LiminarHighlights) then
                ClearHighlightTable(LiminarHighlights)
            end
        end
        if now - lastGenerators >= 0.32 then
            lastGenerators = now
            if GENESP then
                local refreshCache = now - lastGeneratorScan >= 1.4
                if refreshCache then
                    lastGeneratorScan = now
                end
                UpdateGenESP(refreshCache)
            end
        end
        if now - lastObstacles >= 1.0 then
            lastObstacles = now
            UpdateObstacleCache()
        end
    end
end)

GUI.Enabled = true
print("MIAU HUB: interface local carregada.")
