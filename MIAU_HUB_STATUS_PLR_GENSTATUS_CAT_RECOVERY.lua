local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local HUB_SETTINGS_KEY = "MIAU_HUB_PERSISTENT_SETTINGS_V1"
local HubSettings = Environment[HUB_SETTINGS_KEY]
if type(HubSettings) ~= "table" then
    HubSettings = {}
    Environment[HUB_SETTINGS_KEY] = HubSettings
end

local function GetHubSetting(key, defaultValue)
    local value = HubSettings[key]
    if defaultValue == nil then
        return value
    end
    if typeof(defaultValue) == "UDim2" then
        return typeof(value) == "UDim2" and value or defaultValue
    end
    if type(value) == type(defaultValue) then
        return value
    end
    return defaultValue
end

local function SaveHubSetting(key, value)
    HubSettings[key] = value
    HubSettings.LastSavedAt = os.clock()
end

if type(Environment.MIAU_HUB_CLEANUP) == "function" then
    pcall(Environment.MIAU_HUB_CLEANUP)
end

-- Limpa somente os templates antigos deste sistema; as configurações ficam salvas.
local oldRecoveryBackups = Environment.MIAU_HUB_RECOVERY_BACKUPS
if type(oldRecoveryBackups) == "table" then
    for _, oldTemplate in ipairs(oldRecoveryBackups) do
        pcall(function() oldTemplate:Destroy() end)
    end
end
Environment.MIAU_HUB_RECOVERY_BACKUPS = nil

local Session = {
    Alive = true,
    Connections = {},
    UiConnections = {},
    TabConnections = {},
    CleanupCallbacks = {}
}

local GenStatus = {
    CachedGenerators = {},
    Rows = {},
    RevealCooldownUntil = 0,
    LocalRepairLastSeen = 0
}
local ModelHealthConnections = {}
local CatLoadToken = 0

function GenStatus.TrackConnection(connection, tabConnection)
    if connection then
        table.insert(tabConnection and Session.TabConnections or Session.Connections, connection)
    end
    return connection
end

function GenStatus.DisconnectList(list)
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

function GenStatus.TrackUiConnection(connection)
    if connection then
        table.insert(Session.UiConnections, connection)
    end
    return connection
end

function GenStatus.DisconnectUiConnections()
    GenStatus.DisconnectList(Session.UiConnections)
end

local RecoveryTemplates = {}
local GUI
local MiraXActivationCircle
local MiraXActivationStroke
local UpdateMiraXActivationCircle
Environment.MIAU_HUB_CLEANUP = function()
    if not Session.Alive then
        return
    end
    Session.Alive = false
    GenStatus.DisconnectList(Session.TabConnections)
    GenStatus.DisconnectUiConnections()
    GenStatus.DisconnectList(Session.Connections)
    for model, connectionSet in pairs(ModelHealthConnections) do
        for _, connection in pairs(connectionSet.Connections or {}) do
            pcall(function() connection:Disconnect() end)
        end
        ModelHealthConnections[model] = nil
    end
    for _, callback in ipairs(Session.CleanupCallbacks) do
        pcall(callback)
    end
    if GUI then
        pcall(function()
            GUI:Destroy()
        end)
    end
    for _, template in ipairs(RecoveryTemplates) do
        pcall(function() template:Destroy() end)
    end
    table.clear(RecoveryTemplates)
    if Environment.MIAU_HUB_RECOVERY_BACKUPS == RecoveryTemplates then
        Environment.MIAU_HUB_RECOVERY_BACKUPS = nil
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
local ESP_PLAYER = GetHubSetting("ESP_PLAYER", true)
local ESP_NPC = GetHubSetting("ESP_NPC", true)
local ESP_PNG = GetHubSetting("ESP_PNG", true)
local STATUS_PLR = GetHubSetting("STATUS_PLR", false)
local AUTO_SKILLCHECK = GetHubSetting("AUTO_SKILLCHECK", false)
local LIMINAR = GetHubSetting("LIMINAR", false)
local GENSTATUS = GetHubSetting("GENSTATUS", false)
local MIRA_X_ENABLED = GetHubSetting("MIRA_X_ENABLED", false)
local AUTO_PARRY = GetHubSetting("AUTO_PARRY", false)
local MiraXFireHeld = false
local MiraXTouchInput = nil
local MiraXBound = false
local MIRA_X_BIND_NAME = "MIAU_MiraXCamera"
local PISTOL_ITEM_NAME = "Twist of Fate"
-- O módulo de referência usa raio 14; redução de 10% = 12,6 studs.
local PARRY_RANGE = 12.6
local PARRY_COOLDOWN = 1.2
local PARRY_DIRECTIONAL_ANGLE = 80
local Parry = {
    last = 0,
    hook = nil,
    resultHook = nil,
    killer = nil,
    remote = nil,
    resultRemote = nil,
    slowRemote = nil,
    remoteScanAt = 0,
    resultScanAt = 0,
    slowScanAt = 0,
    resolving = false,
    cooldownUntil = 0,
    permanentCooldown = false,
    pauseUntil = 0,
    palletActionWasActive = false,
    palletCheckAt = 0,
    palletBlocked = false,
    mobileButton = nil,
    mobileButtonAt = 0
}

local MenuOpen = GetHubSetting("MenuOpen", false)
local HubReduced = GetHubSetting("HubReduced", false)
local CatHidden = GetHubSetting("CatHidden", false)
local CurrentTab = GetHubSetting("CurrentTab", "UTL")
if CurrentTab ~= "UTL" and CurrentTab ~= "TGK" then CurrentTab = "UTL" end
local CatLastInteraction = os.clock()
local CAT_HIDE_SECONDS = 50
local KILLER_ALERT_DISTANCE = 99
local KILLER_ZONE_DISTANCE = 99

local TrackedModels = {}
local PlayerConnections = {}
local PlayerHighlights = {}
local LiminarHighlights = {}
local TrapEffects = {}
local GeneratorEffects = {}
local GeneratorProgressState = {}
local GeneratorBrokenState = {}
local GeneratorBrokenExpiry = {}
local GeneratorRevealExpiry = 0
local CachedGenerators = {}
local CachedObstacles = {}
local CachedButcherTraps = {}
local ObstacleCacheReady = false
local TRAP_ESP_RANGE = 20
local SharedGeneratorCache = {}
local SharedGeneratorCacheAt = 0
local GENERATOR_CACHE_SECONDS = 2.5
local ObjectValueCache = setmetatable({}, {__mode = "k"})
local MiraXTargetCache = nil
local MiraXTargetRefreshAt = 0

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

local NPC_COLOR = Color3.fromRGB(255, 145, 0)
local STATUS_PLR_COLOR = Color3.fromRGB(255, 145, 0)
local GEN_COLOR = Color3.fromRGB(255, 145, 0)
local BROKEN_GEN_COLOR = Color3.fromRGB(255, 65, 65)

function GenStatus.GetObjectValue(object, name)
    if not object then
        return nil
    end

    local okAttribute, attributeValue = pcall(function()
        return object:GetAttribute(name)
    end)
    if okAttribute and attributeValue ~= nil then
        return attributeValue
    end

    local perObject = ObjectValueCache[object]
    if not perObject then
        perObject = {}
        ObjectValueCache[object] = perObject
    end

    local child = perObject[name]
    if not child or not child.Parent or not child:IsDescendantOf(object) then
        child = object:FindFirstChild(name) or object:FindFirstChild(name, true)
        if child then
            perObject[name] = child
        else
            perObject[name] = nil
            return nil
        end
    end

    local okValue, value = pcall(function()
        return child.Value
    end)
    if okValue then
        return value
    end
    return nil
end

function GenStatus.IsTrue(value)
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

function GenStatus.GetHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid") or nil
end

function GenStatus.GetRoot(character)
    if not character then
        return nil
    end
    return character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChildWhichIsA("BasePart")
end

function GenStatus.GetPlayerFromModel(model)
    if not model then
        return nil
    end
    return Players:GetPlayerFromCharacter(model)
end

function GenStatus.IsPNG(model)
    local lowerName = string.lower(model.Name)
    return string.find(lowerName, "png", 1, true) ~= nil
        or model:GetAttribute("PNG") == true
        or CollectionService:HasTag(model, "NPCs-PNG")
end

function GenStatus.GetPlayerColor(player)
    if player and player.Team then
        return player.TeamColor.Color
    end
    return Color3.fromRGB(255, 255, 255)
end

function GenStatus.RemovePlayerHighlight(model)
    local highlight = PlayerHighlights[model]
    if highlight then
        pcall(function()
            highlight:Destroy()
        end)
    end
    PlayerHighlights[model] = nil
end

function GenStatus.RefreshModel(model)
    if not model or not model.Parent then
        GenStatus.RemovePlayerHighlight(model)
        return
    end
    local humanoid = GenStatus.GetHumanoid(model)
    if not humanoid or humanoid.Health <= 0 then
        GenStatus.RemovePlayerHighlight(model)
        return
    end
    local player = GenStatus.GetPlayerFromModel(model)
    if player == LocalPlayer then
        GenStatus.RemovePlayerHighlight(model)
        return
    end

    local png = not player and GenStatus.IsPNG(model)
    if STATUS_PLR then
        -- STATUS-PLR combina jogadores + NPC comuns; NPCs-PNG continuam
        -- respeitando seu próprio controle separado.
        if not player and png and not ESP_PNG then
            GenStatus.RemovePlayerHighlight(model)
            return
        end
    elseif (player and not ESP_PLAYER)
        or (not player and png and not ESP_PNG)
        or (not player and not png and not ESP_NPC) then
        GenStatus.RemovePlayerHighlight(model)
        return
    end

    local highlight = PlayerHighlights[model]
    if not highlight or not highlight.Parent then
        highlight = Instance.new("Highlight")
        highlight.Name = STATUS_PLR and "MiauStatusPLR_ESP" or "MiauPlayerESP"
        highlight.Adornee = model
        highlight.FillTransparency = 1
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = model
        PlayerHighlights[model] = highlight
    end

    local color
    if STATUS_PLR then
        local injured = player ~= nil and humanoid.Health < (humanoid.MaxHealth - 0.01)
        color = injured and Color3.fromRGB(255, 255, 255) or STATUS_PLR_COLOR
    else
        color = player and GenStatus.GetPlayerColor(player) or NPC_COLOR
    end
    highlight.OutlineColor = color
    highlight.FillColor = color
end

function GenStatus.DisconnectModelHealth(model)
    local connectionSet = ModelHealthConnections[model]
    if not connectionSet then return end
    for _, connection in pairs(connectionSet.Connections or {}) do
        pcall(function() connection:Disconnect() end)
    end
    ModelHealthConnections[model] = nil
end

function GenStatus.WatchModelHealth(model, humanoid)
    local existing = ModelHealthConnections[model]
    if existing and existing.Humanoid == humanoid then return end
    GenStatus.DisconnectModelHealth(model)
    local connectionSet = {Humanoid = humanoid, Connections = {}}
    connectionSet.Connections.Health = humanoid.HealthChanged:Connect(function()
        if STATUS_PLR and Session.Alive then
            task.defer(function()
                if model and model.Parent then
                    pcall(GenStatus.RefreshModel, model)
                end
            end)
        end
    end)
    connectionSet.Connections.MaxHealth = humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
        if STATUS_PLR and Session.Alive then
            task.defer(function()
                if model and model.Parent then
                    pcall(GenStatus.RefreshModel, model)
                end
            end)
        end
    end)
    ModelHealthConnections[model] = connectionSet
end

function GenStatus.RegisterModel(model)
    if not model or not model:IsA("Model") then
        return
    end
    local humanoid = GenStatus.GetHumanoid(model)
    if not humanoid then return end
    if model == LocalPlayer.Character then
        return
    end
    TrackedModels[model] = true
    GenStatus.WatchModelHealth(model, humanoid)
    GenStatus.RefreshModel(model)
end

-- Re-scan the live workspace so ESP survives mode swaps that spawn characters
-- outside the usual PlayerAdded/DescendantAdded sequence.
function GenStatus.ScanWorldModels()
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then
            GenStatus.RegisterModel(player.Character)
        end
    end
    for _, object in ipairs(Workspace:GetDescendants()) do
        if object:IsA("Model") and GenStatus.GetHumanoid(object) then
            GenStatus.RegisterModel(object)
        end
    end
end

function GenStatus.RefreshAllModels()
    -- A varredura completa só fica ativa no STATUS-PLR; ESPs tradicionais
    -- mantêm o custo anterior e continuam usando os eventos de spawn.
    if STATUS_PLR then
        GenStatus.ScanWorldModels()
    end
    for model in pairs(TrackedModels) do
        if not model.Parent then
            GenStatus.RemovePlayerHighlight(model)
            GenStatus.DisconnectModelHealth(model)
            TrackedModels[model] = nil
        else
            GenStatus.RefreshModel(model)
        end
    end
end

function GenStatus.ClearHighlightTable(storage)
    for object, highlight in pairs(storage) do
        if highlight then
            pcall(function()
                highlight:Destroy()
            end)
        end
        storage[object] = nil
    end
end

function GenStatus.FindAdornee(object)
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

function GenStatus.IsKillerPlayer(player)
    if not player or player == LocalPlayer then
        return false
    end

    local role = player:GetAttribute("Role")
    if role == "Killer" or player:GetAttribute("IsKiller") == true then
        return true
    end

    local character = player.Character
    if character then
        if character:GetAttribute("Role") == "Killer"
            or character:GetAttribute("IsKiller") == true
            or character:GetAttribute("MorphedKiller") ~= nil then
            return true
        end
    end

    local teamName = player.Team and string.lower(player.Team.Name) or ""
    return string.find(teamName, "killer", 1, true) ~= nil
        or string.find(teamName, "assassin", 1, true) ~= nil
        or string.find(teamName, "slasher", 1, true) ~= nil
        or string.find(teamName, "hunter", 1, true) ~= nil
        or string.find(teamName, "monster", 1, true) ~= nil
end

function GenStatus.GetKillerPlayers()
    local result = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if GenStatus.IsKillerPlayer(player) then
            table.insert(result, player)
        end
    end
    return result
end

local KillerCharacterCache = {}
local KillerCacheUpdatedAt = 0
local KILLER_CACHE_SECONDS = 0.4

function GenStatus.CollectKillerCharacters(forceRefresh)
    local now = os.clock()
    if not forceRefresh and now - KillerCacheUpdatedAt < KILLER_CACHE_SECONDS then
        return KillerCharacterCache
    end

    local result = {}
    local seen = {}
    local function add(model)
        if model and model:IsA("Model") and model ~= LocalPlayer.Character and not seen[model] then
            local humanoid = GenStatus.GetHumanoid(model)
            if humanoid and humanoid.Health > 0 and GenStatus.GetRoot(model) then
                seen[model] = true
                table.insert(result, model)
            end
        end
    end

    for _, player in ipairs(GenStatus.GetKillerPlayers()) do
        add(player.Character)
    end
    for _, object in ipairs(CollectionService:GetTagged("Killer")) do
        add(object)
    end

    local killerFolder = Workspace:FindFirstChild("Killers")
    if killerFolder then
        for _, object in ipairs(killerFolder:GetChildren()) do
            add(object)
        end
    end

    for _, object in ipairs(Workspace:GetChildren()) do
        if object:IsA("Model") and object ~= LocalPlayer.Character then
            local lowerName = string.lower(object.Name)
            local marked = object:GetAttribute("Role") == "Killer"
                or object:GetAttribute("IsKiller") == true
                or object:GetAttribute("MorphedKiller") ~= nil
                or object:FindFirstChild("MorphedKiller") ~= nil
                or string.find(lowerName, "slasher", 1, true) ~= nil
                or string.find(lowerName, "stalker", 1, true) ~= nil
                or string.find(lowerName, "butcher", 1, true) ~= nil
            if marked then
                add(object)
            end
        end
    end

    KillerCharacterCache = result
    KillerCacheUpdatedAt = now
    return KillerCharacterCache
end
function GenStatus.GetNearestKiller()
    local localRoot = GenStatus.GetRoot(LocalPlayer.Character)
    if not localRoot then
        return nil, math.huge
    end

    local nearestModel
    local nearestDistance = math.huge
    for _, character in ipairs(GenStatus.CollectKillerCharacters()) do
        local root = GenStatus.GetRoot(character)
        if root then
            local distance = (root.Position - localRoot.Position).Magnitude
            if distance < nearestDistance then
                nearestDistance = distance
                nearestModel = GenStatus.GetPlayerFromModel(character)
            end
        end
    end
    return nearestModel, nearestDistance
end

function GenStatus.IsLocalKiller()
    local role = string.lower(tostring(LocalPlayer:GetAttribute("Role") or ""))
    if LocalPlayer:GetAttribute("IsKiller") == true
        or string.find(role, "killer", 1, true)
        or string.find(role, "assassin", 1, true)
        or string.find(role, "slasher", 1, true)
        or string.find(role, "hunter", 1, true)
        or string.find(role, "monster", 1, true) then
        return true
    end

    local character = LocalPlayer.Character
    if character then
        local characterRole = string.lower(tostring(character:GetAttribute("Role") or ""))
        if character:GetAttribute("IsKiller") == true
            or character:GetAttribute("MorphedKiller") ~= nil
            or character:FindFirstChild("MorphedKiller") ~= nil
            or CollectionService:HasTag(character, "Killer")
            or CollectionService:HasTag(character, "Slasher")
            or string.find(characterRole, "killer", 1, true)
            or string.find(characterRole, "assassin", 1, true)
            or string.find(characterRole, "slasher", 1, true)
            or string.find(characterRole, "hunter", 1, true)
            or string.find(characterRole, "monster", 1, true) then
            return true
        end
    end

    local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
    return string.find(teamName, "killer", 1, true) ~= nil
        or string.find(teamName, "assassin", 1, true) ~= nil
        or string.find(teamName, "slasher", 1, true) ~= nil
        or string.find(teamName, "hunter", 1, true) ~= nil
        or string.find(teamName, "monster", 1, true) ~= nil
end

function GenStatus.IsLocalSurvivor()
    if GenStatus.IsLocalKiller() then
        return false
    end

    local role = string.lower(tostring(LocalPlayer:GetAttribute("Role") or ""))
    local character = LocalPlayer.Character
    local characterRole = character and string.lower(tostring(character:GetAttribute("Role") or "")) or ""

    if LocalPlayer:GetAttribute("IsSurvivor") == true
        or (character and character:GetAttribute("IsSurvivor") == true)
        or (character and CollectionService:HasTag(character, "Survivor"))
        or string.find(role, "survivor", 1, true)
        or string.find(characterRole, "survivor", 1, true) then
        return true
    end

    local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
    -- No Distrito da Violência, o time oficial do sobrevivente é "Survivors".
    return teamName == "survivors" or teamName == "survivor"
        or string.find(teamName, "survivor", 1, true) ~= nil
end

function GenStatus.IsLocalInActiveGameTeam()
    if GenStatus.IsLocalKiller() then
        return false
    end
    local character = LocalPlayer.Character
    local humanoid = GenStatus.GetHumanoid(character)
    return humanoid ~= nil and humanoid.Health > 0
end

function GenStatus.GetNearestKillerCharacter()
    local localRoot = GenStatus.GetRoot(LocalPlayer.Character)
    if not localRoot then
        return nil, math.huge
    end

    local nearestModel
    local nearestDistance = math.huge
    for _, character in ipairs(GenStatus.CollectKillerCharacters()) do
        if character and character.Parent then
            local root = GenStatus.GetRoot(character)
            if root then
                local distance = (root.Position - localRoot.Position).Magnitude
                if distance < nearestDistance then
                    nearestModel = character
                    nearestDistance = distance
                end
            end
        end
    end

    return nearestModel, nearestDistance
end

local RemoteCache = {}

function GenStatus.GetRemote(path)
    local cached = RemoteCache[path]
    if cached and cached.Parent and cached:IsDescendantOf(game) then
        return cached
    end

    local node = ReplicatedStorage:FindFirstChild("Remotes")
    if not node then
        return nil
    end

    for part in string.gmatch(path, "[^/]+") do
        node = node and node:FindFirstChild(part)
        if not node then
            return nil
        end
    end

    RemoteCache[path] = node
    return node
end

function GenStatus.ResolveParryRemote()
    if Parry.remote and Parry.remote.Parent and Parry.remote:IsDescendantOf(game) then
        return Parry.remote
    end

    local remote = GenStatus.GetRemote("Items/Parrying Dagger/parry")
        or GenStatus.GetRemote("Items/ParryingDagger/parry")
    if remote and (remote:IsA("RemoteEvent") or remote:IsA("BindableEvent")) then
        Parry.remote = remote
        return remote
    end

    local now = os.clock()
    if Parry.remoteScanAt == 0 or now - Parry.remoteScanAt >= 8 then
        Parry.remoteScanAt = now
        for _, object in ipairs(ReplicatedStorage:GetDescendants()) do
            if string.lower(object.Name) == "parry"
                and (object:IsA("RemoteEvent") or object:IsA("BindableEvent")) then
                Parry.remote = object
                break
            end
        end
    end
    return Parry.remote
end

function GenStatus.ResolveParryResultRemote()
    if Parry.resultRemote and Parry.resultRemote.Parent then
        return Parry.resultRemote
    end

    local remote = GenStatus.GetRemote("Items/Parrying Dagger/parryResult")
        or GenStatus.GetRemote("Items/ParryingDagger/parryResult")
    if remote and remote:IsA("RemoteEvent") then
        Parry.resultRemote = remote
        return remote
    end

    local now = os.clock()
    if Parry.resultScanAt == 0 or now - Parry.resultScanAt >= 8 then
        Parry.resultScanAt = now
        for _, object in ipairs(ReplicatedStorage:GetDescendants()) do
            if string.lower(object.Name) == "parryresult" and object:IsA("RemoteEvent") then
                Parry.resultRemote = object
                break
            end
        end
    end
    return Parry.resultRemote
end

function GenStatus.ResolveSlowRemote()
    if Parry.slowRemote and Parry.slowRemote.Parent then
        return Parry.slowRemote
    end

    local remote = GenStatus.GetRemote("Mechanics/Slow")
    if remote and (remote:IsA("RemoteEvent") or remote:IsA("BindableEvent")) then
        Parry.slowRemote = remote
        return remote
    end

    local now = os.clock()
    if Parry.slowScanAt == 0 or now - Parry.slowScanAt >= 8 then
        Parry.slowScanAt = now
        for _, object in ipairs(ReplicatedStorage:GetDescendants()) do
            if string.lower(object.Name) == "slow"
                and (object:IsA("RemoteEvent") or object:IsA("BindableEvent")) then
                Parry.slowRemote = object
                break
            end
        end
    end
    return Parry.slowRemote
end

function GenStatus.DisconnectParryWatcher()
    if Parry.hook then
        pcall(function()
            Parry.hook:Disconnect()
        end)
        Parry.hook = nil
    end
    Parry.killer = nil
end

function GenStatus.DisconnectParryResultWatcher()
    if Parry.resultHook then
        pcall(function()
            Parry.resultHook:Disconnect()
        end)
        Parry.resultHook = nil
    end
end

function GenStatus.ConnectParryResultWatcher()
    if Parry.resultHook then
        return
    end

    local resultRemote = GenStatus.ResolveParryResultRemote()
    if not resultRemote then
        return
    end

    Parry.resultHook = resultRemote.OnClientEvent:Connect(function(success, cooldown, permanent, cleared, targetCharacter)
        if targetCharacter and targetCharacter ~= LocalPlayer.Character then
            return
        end

        if cleared == true then
            Parry.permanentCooldown = false
            Parry.cooldownUntil = 0
            Parry.resolving = false
        elseif permanent == true then
            Parry.permanentCooldown = true
            Parry.cooldownUntil = math.huge
            Parry.resolving = false
        else
            Parry.permanentCooldown = false
            local cooldownSeconds = tonumber(cooldown)
            if cooldownSeconds and cooldownSeconds > 0 then
                Parry.cooldownUntil = os.clock() + cooldownSeconds
            end
            Parry.resolving = false
        end
    end)
end

function GenStatus.GetParryingDagger(character)
    local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
    local names = {"Parrying Dagger", "ParryingDagger", "Parry Dagger"}

    for _, container in ipairs({character, backpack}) do
        if container then
            for _, name in ipairs(names) do
                local item = container:FindFirstChild(name)
                if item then
                    return item
                end
            end

            for _, item in ipairs(container:GetChildren()) do
                local lowerName = string.lower(item.Name)
                if item:IsA("Tool")
                    and (string.find(lowerName, "parry", 1, true)
                        or string.find(lowerName, "dagger", 1, true)) then
                    return item
                end
            end
        end
    end
    return nil
end

function GenStatus.GetFastObjectValue(object, name)
    if not object then
        return nil
    end
    local okAttribute, attributeValue = pcall(function()
        return object:GetAttribute(name)
    end)
    if okAttribute and attributeValue ~= nil then
        return attributeValue
    end
    local child = object:FindFirstChild(name)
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

local PALLET_FLAGS = {
    "isDroppingPallet", "isSliding", "isPalletSliding", "isUsingPallet",
    "isInteractingPallet", "DroppingPallet", "SlidingPallet"
}

function GenStatus.IsLocalUsingPallet()
    local character = LocalPlayer.Character
    if not character then
        return false
    end

    local stateObjects = {
        character:FindFirstChild("CheckInterractable"),
        character:FindFirstChild("CheckInteractable"),
        LocalPlayer:FindFirstChild("CheckInterractable"),
        LocalPlayer:FindFirstChild("CheckInteractable"),
        character,
        LocalPlayer
    }

    for _, object in ipairs(stateObjects) do
        if object then
            for _, flag in ipairs(PALLET_FLAGS) do
                if GenStatus.IsTrue(GenStatus.GetFastObjectValue(object, flag)) then
                    return true
                end
            end
        end
    end

    local humanoid = GenStatus.GetHumanoid(character)
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            local trackName = string.lower(track.Name or "")
            local animationName = track.Animation and string.lower(track.Animation.Name or "") or ""
            local combined = trackName .. " " .. animationName
            if string.find(combined, "pallet", 1, true)
                and (string.find(combined, "drop", 1, true)
                    or string.find(combined, "slide", 1, true)
                    or string.find(combined, "use", 1, true)) then
                return true
            end
        end
    end
    return false
end

function GenStatus.UpdatePalletParryPause(forceCheck)
    local now = os.clock()
    if forceCheck or now - Parry.palletCheckAt >= 0.12 then
        local usingPallet = GenStatus.IsLocalUsingPallet()
        if usingPallet and not Parry.palletActionWasActive then
            Parry.pauseUntil = now + 1
        end
        Parry.palletActionWasActive = usingPallet
        Parry.palletBlocked = usingPallet
        Parry.palletCheckAt = now
    end
    return Parry.palletBlocked or now < Parry.pauseUntil
end

function GenStatus.IsKillerFacingLocalPlayer(killerRoot, localRoot)
    if not killerRoot or not localRoot then
        return false
    end
    local toPlayer = localRoot.Position - killerRoot.Position
    local flatToPlayer = Vector3.new(toPlayer.X, 0, toPlayer.Z)
    if flatToPlayer.Magnitude <= 0.05 then
        return true
    end
    local look = killerRoot.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude <= 0.05 then
        return true
    end
    return flatLook.Unit:Dot(flatToPlayer.Unit) >= math.cos(math.rad(PARRY_DIRECTIONAL_ANGLE))
end

-- Detection rules copied from the supplied Hypnosis Auto Parry module.
function GenStatus.IsAttackAnimation(animationTrack)
    if not animationTrack then
        return false
    end
    local trackName = string.lower(animationTrack.Name or "")
    local animation = animationTrack.Animation
    local animationName = animation and string.lower(animation.Name or "") or ""
    local animationId = animation and string.match(tostring(animation.AnimationId), "%d+") or ""

    if animationId == "100014992013740" then
        return true
    end

    local combined = trackName .. " " .. animationName
    for _, word in ipairs({"idle", "walk", "run", "locomotion", "crouch", "jump", "fall"}) do
        if string.find(combined, word, 1, true) then
            return false
        end
    end
    for _, word in ipairs({"vault", "break", "pallet", "carry", "hook", "pickup", "drop"}) do
        if string.find(combined, word, 1, true) then
            return false
        end
    end
    for _, word in ipairs({"attack", "slash", "swing", "m1", "m2", "lunge", "strike", "heavy", "hit", "slice", "chop", "stab"}) do
        if string.find(combined, word, 1, true) then
            return true
        end
    end

    local priority = animationTrack.Priority
    return priority == Enum.AnimationPriority.Action
        or priority == Enum.AnimationPriority.Action2
        or priority == Enum.AnimationPriority.Action3
        or priority == Enum.AnimationPriority.Action4
end

function GenStatus.CanAutoParry(character, humanoid, localRoot)
    if not AUTO_PARRY or not GenStatus.IsLocalInActiveGameTeam() then
        return false
    end
    if not character or not humanoid or not localRoot or humanoid.Health <= 0 then
        return false
    end

    local now = os.clock()
    if Parry.resolving or Parry.permanentCooldown or now < Parry.cooldownUntil then
        return false
    end
    if now - Parry.last < 0.95 or GenStatus.UpdatePalletParryPause() then
        return false
    end

    if CollectionService:HasTag(character, "Silenced")
        or GenStatus.IsTrue(GenStatus.GetFastObjectValue(character, "Trapped"))
        or GenStatus.IsTrue(GenStatus.GetFastObjectValue(LocalPlayer, "IsDead"))
        or GenStatus.IsTrue(GenStatus.GetFastObjectValue(character, "IsCarried"))
        or GenStatus.IsTrue(GenStatus.GetFastObjectValue(character, "IsHooked")) then
        return false
    end

    local interaction = character:FindFirstChild("CheckInterractable")
        or character:FindFirstChild("CheckInteractable")
    if interaction then
        for _, flag in ipairs({
            "isVaulting", "isSliding", "isDroppingPallet",
            "isRepairing", "isHealing", "isUnhooking", "isExiting"
        }) do
            if GenStatus.IsTrue(GenStatus.GetFastObjectValue(interaction, flag)) then
                return false
            end
        end
    end
    return true
end

function GenStatus.IsKillerAttacking(killerCharacter, animator)
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if GenStatus.IsAttackAnimation(track) then
                return true
            end
        end
    end

    for _, flag in ipairs({
        "Attacking", "m1", "M1", "m2", "M2", "Slash", "Slashing", "Swing",
        "AbysswalkerSlashViewmodelLevel", "Lunge", "Lunging", "HeavyAttacking"
    }) do
        if GenStatus.IsTrue(GenStatus.GetFastObjectValue(killerCharacter, flag)) then
            return true
        end
    end
    return false
end

function GenStatus.GetMobileParryButton()
    if Parry.mobileButton and Parry.mobileButton.Parent then
        return Parry.mobileButton
    end
    Parry.mobileButton = nil

    local mobileGui = PlayerGui:FindFirstChild("Survivor-mob")
    local controls = mobileGui and (mobileGui:FindFirstChild("Controls") or mobileGui)
    if not controls then
        return nil
    end
    for _, item in ipairs(controls:GetDescendants()) do
        local itemName = string.lower(item.Name)
        if item:IsA("GuiButton")
            and (string.find(itemName, "parry", 1, true)
                or string.find(itemName, "dagger", 1, true)) then
            Parry.mobileButton = item
            return item
        end
    end
    return nil
end

local VirtualInputManagerForParry
pcall(function()
    VirtualInputManagerForParry = game:GetService("VirtualInputManager")
end)

local CachedInternalParryObject = nil
local InternalParryCacheScanAt = 0

function GenStatus.ExecuteAutoParry(killerCharacter)
    local character = LocalPlayer.Character
    local humanoid = GenStatus.GetHumanoid(character)
    local localRoot = GenStatus.GetRoot(character)
    local killerRoot = GenStatus.GetRoot(killerCharacter)

    if not GenStatus.CanAutoParry(character, humanoid, localRoot)
        or not killerRoot
        or (killerRoot.Position - localRoot.Position).Magnitude > PARRY_RANGE
        or not GenStatus.IsKillerFacingLocalPlayer(killerRoot, localRoot) then
        return
    end

    Parry.last = os.clock()
    Parry.resolving = true

    local daggerTool = GenStatus.GetParryingDagger(character)
    if daggerTool and daggerTool:IsA("Tool") and daggerTool.Parent ~= character then
        pcall(function()
            daggerTool.Parent = character
            if humanoid then
                humanoid:EquipTool(daggerTool)
            end
        end)
    end

    if killerRoot and localRoot then
        pcall(function()
            local flatLook = Vector3.new(killerRoot.Position.X, localRoot.Position.Y, killerRoot.Position.Z)
            localRoot.CFrame = CFrame.lookAt(localRoot.Position, flatLook)
        end)
    end

    -- Resolve the module's internal Parry() once and reuse it instead of scanning getgc on every attack.
    local internalParry = CachedInternalParryObject
    if not internalParry or type(internalParry.Parry) ~= "function" then
        local now = os.clock()
        if InternalParryCacheScanAt == 0 or now - InternalParryCacheScanAt >= 8 then
            InternalParryCacheScanAt = now
            local getgcFunction
            pcall(function() getgcFunction = getgc end)
            if type(getgcFunction) == "function" then
                pcall(function()
                    for _, object in ipairs(getgcFunction(true)) do
                        if type(object) == "table"
                            and type(object.Parry) == "function"
                            and (rawget(object, "parryEvent") or rawget(object, "daggerFolder") or rawget(object, "tool")) then
                            CachedInternalParryObject = object
                            internalParry = object
                            break
                        end
                    end
                end)
            end
        end
    end
    if internalParry and type(internalParry.Parry) == "function" then
        pcall(function()
            internalParry.isParryResolving = false
            internalParry.isParryOnCooldown = false
            internalParry.isParryLocked = false
            internalParry:Parry()
        end)
    end

    local parryRemote = GenStatus.ResolveParryRemote()
    local slowRemote = GenStatus.ResolveSlowRemote()
    pcall(function()
        if parryRemote then
            if parryRemote:IsA("RemoteEvent") then
                parryRemote:FireServer(character)
            elseif parryRemote:IsA("BindableEvent") then
                parryRemote:Fire(character)
            end
        end
        if slowRemote then
            if slowRemote:IsA("RemoteEvent") then
                slowRemote:FireServer(0, 1, 0)
            elseif slowRemote:IsA("BindableEvent") then
                slowRemote:Fire(0, 1, 0)
            end
        end
    end)

    pcall(function()
        if daggerTool and daggerTool:IsA("Tool") then
            daggerTool:Activate()
        end
        local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
        if animator and daggerTool then
            local animationId = daggerTool:GetAttribute("useanim") or "109133187196613"
            local cleanId = string.match(tostring(animationId), "%d+") or "109133187196613"
            local animation = Instance.new("Animation")
            animation.AnimationId = "rbxassetid://" .. cleanId
            local track = animator:LoadAnimation(animation)
            track.Priority = Enum.AnimationPriority.Action4
            track:Play(0.05, 1, 1)
        end
    end)

    local mobileButton = GenStatus.GetMobileParryButton()
    if mobileButton then
        pcall(function()
            mobileButton:Activate()
        end)
        local fireSignal
        pcall(function() fireSignal = firesignal end)
        if type(fireSignal) == "function" then
            local center = mobileButton.AbsolutePosition + (mobileButton.AbsoluteSize / 2)
            local clickInput = {
                UserInputType = Enum.UserInputType.MouseButton1,
                UserInputState = Enum.UserInputState.End,
                KeyCode = Enum.KeyCode.Unknown,
                Position = Vector3.new(center.X, center.Y, 0),
                Delta = Vector3.zero
            }
            pcall(function() fireSignal(mobileButton.MouseButton1Down, center.X, center.Y) end)
            pcall(function() fireSignal(mobileButton.MouseButton1Click) end)
            pcall(function() fireSignal(mobileButton.Activated, clickInput, 1) end)
        end
    end

    if VirtualInputManagerForParry and UserInputService.GamepadEnabled then
        for _, keyCode in ipairs({Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonY}) do
            pcall(function()
                VirtualInputManagerForParry:SendKeyEvent(true, keyCode, false, game)
                task.delay(0.04, function()
                    pcall(function()
                        VirtualInputManagerForParry:SendKeyEvent(false, keyCode, false, game)
                    end)
                end)
            end)
        end
    end

    pcall(function()
        local contextActions = game:GetService("ContextActionService")
        for _, actionName in ipairs({"item", "Item", "parry", "Parry", "Dagger", "dagger"}) do
            pcall(function()
                contextActions:CallFunction(actionName, Enum.UserInputState.Begin, nil)
                task.delay(0.04, function()
                    pcall(function()
                        contextActions:CallFunction(actionName, Enum.UserInputState.End, nil)
                    end)
                end)
            end)
        end
    end)

    task.delay(0.85, function()
        if Session.Alive and Parry.resolving then
            Parry.resolving = false
        end
    end)
end

function GenStatus.BindParryWatcher()
    if not AUTO_PARRY or not GenStatus.IsLocalInActiveGameTeam() then
        GenStatus.DisconnectParryWatcher()
        return
    end

    local killerCharacter, distance = GenStatus.GetNearestKillerCharacter()
    if not killerCharacter or distance > PARRY_RANGE then
        GenStatus.DisconnectParryWatcher()
        return
    end
    if killerCharacter == Parry.killer and Parry.hook then
        return
    end

    GenStatus.DisconnectParryWatcher()
    local humanoid = GenStatus.GetHumanoid(killerCharacter)
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if not animator then
        return
    end

    Parry.killer = killerCharacter
    Parry.hook = animator.AnimationPlayed:Connect(function(animationTrack)
        if GenStatus.IsAttackAnimation(animationTrack) then
            GenStatus.ExecuteAutoParry(killerCharacter)
        end
    end)
end

function GenStatus.UpdateAutoParry()
    if not AUTO_PARRY or not GenStatus.IsLocalInActiveGameTeam() then
        if Parry.hook then
            GenStatus.DisconnectParryWatcher()
        end
        return
    end

    local character = LocalPlayer.Character
    local humanoid = GenStatus.GetHumanoid(character)
    local localRoot = GenStatus.GetRoot(character)
    if not character or not humanoid or not localRoot or humanoid.Health <= 0 then
        return
    end

    local killerCharacter, distance = GenStatus.GetNearestKillerCharacter()
    if not killerCharacter or distance > PARRY_RANGE then
        if Parry.hook then
            GenStatus.DisconnectParryWatcher()
        end
        return
    end

    if killerCharacter ~= Parry.killer or not Parry.hook then
        GenStatus.BindParryWatcher()
    end

    local killerRoot = GenStatus.GetRoot(killerCharacter)
    if not killerRoot or not GenStatus.IsKillerFacingLocalPlayer(killerRoot, localRoot)
        or not GenStatus.CanAutoParry(character, humanoid, localRoot) then
        return
    end

    local killerHumanoid = GenStatus.GetHumanoid(killerCharacter)
    local animator = killerHumanoid and killerHumanoid:FindFirstChildOfClass("Animator")
    if GenStatus.IsKillerAttacking(killerCharacter, animator) then
        GenStatus.ExecuteAutoParry(killerCharacter)
    end
end

function GenStatus.GetEquippedPistol()
    local character = LocalPlayer.Character
    if not character then
        return nil
    end
    local object = character:FindFirstChild(PISTOL_ITEM_NAME)
    if object and (object:IsA("Tool") or object:IsA("Model")) then
        return object
    end
    return nil
end

-- A Mira-X usa exclusivamente a área circular vermelha do próprio HUB.
-- Não procura, seleciona nem segue qualquer botão da interface do jogo.
local MIRAX_ZONE_CENTER_X = 0.78
local MIRAX_ZONE_CENTER_Y = 0.625
local MIRAX_ZONE_RADIUS_SCALE = 0.075

function GenStatus.GetMiraXActivationZone(viewport)
    if not viewport or viewport.X <= 0 or viewport.Y <= 0 then
        return Vector2.zero, 0
    end

    local center = Vector2.new(
        viewport.X * MIRAX_ZONE_CENTER_X,
        viewport.Y * MIRAX_ZONE_CENTER_Y
    )
    local radius = math.min(viewport.X, viewport.Y) * MIRAX_ZONE_RADIUS_SCALE
    return center, radius
end

function GenStatus.IsInsideMobileGunSlot(point, viewport)
    local center, radius = GenStatus.GetMiraXActivationZone(viewport)
    return radius > 0 and (point - center).Magnitude <= radius
end

function GenStatus.IsTouchOnMiraXArea(input)
    local circle = MiraXActivationCircle
    if not circle or not circle.Parent or not circle.Visible then
        return false
    end

    -- Usa exatamente os limites do círculo que está desenhado na tela.
    -- Não testa uma segunda posição com GuiInset: isso criava uma área extra
    -- deslocada que podia coincidir com o botão de correr.
    local point = Vector2.new(input.Position.X, input.Position.Y)
    local size = circle.AbsoluteSize
    if size.X <= 0 or size.Y <= 0 then
        return false
    end
    local center = circle.AbsolutePosition + size * 0.5
    local radius = math.min(size.X, size.Y) * 0.5
    if (point - center).Magnitude > radius then
        return false
    end

    -- Se o toque pertence a um botão de outro ScreenGui (correr, pular etc.),
    -- não permite que ele inicie a mira, mesmo que os controles se sobreponham.
    local ok, hitObjects = pcall(function()
        return PlayerGui:GetGuiObjectsAtPosition(point.X, point.Y)
    end)
    if ok and type(hitObjects) == "table" then
        for _, object in ipairs(hitObjects) do
            if object:IsA("GuiButton") and not object:IsDescendantOf(GUI) then
                return false
            end
        end
    end

    return true
end

function GenStatus.StopMiraX()
    MiraXFireHeld = false
    MiraXTouchInput = nil
    MiraXTargetCache = nil
    MiraXTargetRefreshAt = 0
    if MiraXBound then
        pcall(function()
            RunService:UnbindFromRenderStep(MIRA_X_BIND_NAME)
        end)
        MiraXBound = false
    end
end

function GenStatus.StartMiraX()
    if not MIRA_X_ENABLED or GenStatus.IsLocalKiller() or not GenStatus.IsLocalSurvivor() or not GenStatus.GetEquippedPistol() then
        return
    end

    MiraXFireHeld = true
    if MiraXBound then
        return
    end

    MiraXBound = true
    MiraXTargetCache = nil
    MiraXTargetRefreshAt = 0
    RunService:BindToRenderStep(MIRA_X_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
        if not Session.Alive or not MIRA_X_ENABLED or GenStatus.IsLocalKiller()
            or not GenStatus.IsLocalSurvivor() or not MiraXFireHeld or not GenStatus.GetEquippedPistol() then
            GenStatus.StopMiraX()
            return
        end

        local now = os.clock()
        if now >= MiraXTargetRefreshAt or not MiraXTargetCache or not MiraXTargetCache.Parent then
            MiraXTargetCache = GenStatus.GetNearestKillerCharacter()
            MiraXTargetRefreshAt = now + 0.12
        end
        local killerCharacter = MiraXTargetCache
        local camera = Workspace.CurrentCamera
        if not killerCharacter or not camera then
            return
        end

        -- Mira no centro da hitbox do assassino; se o jogo não expuser
        -- uma peça chamada Hitbox, usa o centro da caixa do personagem.
        local hitbox
        for _, object in ipairs(killerCharacter:GetDescendants()) do
            if object:IsA("BasePart") and string.find(string.lower(object.Name), "hitbox", 1, true) then
                hitbox = object
                break
            end
        end

        local aimPosition
        if hitbox then
            aimPosition = hitbox.Position
        else
            local okBounds, boundsCFrame = pcall(function()
                local boxCFrame = killerCharacter:GetBoundingBox()
                return boxCFrame
            end)
            if okBounds and boundsCFrame then
                aimPosition = boundsCFrame.Position
            end
        end

        if not aimPosition then
            local root = killerCharacter:FindFirstChild("HumanoidRootPart")
            if not root or not root:IsA("BasePart") then
                return
            end
            aimPosition = root.Position
        end

        -- A direção vai diretamente da câmera ao centro da hitbox.
        local cameraPosition = camera.CFrame.Position
        local direction = aimPosition - cameraPosition
        if direction.Magnitude > 0 then
            camera.CFrame = CFrame.lookAt(
                cameraPosition,
                aimPosition,
                camera.CFrame.UpVector
            )
        end
    end)
end

function GenStatus.SetMiraX(enabled)
    MIRA_X_ENABLED = enabled == true
    SaveHubSetting("MIRA_X_ENABLED", MIRA_X_ENABLED)
    if not MIRA_X_ENABLED or GenStatus.IsLocalKiller() or not GenStatus.IsLocalSurvivor() then
        GenStatus.StopMiraX()
    end
    if UpdateMiraXActivationCircle then
        pcall(UpdateMiraXActivationCircle)
    end
end

function GenStatus.SetAutoParry(enabled)
    AUTO_PARRY = enabled
    SaveHubSetting("AUTO_PARRY", AUTO_PARRY)
    if enabled then
        Parry.resolving = false
        Parry.permanentCooldown = false
        Parry.cooldownUntil = 0
        GenStatus.ConnectParryResultWatcher()
        GenStatus.BindParryWatcher()
    else
        GenStatus.DisconnectParryWatcher()
        GenStatus.DisconnectParryResultWatcher()
        Parry.resolving = false
        Parry.permanentCooldown = false
        Parry.cooldownUntil = 0
    end
end

-- O círculo vermelho é a única área que inicia a Mira-X. A posição é testada
-- diretamente, sem buscar botões e sem deixar o overlay bloquear os controles do jogo.
GenStatus.TrackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
    if gameProcessedEvent then
        return
    end
    if input.UserInputType ~= Enum.UserInputType.Touch
        and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
        return
    end
    if not MIRA_X_ENABLED or GenStatus.IsLocalKiller() or not GenStatus.IsLocalSurvivor()
        or not GenStatus.GetEquippedPistol() then
        return
    end
    if GenStatus.IsTouchOnMiraXArea(input) then
        MiraXTouchInput = input
        GenStatus.StartMiraX()
    end
end))

GenStatus.TrackConnection(UserInputService.InputEnded:Connect(function(input)
    if MiraXTouchInput == input then
        GenStatus.StopMiraX()
    end
end))

GenStatus.TrackConnection(UserInputService.WindowFocusReleased:Connect(GenStatus.StopMiraX))

table.insert(Session.CleanupCallbacks, function()
    GenStatus.StopMiraX()
    GenStatus.DisconnectParryWatcher()
    GenStatus.DisconnectParryResultWatcher()
end)

function GenStatus.IsLocalPlayerChased()
    local character = LocalPlayer.Character
    local humanoid = GenStatus.GetHumanoid(character)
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
                if GenStatus.IsTrue(GenStatus.GetObjectValue(object, flagName)) then
                    return true
                end
            end
        end
    end

    return false
end

function GenStatus.IsInKillerArea()
    local _, distance = GenStatus.GetNearestKiller()
    return GenStatus.IsLocalPlayerChased() or distance <= KILLER_ZONE_DISTANCE
end

function GenStatus.IsBeingChasedOrNearKiller()
    if not GenStatus.IsLocalSurvivor() then
        return false
    end
    local _, distance = GenStatus.GetNearestKiller()
    return GenStatus.IsLocalPlayerChased() or distance <= KILLER_ALERT_DISTANCE
end

function GenStatus.CreateKillerWarning(character)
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

    local adornee = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head") or GenStatus.GetRoot(character)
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
function GenStatus.UpdateKillerWarning()
    local character = LocalPlayer.Character
    if character ~= WarningCharacter or not WarningBillboard or not WarningBillboard.Parent then
        GenStatus.CreateKillerWarning(character)
    end
    if not WarningBillboard or not WarningBillboard.Parent then
        return
    end
    local active = GenStatus.IsBeingChasedOrNearKiller()
    WarningBillboard.Enabled = active
end

function GenStatus.SetModelHighlight(storage, object, name, color, fillTransparency)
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

function GenStatus.HasTrapIdentifier(object)
    if not object then
        return false
    end

    local lowerName = string.lower(object.Name or "")
    if string.find(lowerName, "trap", 1, true)
        or string.find(lowerName, "snare", 1, true)
        or string.find(lowerName, "beartrap", 1, true) then
        return true
    end

    for _, tag in ipairs({"ButcherTrap", "SlasherTrap", "BearTrap", "Trap"}) do
        if CollectionService:HasTag(object, tag) then
            return true
        end
    end

    for _, attribute in ipairs({"IsButcherTrap", "ButcherTrap", "IsTrap", "Trap"}) do
        if GenStatus.IsTrue(GenStatus.GetObjectValue(object, attribute)) then
            return true
        end
    end

    for _, attribute in ipairs({"TrapType", "Type", "OwnerRole"}) do
        local value = GenStatus.GetObjectValue(object, attribute)
        if type(value) == "string" then
            local normalized = string.lower(value)
            if string.find(normalized, "butcher", 1, true)
                or string.find(normalized, "trap", 1, true)
                or string.find(normalized, "bear", 1, true) then
                return true
            end
        end
    end

    return false
end

function GenStatus.IsButcherTrapObject(object)
    if not object or not (object:IsA("Model") or object:IsA("BasePart")) then
        return false
    end

    -- Evita criar ESP duplicado em cada peça de uma armadilha que já tem Model.
    if object:IsA("BasePart") then
        local ancestor = object.Parent
        while ancestor and ancestor ~= Workspace do
            if ancestor:IsA("Model") and GenStatus.HasTrapIdentifier(ancestor) then
                return false
            end
            ancestor = ancestor.Parent
        end
    end

    return GenStatus.HasTrapIdentifier(object)
end

function GenStatus.RemoveTrapEffect(trap)
    local effect = TrapEffects[trap]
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

    TrapEffects[trap] = nil
end

function GenStatus.ClearTrapEffects()
    for trap in pairs(TrapEffects) do
        GenStatus.RemoveTrapEffect(trap)
    end
end

function GenStatus.EnsureTrapEffect(trap)
    local effect = TrapEffects[trap]
    if effect
        and effect.Highlight and effect.Highlight.Parent
        and effect.Billboard and effect.Billboard.Parent then
        return effect
    end

    GenStatus.RemoveTrapEffect(trap)

    local adornee = GenStatus.FindAdornee(trap)
    if not adornee then
        return nil
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "MiauButcherTrapESP"
    highlight.Adornee = trap
    highlight.FillColor = Color3.fromRGB(255, 65, 65)
    highlight.OutlineColor = Color3.fromRGB(255, 35, 35)
    highlight.FillTransparency = 0.86
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = trap

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "MiauButcherTrapWarning"
    billboard.Adornee = adornee
    billboard.Size = UDim2.fromOffset(66, 42)
    billboard.StudsOffset = Vector3.new(0, 2.6, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = TRAP_ESP_RANGE + 15
    billboard.Parent = PlayerGui

    local label = Instance.new("TextLabel")
    label.Name = "TrapWarningText"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = "‼️"
    label.TextColor3 = Color3.fromRGB(255, 35, 35)
    label.TextStrokeTransparency = 0
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.Font = Enum.Font.GothamBlack
    label.TextScaled = true
    label.Parent = billboard

    effect = {Highlight = highlight, Billboard = billboard}
    TrapEffects[trap] = effect
    return effect
end

function GenStatus.UpdateTrapESP()
    if not LIMINAR then
        GenStatus.ClearTrapEffects()
        return
    end

    local localRoot = GenStatus.GetRoot(LocalPlayer.Character)
    local closeTraps = {}

    if localRoot then
        for _, trap in ipairs(CachedButcherTraps) do
            if trap and trap.Parent then
                local trapPart = GenStatus.FindAdornee(trap)
                if trapPart and (trapPart.Position - localRoot.Position).Magnitude <= TRAP_ESP_RANGE then
                    closeTraps[trap] = true
                    GenStatus.EnsureTrapEffect(trap)
                end
            end
        end
    end

    for trap in pairs(TrapEffects) do
        if not closeTraps[trap] or not trap.Parent then
            GenStatus.RemoveTrapEffect(trap)
        end
    end
end

function GenStatus.UpdateLiminar()
    if not LIMINAR then
        GenStatus.ClearHighlightTable(LiminarHighlights)
        GenStatus.ClearTrapEffects()
        return
    end

    -- Paletas e janelas continuam aparecendo apenas quando o sobrevivente
    -- está perto/em perseguição pelo assassino.
    if GenStatus.IsBeingChasedOrNearKiller() then
        local stillPresent = {}
        for _, object in ipairs(CachedObstacles) do
            if object and object.Parent then
                local lowerName = string.lower(object.Name)
                if string.find(lowerName, "window", 1, true)
                    or string.find(lowerName, "pallet", 1, true) then
                    stillPresent[object] = true
                    GenStatus.SetModelHighlight(LiminarHighlights, object, "MiauLiminar", Color3.fromRGB(255, 65, 65), 0.88)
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
    else
        GenStatus.ClearHighlightTable(LiminarHighlights)
    end

    -- O ícone ‼️ da armadilha é ativado pela proximidade do próprio jogador
    -- com a armadilha, sem depender da distância até o assassino.
    GenStatus.UpdateTrapESP()
end

function GenStatus.CopyGeneratorCache()
    local copy = {}
    for index, generator in ipairs(SharedGeneratorCache) do
        copy[index] = generator
    end
    return copy
end

local GENERATOR_PROGRESS_FIELDS = {
    "RepairProgress", "Progress", "GeneratorProgress", "GenProgress",
    "RepairPercent", "ProgressPercent", "Percentage", "Percent"
}

function GenStatus.IsGeneratorCandidate(object)
    if not object or not (object:IsA("Model") or object:IsA("BasePart")) then
        return false
    end

    local lowerName = string.lower(object.Name or "")
    if lowerName == "generator" or CollectionService:HasTag(object, "Generator") then
        return true
    end

    -- Detecta também modelos renomeados que exponham um valor de progresso
    -- diretamente como atributo ou filho; evita varrer recursivamente cada peça.
    for _, fieldName in ipairs(GENERATOR_PROGRESS_FIELDS) do
        local ok, attributeValue = pcall(function()
            return object:GetAttribute(fieldName)
        end)
        if ok and attributeValue ~= nil then
            return true
        end
        if object:FindFirstChild(fieldName) then
            return true
        end
    end
    return false
end

function GenStatus.GetGeneratorOwner(object)
    if object and object:IsA("BasePart") then
        -- Se o próprio ponto tiver progresso, mantenha-o como referência.
        for _, fieldName in ipairs(GENERATOR_PROGRESS_FIELDS) do
            if GenStatus.GetObjectValue(object, fieldName) ~= nil then
                return object
            end
        end
        local ancestor = object.Parent
        while ancestor and ancestor ~= Workspace do
            if ancestor:IsA("Model") then
                return ancestor
            end
            ancestor = ancestor.Parent
        end
    end
    return object
end

function GenStatus.GetGeneratorValue(generator, fieldName)
    local current = generator
    while current and current ~= Workspace do
        local value = GenStatus.GetObjectValue(current, fieldName)
        if value ~= nil then
            return value
        end
        current = current.Parent
    end
    return nil
end

function GenStatus.GetMapGenerators(forceRefresh)
    local now = os.clock()
    if not forceRefresh and SharedGeneratorCacheAt > 0
        and now - SharedGeneratorCacheAt < GENERATOR_CACHE_SECONDS then
        return GenStatus.CopyGeneratorCache()
    end

    local result = {}
    local seen = {}
    local function addGenerator(object, forcedTag)
        if not object or seen[object] then
            return
        end
        if not (object:IsA("Model") or object:IsA("BasePart")) then
            return
        end
        if not object:IsDescendantOf(Workspace) then
            return
        end
        if forcedTag or GenStatus.IsGeneratorCandidate(object) then
            local owner = GenStatus.GetGeneratorOwner(object)
            if owner and owner:IsDescendantOf(Workspace) and not seen[owner] then
                seen[owner] = true
                table.insert(result, owner)
            end
        end
    end

    -- Different modes expose the generator either by its own tag or by a
    -- tagged interaction point parented to the generator model.
    for _, object in ipairs(CollectionService:GetTagged("Generator")) do
        addGenerator(object, true)
    end
    for _, point in ipairs(CollectionService:GetTagged("GeneratorPoint")) do
        if point:IsA("BasePart") and point.Parent then
            addGenerator(point.Parent, true)
        end
    end
    -- Fallbacks retain support for versions that expose the generator by name or progress value.
    for _, object in ipairs(Workspace:GetDescendants()) do
        addGenerator(object)
    end

    SharedGeneratorCache = result
    SharedGeneratorCacheAt = now
    return GenStatus.CopyGeneratorCache()
end

function GenStatus.ReadGeneratorProgress(generator)
    for _, fieldName in ipairs(GENERATOR_PROGRESS_FIELDS) do
        local value = GenStatus.GetGeneratorValue(generator, fieldName)
        if type(value) == "string" then
            value = tonumber(value)
        end
        if type(value) == "number" then
            if value > 0 and value <= 1 then
                value = value * 100
            end
            return math.clamp(value, 0, 100)
        end
    end
    return nil
end

function GenStatus.IsGeneratorComplete(generator, progress)
    return (progress ~= nil and progress >= 100)
        or GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "Completed"))
        or GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "IsCompleted"))
        or GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "Finished"))
end

function GenStatus.IsGeneratorBroken(generator)
    return GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "IsBroken"))
        or GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "Broken"))
        or GenStatus.IsTrue(GenStatus.GetGeneratorValue(generator, "GeneratorBroken"))
end

function GenStatus.IsLocalPlayerNear(object, maxDistance)
    local localRoot = GenStatus.GetRoot(LocalPlayer.Character)
    local objectRoot = GenStatus.FindAdornee(object)
    if not localRoot or not objectRoot then
        return false
    end
    return (localRoot.Position - objectRoot.Position).Magnitude <= maxDistance
end

function GenStatus.RemoveGeneratorEffect(generator)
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

function GenStatus.EnsureGeneratorEffect(generator)
    local effect = GeneratorEffects[generator]
    if effect and effect.Highlight and effect.Highlight.Parent then
        return effect
    end

    GenStatus.RemoveGeneratorEffect(generator)
    local adornee = GenStatus.FindAdornee(generator)
    if not adornee then
        return nil
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "MiauGenESP"
    highlight.Adornee = generator
    highlight.FillTransparency = 0.90
    highlight.OutlineTransparency = 0.03
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = generator

    effect = {Highlight = highlight}
    GeneratorEffects[generator] = effect
    return effect
end

function GenStatus.ClearGeneratorEffects()
    for generator in pairs(GeneratorEffects) do
        GenStatus.RemoveGeneratorEffect(generator)
    end
end

function GenStatus.IsLocalRepairingGenerator()
    local character = LocalPlayer.Character
    if not character then
        GenStatus.LocalRepairLastSeen = 0
        return false
    end

    -- O jogo usa CheckInterractable.isRepairing. Procura os nomes conhecidos
    -- somente dentro do Player/Character local; nunca usa o contador global.
    local repairFlags = {
        "isRepairing", "IsRepairing", "Repairing",
        "isRepairingGenerator", "IsRepairingGenerator", "RepairingGenerator",
        "RepairingGen", "IsRepairingGen"
    }
    local function hasLocalRepairFlag(root)
        if not root then return false end
        local objects = {root}
        local ok, descendants = pcall(function() return root:GetDescendants() end)
        if ok then
            for _, descendant in ipairs(descendants) do
                table.insert(objects, descendant)
            end
        end
        for _, object in ipairs(objects) do
            for _, flagName in ipairs(repairFlags) do
                if GenStatus.IsTrue(GenStatus.GetObjectValue(object, flagName)) then
                    return true
                end
            end
            local lowerName = string.lower(object.Name or "")
            if (lowerName == "isrepairing" or lowerName == "repairing")
                and object:IsA("ValueBase") and GenStatus.IsTrue(object.Value) then
                return true
            end
        end
        return false
    end

    local interaction = character:FindFirstChild("CheckInterractable")
        or character:FindFirstChild("CheckInteractable")
    local localActive = hasLocalRepairFlag(character)
        or hasLocalRepairFlag(interaction)
        or hasLocalRepairFlag(LocalPlayer)

    -- Extra fallback: a visible skillcheck belongs to this client's PlayerGui.
    -- It only counts as generator repair when the local character is beside an
    -- unfinished generator, so another player's repair cannot trigger it.
    if not localActive and GenStatus.FindSkillCheck then
        local check
        local okCheck = pcall(function()
            check = GenStatus.FindSkillCheck()
        end)
        if okCheck and check and check.Visible and GenStatus.GuiIsVisible(check) then
            local generators = GenStatus.GetMapGenerators(false)
            for _, generator in ipairs(generators) do
                if generator and generator.Parent then
                    local progress = GenStatus.ReadGeneratorProgress(generator)
                    if not GenStatus.IsGeneratorComplete(generator, progress)
                        and GenStatus.IsLocalPlayerNear(generator, 18) then
                        localActive = true
                        break
                    end
                end
            end
        end
    end

    -- Remember a very short client-local pulse in case the game's interaction
    -- flag flickers during skillcheck UI transitions.
    local now = os.clock()
    if localActive then
        GenStatus.LocalRepairLastSeen = now + 0.8
    end
    return now <= (GenStatus.LocalRepairLastSeen or 0)
end

local VirtualInputManager
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local TouchID = 8822
local ActionPath = "Survivor-mob.Controls.action.check"

function GenStatus.GuiIsVisible(object)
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

function GenStatus.GetActionTarget()
    local current = PlayerGui
    for segment in string.gmatch(ActionPath, "[^%.]+") do
        current = current and current:FindFirstChild(segment)
    end
    return current
end

function GenStatus.TriggerMobileButton()
    local button = GenStatus.GetActionTarget()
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

function GenStatus.SendSkillCheckInput()
    if GenStatus.TriggerMobileButton() then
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

function GenStatus.StopSkillCheck()
    if SkillHeartbeatConnection then
        pcall(function()
            SkillHeartbeatConnection:Disconnect()
        end)
        SkillHeartbeatConnection = nil
    end
    SkillTriggered = false
    SkillCurrentCheck = nil
end

function GenStatus.FindSkillCheck()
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
                        if candidate.Visible and GenStatus.GuiIsVisible(candidate) then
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

function GenStatus.StartSkillCheck(check, line, goal, token)
    GenStatus.StopSkillCheck()
    SkillCurrentCheck = check

    SkillHeartbeatConnection = RunService.Heartbeat:Connect(function()
        if not Session.Alive or not AUTO_SKILLCHECK or token ~= SkillInitToken then
            GenStatus.StopSkillCheck()
            return
        end

        if not check.Parent or not line.Parent or not goal.Parent then
            GenStatus.StopSkillCheck()
            return
        end

        if not check.Visible or not GenStatus.GuiIsVisible(check) then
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
            GenStatus.SendSkillCheckInput()
        elseif not inPerfectZone then
            SkillTriggered = false
        end
    end)

    GenStatus.TrackConnection(SkillHeartbeatConnection)
end

function GenStatus.InitializeSkillCheck()
    GenStatus.StopSkillCheck()
    SkillInitToken = SkillInitToken + 1
    local token = SkillInitToken

    if not AUTO_SKILLCHECK then
        return
    end

    task.spawn(function()
        while Session.Alive and AUTO_SKILLCHECK and token == SkillInitToken do
            local activeCheck = SkillCurrentCheck
            local alreadyRunning = activeCheck
                and activeCheck.Parent
                and SkillHeartbeatConnection
                and activeCheck.Visible
                and GenStatus.GuiIsVisible(activeCheck)

            if not alreadyRunning then
                local check, line, goal = GenStatus.FindSkillCheck()
                if check and check.Visible and GenStatus.GuiIsVisible(check) then
                    if SkillCurrentCheck ~= check or not SkillHeartbeatConnection then
                        GenStatus.StartSkillCheck(check, line, goal, token)
                    end
                elseif SkillHeartbeatConnection then
                    GenStatus.StopSkillCheck()
                end
            end

            -- Heartbeat continua cuidando da precisão; esta tarefa só procura uma UI nova.
            task.wait(0.12)
        end
    end)
end

function GenStatus.UpdateObstacleCache()
    local obstacles = {}
    local traps = {}

    for _, object in ipairs(Workspace:GetDescendants()) do
        local lowerName = string.lower(object.Name)
        if (string.find(lowerName, "window", 1, true)
            or string.find(lowerName, "vault", 1, true)
            or string.find(lowerName, "pallet", 1, true))
            and (object:IsA("Model") or object:IsA("BasePart")) then
            table.insert(obstacles, object)
        end

        if GenStatus.IsButcherTrapObject(object) then
            table.insert(traps, object)
        end
    end

    CachedObstacles = obstacles
    CachedButcherTraps = traps
    ObstacleCacheReady = true
end

table.insert(Session.CleanupCallbacks, function()
    GenStatus.StopSkillCheck()
    GenStatus.ClearHighlightTable(PlayerHighlights)
    GenStatus.ClearHighlightTable(LiminarHighlights)
    GenStatus.ClearTrapEffects()
    GenStatus.ClearGeneratorEffects()
    if WarningBillboard then
        pcall(function()
            WarningBillboard:Destroy()
        end)
        WarningBillboard = nil
    end
end)

function GenStatus.SetButtonState(button, title, enabled)
    button.Text = title .. "  |  " .. (enabled and "ON" or "OFF")
    button.BackgroundColor3 = enabled and Color3.fromRGB(34, 105, 69) or Color3.fromRGB(43, 43, 55)
end

function GenStatus.CreateRounded(parent, radius)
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

-- Indicador visual da área circular de ativação da Mira-X.
MiraXActivationCircle = Instance.new("Frame")
MiraXActivationCircle.Name = "MiraXActivationArea"
MiraXActivationCircle.AnchorPoint = Vector2.new(0.5, 0.5)
MiraXActivationCircle.BackgroundColor3 = Color3.fromRGB(255, 65, 65)
MiraXActivationCircle.BackgroundTransparency = 0.9
MiraXActivationCircle.BorderSizePixel = 0
MiraXActivationCircle.Active = false
MiraXActivationCircle.Selectable = false
MiraXActivationCircle.Visible = false
MiraXActivationCircle.ZIndex = 90000
MiraXActivationCircle.Parent = GUI

local MiraXActivationCorner = Instance.new("UICorner")
MiraXActivationCorner.CornerRadius = UDim.new(1, 0)
MiraXActivationCorner.Parent = MiraXActivationCircle

MiraXActivationStroke = Instance.new("UIStroke")
MiraXActivationStroke.Color = Color3.fromRGB(255, 55, 55)
MiraXActivationStroke.Thickness = 3
MiraXActivationStroke.Transparency = 0.05
MiraXActivationStroke.Parent = MiraXActivationCircle

UpdateMiraXActivationCircle = function()
    if not MiraXActivationCircle or not MiraXActivationCircle.Parent then
        return
    end

    if not MIRA_X_ENABLED or GenStatus.IsLocalKiller() or not GenStatus.IsLocalSurvivor() then
        MiraXActivationCircle.Visible = false
        GenStatus.StopMiraX()
        return
    end

    local camera = Workspace.CurrentCamera
    if not camera then
        MiraXActivationCircle.Visible = false
        return
    end

    local center, radius = GenStatus.GetMiraXActivationZone(camera.ViewportSize)
    MiraXActivationCircle.Position = UDim2.fromOffset(center.X, center.Y)
    MiraXActivationCircle.Size = UDim2.fromOffset(radius * 2, radius * 2)
    MiraXActivationCircle.Visible = radius > 0
end

function GenStatus.WatchMiraXCamera(camera)
    if camera then
        GenStatus.TrackConnection(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            pcall(UpdateMiraXActivationCircle)
        end))
    end
    -- Protege a inicialização: o ícone do gato e o restante da UI não dependem
    -- da detecção do botão móvel da Mira-X.
    pcall(UpdateMiraXActivationCircle)
end

GenStatus.WatchMiraXCamera(Workspace.CurrentCamera)
GenStatus.TrackConnection(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    GenStatus.WatchMiraXCamera(Workspace.CurrentCamera)
end))

do
-- HUD combinada GENSTATUS: três geradores, centralizados no topo.
GenStatus.Panel = Instance.new("Frame")
GenStatus.Panel.Name = "MiauGenStatusPanel"
GenStatus.Panel.AnchorPoint = Vector2.new(0.5, 0)
GenStatus.Panel.Position = UDim2.new(0.5, 0, 0, 36)
GenStatus.Panel.Size = UDim2.fromOffset(135, 34)
GenStatus.Panel.BackgroundTransparency = 1
GenStatus.Panel.BorderSizePixel = 0
GenStatus.Panel.Visible = false
GenStatus.Panel.ZIndex = 1005
GenStatus.Panel.Parent = GUI

GenStatus.Slots = {}
GenStatus.Selected = nil

function GenStatus.CreateGeneratorHudIcon(parent, slotIndex)
    -- Ícone vetorial reserva: permanece visível mesmo se o Roblox não carregar
    -- o asset de imagem no dispositivo/executor.
    local fallback = Instance.new("Frame")
    fallback.Name = "GeneratorIconFallback" .. tostring(slotIndex)
    fallback.AnchorPoint = Vector2.new(0.5, 0)
    fallback.Position = UDim2.new(0.5, 0, 0, 0.5)
    fallback.Size = UDim2.fromOffset(22, 14)
    fallback.BackgroundTransparency = 1
    fallback.BorderSizePixel = 0
    fallback.ZIndex = 1007
    fallback.Parent = parent

    local function addPiece(name, x, y, width, height, color)
        local piece = Instance.new("Frame")
        piece.Name = name
        piece.Position = UDim2.fromOffset(x, y)
        piece.Size = UDim2.fromOffset(width, height)
        piece.BackgroundColor3 = color or Color3.fromRGB(245, 245, 248)
        piece.BorderSizePixel = 0
        piece.ZIndex = 1007
        piece.Parent = fallback
        return piece
    end

    local body = addPiece("GeneratorBody", 5, 4, 12, 7)
    body.BackgroundTransparency = 1
    local bodyCorner = Instance.new("UICorner")
    bodyCorner.CornerRadius = UDim.new(0, 1)
    bodyCorner.Parent = body
    local bodyStroke = Instance.new("UIStroke")
    bodyStroke.Color = Color3.fromRGB(245, 245, 248)
    bodyStroke.Thickness = 1.2
    bodyStroke.Parent = body
    addPiece("GeneratorTop", 9, 1, 5, 3)
    addPiece("GeneratorExhaust", 13, 0, 2, 2)
    addPiece("GeneratorLeftLeg", 7, 10, 2, 3)
    addPiece("GeneratorRightLeg", 14, 10, 2, 3)
    addPiece("GeneratorSide", 2, 6, 3, 2)

    local icon = Instance.new("ImageLabel")
    icon.Name = "GeneratorIcon" .. tostring(slotIndex)
    icon.AnchorPoint = Vector2.new(0.5, 0)
    icon.Position = UDim2.new(0.5, 0, 0, 0.5)
    icon.Size = UDim2.fromOffset(22, 14)
    icon.BackgroundTransparency = 1
    icon.BorderSizePixel = 0
    icon.Image = "rbxassetid://91755968666622"
    icon.ImageTransparency = 0.2
    icon.ScaleType = Enum.ScaleType.Fit
    icon.ZIndex = 1008
    icon.Parent = parent

    task.spawn(function()
        pcall(function()
            ContentProvider:PreloadAsync({icon})
        end)
        local loaded = false
        pcall(function()
            loaded = icon.IsLoaded
        end)
        if icon.Parent and loaded then
            fallback.Visible = false
        end
    end)

    return icon, fallback
end

for slotIndex = 1, 3 do
    local slot = Instance.new("Frame")
    slot.Name = "GeneratorSlot" .. tostring(slotIndex)
    slot.Position = UDim2.fromOffset(2 + (slotIndex - 1) * 43.5, 0)
    slot.Size = UDim2.fromOffset(39.5, 33)
    slot.BackgroundTransparency = 1
    slot.BorderSizePixel = 0
    slot.ZIndex = 1006
    slot.Parent = GenStatus.Panel

    local generatorIcon, generatorIconFallback = GenStatus.CreateGeneratorHudIcon(slot, slotIndex)

    local percent = Instance.new("TextLabel")
    percent.Name = "Percent"
    percent.Position = UDim2.fromOffset(0, 14.5)
    percent.Size = UDim2.fromOffset(39.5, 12)
    percent.BackgroundTransparency = 1
    percent.Text = "--%"
    percent.TextColor3 = Color3.fromRGB(245, 245, 248)
    percent.TextSize = 9
    percent.Font = Enum.Font.GothamMedium
    percent.TextXAlignment = Enum.TextXAlignment.Center
    percent.ZIndex = 1007
    percent.Parent = slot

    local progressBack = Instance.new("Frame")
    progressBack.Name = "ProgressLineBack"
    progressBack.AnchorPoint = Vector2.new(0.5, 0)
    progressBack.Position = UDim2.new(0.5, 0, 0, 28.5)
    progressBack.Size = UDim2.fromOffset(26, 1)
    progressBack.BackgroundColor3 = Color3.fromRGB(110, 115, 125)
    progressBack.BackgroundTransparency = 0.55
    progressBack.BorderSizePixel = 0
    progressBack.ZIndex = 1007
    progressBack.Parent = slot

    local progressLine = Instance.new("Frame")
    progressLine.Name = "ProgressLine"
    progressLine.Size = UDim2.fromScale(0, 1)
    progressLine.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
    progressLine.BorderSizePixel = 0
    progressLine.ZIndex = 1008
    progressLine.Parent = progressBack

    GenStatus.Slots[slotIndex] = {
        Frame = slot,
        Icon = generatorIcon,
        FallbackIcon = generatorIconFallback,
        Percent = percent,
        ProgressLine = progressLine,
        Generator = nil,
        Progress = nil
    }
end

for _, edge in ipairs({
    {Name = "LeftHudLine", X = 0},
    {Name = "RightHudLine", X = 125}
}) do
    local line = Instance.new("Frame")
    line.Name = edge.Name
    line.Position = UDim2.fromOffset(edge.X, 7)
    line.Size = UDim2.fromOffset(10, 0.5)
    line.BackgroundColor3 = Color3.fromRGB(190, 194, 205)
    line.BackgroundTransparency = 0.58
    line.BorderSizePixel = 0
    line.ZIndex = 1006
    line.Parent = GenStatus.Panel
end

for dividerIndex = 1, 2 do
    local divider = Instance.new("Frame")
    divider.Name = "GeneratorDivider" .. tostring(dividerIndex)
    divider.Position = UDim2.fromOffset(44.5 + (dividerIndex - 1) * 43.5, 2.5)
    divider.Size = UDim2.fromOffset(0.5, 27.5)
    divider.BackgroundColor3 = Color3.fromRGB(190, 194, 205)
    divider.BackgroundTransparency = 0.58
    divider.BorderSizePixel = 0
    divider.ZIndex = 1006
    divider.Parent = GenStatus.Panel
end

local GEN_KILLER_COLORS = {
    Color3.fromRGB(255, 62, 62),
    Color3.fromRGB(255, 151, 48),
    Color3.fromRGB(105, 220, 112)
}
local GEN_SURVIVOR_COLORS = {
    Color3.fromRGB(105, 225, 125),
    Color3.fromRGB(76, 165, 255),
    Color3.fromRGB(181, 118, 255)
}
local GEN_OTHER_SURVIVOR_COLOR = Color3.fromRGB(255, 145, 0)
local GEN_REPAIRING_COLOR = Color3.fromRGB(245, 245, 245)

function GenStatus.SetEnabled(enabled)
    GENSTATUS = enabled == true
    SaveHubSetting("GENSTATUS", GENSTATUS)
    if GENSTATUS then
        GenStatus.CachedGenerators = GenStatus.GetMapGenerators(true)
        return
    end
    if not GENSTATUS then
        GenStatus.Panel.Visible = false
        table.clear(GenStatus.CachedGenerators)
        table.clear(GeneratorProgressState)
        table.clear(GeneratorBrokenState)
        table.clear(GeneratorBrokenExpiry)
        GeneratorRevealExpiry = 0
        GenStatus.RevealCooldownUntil = 0
        GenStatus.Selected = nil
        for _, slot in ipairs(GenStatus.Slots) do
            slot.Generator = nil
            slot.Progress = nil
            slot.Frame.Visible = false
        end
        GenStatus.ClearGeneratorEffects()
    end
end

function GenStatus.Update(refreshCache)
    if not GENSTATUS then
        GenStatus.Panel.Visible = false
        return
    end

    local isKiller = GenStatus.IsLocalKiller()
    local isSurvivor = not isKiller and GenStatus.IsLocalSurvivor()
    if not isSurvivor then
        GenStatus.Panel.Visible = false
        GenStatus.ClearGeneratorEffects()
        return
    end

    -- A HUD só aparece enquanto ESTE jogador está reparando um gerador.
    -- O contador global de reparadores nunca é usado para ativar o GENSTATUS.
    local repairing = GenStatus.IsLocalRepairingGenerator()
    GenStatus.Panel.Visible = repairing

    if refreshCache or #GenStatus.CachedGenerators == 0 then
        GenStatus.CachedGenerators = GenStatus.GetMapGenerators(refreshCache or #GenStatus.CachedGenerators == 0)
    end

    local now = os.clock()
    local ranked = {}
    local incomplete = {}
    local aliveSet = {}

    for _, generator in ipairs(GenStatus.CachedGenerators) do
        if generator and generator.Parent then
            aliveSet[generator] = true
            local progress = GenStatus.ReadGeneratorProgress(generator)
            -- O jogo usa RepairProgress; em modos que só expõem o objeto/tag,
            -- manter o gerador na HUD como 0% em vez de esconder o ícone.
            if progress == nil then progress = 0 end
            local complete = GenStatus.IsGeneratorComplete(generator, progress)
            local broken = GenStatus.IsGeneratorBroken(generator)
            local previousProgress = GeneratorProgressState[generator]
            local wasBroken = GeneratorBrokenState[generator]

            if progress ~= nil then
                GeneratorProgressState[generator] = progress
            end
            if broken and wasBroken ~= true and not complete then
                GeneratorBrokenExpiry[generator] = now + 8
            end
            GeneratorBrokenState[generator] = broken

            if not complete then
                table.insert(incomplete, {Generator = generator, Progress = progress})
                if progress ~= nil then
                    table.insert(ranked, {Generator = generator, Progress = progress})
                end
            else
                GenStatus.RemoveGeneratorEffect(generator)
                GeneratorBrokenExpiry[generator] = nil
            end
        end
    end

    for generator in pairs(GeneratorProgressState) do
        if not aliveSet[generator] then
            GeneratorProgressState[generator] = nil
            GeneratorBrokenState[generator] = nil
            GeneratorBrokenExpiry[generator] = nil
            GenStatus.RemoveGeneratorEffect(generator)
        end
    end
    for generator in pairs(GeneratorBrokenState) do
        if not aliveSet[generator] then
            GeneratorBrokenState[generator] = nil
            GeneratorBrokenExpiry[generator] = nil
            GenStatus.RemoveGeneratorEffect(generator)
        end
    end

    table.sort(ranked, function(a, b)
        if a.Progress == b.Progress then
            return a.Generator:GetFullName() < b.Generator:GetFullName()
        end
        return a.Progress > b.Progress
    end)

    for slotIndex = 1, 3 do
        local slot = GenStatus.Slots[slotIndex]
        local entry = ranked[slotIndex]
        if entry then
            local color = isKiller and GEN_KILLER_COLORS[slotIndex] or GEN_SURVIVOR_COLORS[slotIndex]
            slot.Generator = entry.Generator
            slot.Progress = entry.Progress
            slot.Percent.Text = tostring(math.floor(entry.Progress + 0.5)) .. "%"
            slot.Percent.TextColor3 = color
            if slot.Icon then
                slot.Icon.ImageColor3 = color
                slot.Icon.ImageTransparency = 0.2
                local imageLoaded = false
                pcall(function()
                    imageLoaded = slot.Icon.IsLoaded
                end)
                if slot.FallbackIcon then
                    slot.FallbackIcon.Visible = not imageLoaded
                    for _, piece in ipairs(slot.FallbackIcon:GetDescendants()) do
                        if piece:IsA("GuiObject") and piece.Name ~= "GeneratorBody" then
                            piece.BackgroundColor3 = color
                        elseif piece:IsA("UIStroke") then
                            piece.Color = color
                        end
                    end
                end
            end
            slot.ProgressLine.BackgroundColor3 = color
            slot.ProgressLine.Size = UDim2.new(math.clamp(entry.Progress / 100, 0, 1), 0, 1, 0)
            slot.Frame.Visible = true
        else
            slot.Generator = nil
            slot.Progress = nil
            slot.Percent.Text = "--%"
            slot.Percent.TextColor3 = Color3.fromRGB(180, 184, 194)
            slot.ProgressLine.BackgroundColor3 = Color3.fromRGB(110, 115, 125)
            slot.ProgressLine.Size = UDim2.new(0, 0, 1, 0)
            if slot.Icon then
                slot.Icon.ImageTransparency = 0.2
                slot.Icon.ImageColor3 = Color3.fromRGB(220, 220, 225)
            end
            if slot.FallbackIcon then
                slot.FallbackIcon.Visible = true
            end
            -- Os três ícones permanecem visíveis quando o jogador está reparando,
            -- mesmo se algum modo não fornecer ainda o percentual do gerador.
            slot.Frame.Visible = true
        end
    end

    local rankedColor = {}
    for rank = 1, math.min(3, #ranked) do
        rankedColor[ranked[rank].Generator] = GEN_SURVIVOR_COLORS[rank]
    end

    if repairing and now >= GeneratorRevealExpiry and now >= GenStatus.RevealCooldownUntil then
        GeneratorRevealExpiry = now + 10
        GenStatus.RevealCooldownUntil = GeneratorRevealExpiry + 40
    end
    local revealActive = isSurvivor and repairing and now < GeneratorRevealExpiry
    local stillShown = {}

    -- O ESP de geradores para sobrevivente só é revelado após o próprio
    -- jogador iniciar um reparo; mantém a janela de 10s e o cooldown de 40s.
    if revealActive then
        for _, entry in ipairs(incomplete) do
            local generator = entry.Generator
            local effect = GenStatus.EnsureGeneratorEffect(generator)
            if effect then
                local color = rankedColor[generator] or GEN_OTHER_SURVIVOR_COLOR
                local brokenExpiry = GeneratorBrokenExpiry[generator]
                local brokenActive = brokenExpiry ~= nil and now < brokenExpiry

                if brokenActive then
                    color = BROKEN_GEN_COLOR
                else
                    color = GEN_REPAIRING_COLOR
                end

                effect.Highlight.FillColor = color
                effect.Highlight.OutlineColor = color
                effect.Highlight.FillTransparency = 0.76
                effect.Highlight.OutlineTransparency = 0.02
                stillShown[generator] = true
            end
        end
    end

    for generator in pairs(GeneratorEffects) do
        if not stillShown[generator] then
            GenStatus.RemoveGeneratorEffect(generator)
        end
    end
end

table.insert(Session.CleanupCallbacks, function()
    if GenStatus.Panel then
        pcall(function() GenStatus.Panel:Destroy() end)
    end
    GenStatus.ClearGeneratorEffects()
end)
end

local Overlay = Instance.new("Frame")
Overlay.Name = "SystemOverlay"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
Overlay.BackgroundTransparency = 0.42
Overlay.BorderSizePixel = 0
Overlay.Visible = MenuOpen
Overlay.ZIndex = 10
Overlay.Parent = GUI

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Position = GetHubSetting("HubPosition", UDim2.fromScale(0.5, 0.5))
MainFrame.Size = UDim2.new(0.86, 0, 0.76, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = MenuOpen
MainFrame.Active = true
MainFrame.ZIndex = 20
MainFrame.Parent = Overlay
local SizeConstraint = Instance.new("UISizeConstraint")
SizeConstraint.MinSize = Vector2.new(270, 305)
SizeConstraint.MaxSize = Vector2.new(620, 540)
SizeConstraint.Parent = MainFrame
GenStatus.CreateRounded(MainFrame, 12)
local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(90, 90, 108)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame
local MainScale = Instance.new("UIScale")
MainScale.Scale = HubReduced and 0.72 or 1
MainScale.Parent = MainFrame

local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 44)
Header.BackgroundColor3 = Color3.fromRGB(34, 34, 44)
Header.BorderSizePixel = 0
Header.Active = true
Header.ZIndex = 21
Header.Parent = MainFrame
GenStatus.CreateRounded(Header, 12)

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
MinimizeButton.Text = HubReduced and "+" or "-"
MinimizeButton.TextColor3 = Color3.new(1, 1, 1)
MinimizeButton.TextSize = 22
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.ZIndex = 23
MinimizeButton.Parent = Header
GenStatus.CreateRounded(MinimizeButton, 7)

local Tabs = Instance.new("Frame")
Tabs.Name = "Tabs"
Tabs.Position = UDim2.fromOffset(9, 53)
Tabs.Size = UDim2.new(1, -18, 0, 36)
Tabs.BackgroundTransparency = 1
Tabs.ZIndex = 21
Tabs.Parent = MainFrame

function GenStatus.MakeTab(name, xScale)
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
    GenStatus.CreateRounded(button, 7)
    return button
end

local ESPTab = GenStatus.MakeTab("UTL", 0)
local TGKTab = GenStatus.MakeTab("TGK", 0.5)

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

function GenStatus.ClearContent()
    GenStatus.DisconnectList(Session.TabConnections)
    for _, child in ipairs(Content:GetChildren()) do
        if child ~= ContentLayout and child ~= ContentPadding then
            child:Destroy()
        end
    end
end

function GenStatus.CreateSection(text)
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

function GenStatus.CreateInfo(text, height)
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
    GenStatus.CreateRounded(label, 7)
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 8)
    padding.Parent = label
    return label
end

function GenStatus.CreateToggle(title, enabled, callback)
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
    GenStatus.CreateRounded(button, 7)
    GenStatus.TrackConnection(button.Activated:Connect(function()
        enabled = not enabled
        GenStatus.SetButtonState(button, title, enabled)
        callback(enabled)
    end), true)
    return button
end


function GenStatus.RenderESP()
    GenStatus.ClearContent()
    GenStatus.CreateSection("VISUAL")
    GenStatus.CreateToggle("STATUS-PLR", STATUS_PLR, function(value)
        STATUS_PLR = value
        SaveHubSetting("STATUS_PLR", value)
        GenStatus.RefreshAllModels()
    end)
    GenStatus.CreateToggle("ESP PLAYER", ESP_PLAYER, function(value)
        ESP_PLAYER = value
        SaveHubSetting("ESP_PLAYER", value)
        GenStatus.RefreshAllModels()
    end)
    GenStatus.CreateToggle("ESP NPC", ESP_NPC, function(value)
        ESP_NPC = value
        SaveHubSetting("ESP_NPC", value)
        GenStatus.RefreshAllModels()
    end)
    GenStatus.CreateToggle("ESP NPCs-PNG", ESP_PNG, function(value)
        ESP_PNG = value
        SaveHubSetting("ESP_PNG", value)
        GenStatus.RefreshAllModels()
    end)
    GenStatus.CreateInfo("STATUS-PLR combina ESP PLAYER e ESP NPC na mesma cor. Jogadores feridos ficam brancos até recuperar toda a vida. O rastreamento reforçado reescaneia os personagens em modos diferentes.", 58)
end

function GenStatus.RenderTGK()
    GenStatus.ClearContent()
    GenStatus.CreateSection("DISTRITO DA VIOLÊNCIA")

    -- Todas as opções ficam agrupadas; explicações aparecem apenas no final.
    GenStatus.CreateToggle("AUTO SKILLCHECK", AUTO_SKILLCHECK, function(value)
        AUTO_SKILLCHECK = value
        SaveHubSetting("AUTO_SKILLCHECK", value)
        GenStatus.InitializeSkillCheck()
    end)
    GenStatus.CreateToggle("LIMINAR", LIMINAR, function(value)
        LIMINAR = value
        SaveHubSetting("LIMINAR", value)
        if value then
            ObstacleCacheReady = false
        else
            ObstacleCacheReady = false
            GenStatus.ClearHighlightTable(LiminarHighlights)
            GenStatus.ClearTrapEffects()
        end
    end)
    GenStatus.CreateToggle("GENSTATUS", GENSTATUS, function(value)
        GenStatus.SetEnabled(value)
    end)
    GenStatus.CreateToggle("AUTO PARRY", AUTO_PARRY, function(value)
        GenStatus.SetAutoParry(value)
    end)
    GenStatus.CreateToggle("MIRA-X", MIRA_X_ENABLED, function(value)
        GenStatus.SetMiraX(value)
    end)

    GenStatus.CreateInfo("Ajuda: LIMINAR destaca paletas, janelas e armadilhas. GENSTATUS mostra os três geradores mais avançados e aplica ESP conforme seu papel: assassino ou sobrevivente. Auto Parry reage a ataques próximos. MIRA-X acompanha o centro da hitbox do assassino enquanto o botão de disparo da Twist of Fate estiver pressionado.", 82)
end
function GenStatus.RenderTab(tab)
    CurrentTab = tab
    SaveHubSetting("CurrentTab", tab)
    ESPTab.BackgroundColor3 = tab == "UTL" and Color3.fromRGB(76, 67, 97) or Color3.fromRGB(43, 43, 55)
    TGKTab.BackgroundColor3 = tab == "TGK" and Color3.fromRGB(76, 67, 97) or Color3.fromRGB(43, 43, 55)
    if tab == "UTL" then
        GenStatus.RenderESP()
    else
        GenStatus.RenderTGK()
    end
end


function GenStatus.SetCatAppearance(visible)
    CatHidden = not visible
    SaveHubSetting("CatHidden", CatHidden)
    if CatImage then
        CatImage.Visible = visible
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

function GenStatus.ResetCatTimer()
    CatLastInteraction = os.clock()
    if CatHidden then
        GenStatus.SetCatAppearance(true)
    end
end

function GenStatus.ToggleMenu()
    GenStatus.ResetCatTimer()
    MenuOpen = not MenuOpen
    SaveHubSetting("MenuOpen", MenuOpen)
    Overlay.Visible = MenuOpen
    MainFrame.Visible = MenuOpen
end

-- Botão circular: a arte personalizada fica recortada dentro da bolinha.
OpenButton = Instance.new("ImageButton")
OpenButton.Name = "MiauOpenButton"
OpenButton.Size = UDim2.fromOffset(40, 40)
OpenButton.AnchorPoint = Vector2.new(0.5, 0.5)
OpenButton.Position = GetHubSetting("CatPosition", UDim2.new(0.5, 12, 0, 28))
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

function GenStatus.CatArtworkIsLoaded()
    local loaded = false
    pcall(function()
        loaded = CatImage and CatImage.IsLoaded
    end)
    return loaded == true
end

function GenStatus.ReloadCatArtwork()
    if not CatImage or not CatImage.Parent then return end
    CatLoadToken = CatLoadToken + 1
    local token = CatLoadToken
    CatImage.Image = CAT_IMAGE
    CatImage.Visible = true
    CatImage.ImageTransparency = 0
    CatImage.BackgroundTransparency = 1
    CatImage.ZIndex = 1001

    task.spawn(function()
        for _, source in ipairs({CAT_IMAGE, CAT_THUMB}) do
            if not Session.Alive or token ~= CatLoadToken then return end
            if not CatImage or not CatImage.Parent then return end
            CatImage.Image = source
            local loadedFromCallback = false
            pcall(function()
                ContentProvider:PreloadAsync({CatImage}, function(_, status)
                    if status == Enum.AssetFetchStatus.Success then
                        loadedFromCallback = true
                    end
                end)
            end)
            local deadline = os.clock() + 4
            repeat
                if not Session.Alive or token ~= CatLoadToken then return end
                local loaded = loadedFromCallback or GenStatus.CatArtworkIsLoaded()
                if loaded then
                    CatImage.Image = source
                    CatImage.Visible = not CatHidden
                    CatImage.ImageTransparency = 0
                    return
                end
                task.wait(0.1)
            until os.clock() >= deadline
        end
        if CatImage and CatImage.Parent then
            CatImage.Image = CAT_IMAGE
            CatImage.Visible = not CatHidden
        end
    end)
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
            if GenStatus.CatArtworkIsLoaded() then
                CatImageLoaded = true
                break
            end
            task.wait(0.1)
        until os.clock() >= deadline or not Session.Alive

        if CatImageLoaded or GenStatus.CatArtworkIsLoaded() then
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

function GenStatus.IsVisibleThroughParents(object)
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

function GenStatus.ToScreenVector2(inputPosition)
    return Vector2.new(inputPosition.X, inputPosition.Y)
end

function GenStatus.IsPointInside(handle, point)
    if not handle or not handle.Parent or not GenStatus.IsVisibleThroughParents(handle) then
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

function GenStatus.BindDrag(handle, target, onClick, onInteraction, onPositionChanged)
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
        if dragging or not target or not target.Parent or not GenStatus.IsVisibleThroughParents(handle) then
            return
        end
        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
            return
        end
        local point = GenStatus.ToScreenVector2(input.Position)
        if fromGlobal and not GenStatus.IsPointInside(handle, point) then
            return
        end
        if handle == HeaderDrag and GenStatus.IsPointInside(MinimizeButton, point) then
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
            currentPointer = GenStatus.ToScreenVector2(input.Position)
        elseif pointerType == "Touch" and input.UserInputType == Enum.UserInputType.Touch then
            local id = readTouchId(input)
            if touchId == nil or id == nil or id == touchId then
                currentPointer = GenStatus.ToScreenVector2(input.Position)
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
            if onPositionChanged then
                pcall(onPositionChanged, target.Position)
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

    GenStatus.TrackUiConnection(UserInputService.InputBegan:Connect(function(input)
        BeginDrag(input, true)
    end))
    GenStatus.TrackUiConnection(handle.InputBegan:Connect(function(input)
        BeginDrag(input, false)
    end))
    GenStatus.TrackUiConnection(UserInputService.InputChanged:Connect(UpdatePointer))
    GenStatus.TrackUiConnection(UserInputService.TouchMoved:Connect(UpdatePointer))
    GenStatus.TrackUiConnection(UserInputService.InputEnded:Connect(EndDrag))
    GenStatus.TrackUiConnection(UserInputService.TouchEnded:Connect(EndDrag))

    GenStatus.TrackUiConnection(RunService.RenderStepped:Connect(function()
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

    GenStatus.TrackUiConnection(UserInputService.WindowFocusReleased:Connect(CancelDrag))
end


function GenStatus.WatchPlayer(player)
    if player == LocalPlayer then
        return
    end
    if PlayerConnections[player] then
        pcall(function()
            PlayerConnections[player]:Disconnect()
        end)
    end
    PlayerConnections[player] = GenStatus.TrackConnection(player.CharacterAdded:Connect(function(character)
        task.wait(0.35)
        if Session.Alive then
            GenStatus.RegisterModel(character)
        end
    end))
    if player.Character then
        GenStatus.RegisterModel(player.Character)
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    GenStatus.WatchPlayer(player)
end

GenStatus.TrackConnection(Players.PlayerAdded:Connect(function(player)
    GenStatus.WatchPlayer(player)
    task.defer(function()
        if player.Character then
            GenStatus.RegisterModel(player.Character)
        end
    end)
end))
GenStatus.TrackConnection(Players.PlayerRemoving:Connect(function(player)
    if PlayerConnections[player] then
        pcall(function()
            PlayerConnections[player]:Disconnect()
        end)
        PlayerConnections[player] = nil
    end
    if player.Character then
        GenStatus.RemovePlayerHighlight(player.Character)
        GenStatus.DisconnectModelHealth(player.Character)
        TrackedModels[player.Character] = nil
    end
end))

for _, object in ipairs(Workspace:GetDescendants()) do
    if object:IsA("Model") and GenStatus.GetHumanoid(object) then
        GenStatus.RegisterModel(object)
    end
end

GenStatus.TrackConnection(Workspace.DescendantAdded:Connect(function(object)
    if object:IsA("Humanoid") then
        task.defer(function()
            local model = object.Parent
            if model and model:IsA("Model") then
                GenStatus.RegisterModel(model)
            end
        end)
    elseif object:IsA("Model") then
        task.defer(function()
            GenStatus.RegisterModel(object)
        end)
    end

    if GenStatus.IsGeneratorCandidate(object) then
        local function addUnique(list)
            for _, existing in ipairs(list) do
                if existing == object then
                    return
                end
            end
            table.insert(list, object)
        end
        addUnique(SharedGeneratorCache)
        if CachedGenerators then addUnique(CachedGenerators) end
        if GenStatus and GenStatus.CachedGenerators then addUnique(GenStatus.CachedGenerators) end
    end

    if LIMINAR and ObstacleCacheReady then
        local lowerName = string.lower(object.Name or "")
        if (string.find(lowerName, "window", 1, true)
            or string.find(lowerName, "vault", 1, true)
            or string.find(lowerName, "pallet", 1, true))
            and (object:IsA("Model") or object:IsA("BasePart")) then
            table.insert(CachedObstacles, object)
        end
        if GenStatus.IsButcherTrapObject(object) then
            table.insert(CachedButcherTraps, object)
        end
    end
end))

GenStatus.TrackConnection(Workspace.DescendantRemoving:Connect(function(object)
    if TrackedModels[object] then
        GenStatus.RemovePlayerHighlight(object)
        GenStatus.DisconnectModelHealth(object)
        TrackedModels[object] = nil
    end
    if GeneratorEffects[object] then
        GenStatus.RemoveGeneratorEffect(object)
    end
    if TrapEffects[object] then
        GenStatus.RemoveTrapEffect(object)
    end

    for index = #SharedGeneratorCache, 1, -1 do
        if SharedGeneratorCache[index] == object then
            table.remove(SharedGeneratorCache, index)
        end
    end
    for index = #CachedGenerators, 1, -1 do
        if CachedGenerators[index] == object then
            table.remove(CachedGenerators, index)
        end
    end
    for index = #GenStatus.CachedGenerators, 1, -1 do
        if GenStatus.CachedGenerators[index] == object then
            table.remove(GenStatus.CachedGenerators, index)
        end
    end
    for index = #CachedObstacles, 1, -1 do
        if CachedObstacles[index] == object then
            table.remove(CachedObstacles, index)
        end
    end
    for index = #CachedButcherTraps, 1, -1 do
        if CachedButcherTraps[index] == object then
            table.remove(CachedButcherTraps, index)
        end
    end
end))

GenStatus.TrackConnection(LocalPlayer.CharacterAdded:Connect(function(character)
    GenStatus.StopMiraX()
    KillerCharacterCache = {}
    KillerCacheUpdatedAt = 0
    Parry.resolving = false
    Parry.permanentCooldown = false
    Parry.cooldownUntil = 0
    Parry.pauseUntil = 0
    Parry.palletActionWasActive = false
    Parry.palletCheckAt = 0
    Parry.palletBlocked = false
    task.wait(0.4)
    if not Session.Alive then
        return
    end
    if AUTO_SKILLCHECK then
        GenStatus.InitializeSkillCheck()
    end
    if AUTO_PARRY then
        GenStatus.BindParryWatcher()
    end
    GenStatus.CreateKillerWarning(character)
end))

GenStatus.TrackConnection(PlayerGui.DescendantAdded:Connect(function(object)
    if AUTO_SKILLCHECK and Session.Alive then
        local name = object.Name
        if name == "SkillCheckPromptGui" or name == "Check" or name == "Line" or name == "Goal" then
            GenStatus.InitializeSkillCheck()
        end
    end
end))


if LocalPlayer.Character then
    GenStatus.CreateKillerWarning(LocalPlayer.Character)
end

GenStatus.RenderTab(CurrentTab)

-- Reusable bindings: cloned interfaces do not retain Roblox event connections.
function GenStatus.BindHubControls()
    GenStatus.DisconnectUiConnections()
    GenStatus.TrackUiConnection(ESPTab.Activated:Connect(function()
        GenStatus.RenderTab("UTL")
    end))
    GenStatus.TrackUiConnection(TGKTab.Activated:Connect(function()
        GenStatus.RenderTab("TGK")
    end))
    GenStatus.TrackUiConnection(MinimizeButton.Activated:Connect(function()
        HubReduced = not HubReduced
        SaveHubSetting("HubReduced", HubReduced)
        MinimizeButton.Text = HubReduced and "+" or "-"
        local targetScale = HubReduced and 0.72 or 1
        TweenService:Create(MainScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Scale = targetScale
        }):Play()
    end))
    GenStatus.BindDrag(OpenButton, OpenButton, GenStatus.ToggleMenu, GenStatus.ResetCatTimer,
        function(position) SaveHubSetting("CatPosition", position) end)
    GenStatus.BindDrag(HeaderDrag, MainFrame, nil, GenStatus.ResetCatTimer,
        function(position) SaveHubSetting("HubPosition", position) end)
    GenStatus.TrackUiConnection(OpenButton:GetPropertyChangedSignal("Position"):Connect(function()
        SaveHubSetting("CatPosition", OpenButton.Position)
    end))
    GenStatus.TrackUiConnection(MainFrame:GetPropertyChangedSignal("Position"):Connect(function()
        SaveHubSetting("HubPosition", MainFrame.Position)
    end))
end

GenStatus.BindHubControls()
GenStatus.SetCatAppearance(not CatHidden)

-- Three independent, unparented UI templates. Destroying the visible ScreenGui
-- does not destroy these copies or their ability to recreate the interface tree.
local function CreateRecoveryTemplates()
    table.clear(RecoveryTemplates)
    local ok, templates = pcall(function()
        GUI.Archivable = true
        for _, object in ipairs(GUI:GetDescendants()) do
            object.Archivable = true
        end
        local result = {}
        for index = 1, 3 do
            local copy = GUI:Clone()
            copy.Name = "MIAU_HUB_EXECUTOR"
            copy.Parent = nil
            result[index] = copy
        end
        return result
    end)
    if ok and type(templates) == "table" and #templates == 3 then
        for index, template in ipairs(templates) do
            RecoveryTemplates[index] = template
        end
        Environment.MIAU_HUB_RECOVERY_BACKUPS = RecoveryTemplates
        return true
    end
    warn("MIAU HUB: não foi possível criar os três backups de recuperação.")
    return false
end

local function HubCoreIsPresent()
    local ok, present = pcall(function()
        return GUI ~= nil and GUI.Parent == PlayerGui and GUI.Enabled == true
            and Overlay ~= nil and Overlay.Parent == GUI
            and MainFrame ~= nil and MainFrame.Parent == Overlay
            and HeaderDrag ~= nil and HeaderDrag:IsDescendantOf(GUI)
            and MinimizeButton ~= nil and MinimizeButton:IsDescendantOf(GUI)
            and ESPTab ~= nil and ESPTab:IsDescendantOf(GUI)
            and TGKTab ~= nil and TGKTab:IsDescendantOf(GUI)
            and Content ~= nil and Content.Parent == MainFrame
            and OpenButton ~= nil and OpenButton.Parent == GUI
            and CatImage ~= nil and CatImage.Parent == OpenButton
            and MiraXActivationCircle ~= nil and MiraXActivationCircle.Parent == GUI
            and GenStatus.Panel ~= nil and GenStatus.Panel.Parent == GUI
    end)
    return ok and present == true
end

local function EnsureRestoredCatIcon(restoredGui)
    OpenButton = restoredGui:FindFirstChild("MiauOpenButton")
    if not OpenButton then
        OpenButton = Instance.new("ImageButton")
        OpenButton.Name = "MiauOpenButton"
        OpenButton.Size = UDim2.fromOffset(40, 40)
        OpenButton.AnchorPoint = Vector2.new(0.5, 0.5)
        OpenButton.Position = GetHubSetting("CatPosition", UDim2.new(0.5, 12, 0, 28))
        OpenButton.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
        OpenButton.BackgroundTransparency = 0.08
        OpenButton.ImageTransparency = 1
        OpenButton.AutoButtonColor = false
        OpenButton.Active = true
        OpenButton.Selectable = true
        OpenButton.ClipsDescendants = true
        OpenButton.ZIndex = 1000
        OpenButton.Parent = restoredGui
    end

    local buttonCorner = OpenButton:FindFirstChildOfClass("UICorner")
    if not buttonCorner then
        buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(1, 0)
        buttonCorner.Parent = OpenButton
    end
    CatCircleStroke = OpenButton:FindFirstChildOfClass("UIStroke")
    if not CatCircleStroke then
        CatCircleStroke = Instance.new("UIStroke")
        CatCircleStroke.Color = Color3.fromRGB(115, 115, 130)
        CatCircleStroke.Thickness = 1.5
        CatCircleStroke.Parent = OpenButton
    end

    CatImage = OpenButton:FindFirstChild("CustomCatArtwork")
    if not CatImage then
        CatImage = Instance.new("ImageLabel")
        CatImage.Name = "CustomCatArtwork"
        CatImage.Size = UDim2.fromScale(1, 1)
        CatImage.Position = UDim2.fromScale(0, 0)
        CatImage.BackgroundTransparency = 1
        CatImage.ScaleType = Enum.ScaleType.Crop
        CatImage.ZIndex = 1001
        CatImage.Parent = OpenButton
        local imageCorner = Instance.new("UICorner")
        imageCorner.CornerRadius = UDim.new(1, 0)
        imageCorner.Parent = CatImage
    end
    CatImage.Image = CAT_IMAGE
    CatImage.Visible = true
    CatImage.ImageTransparency = 0
    CatFallback = OpenButton:FindFirstChild("CatFallback")
    if not CatFallback then
        CatFallback = Instance.new("TextLabel")
        CatFallback.Name = "CatFallback"
        CatFallback.Size = UDim2.fromScale(1, 1)
        CatFallback.BackgroundTransparency = 1
        CatFallback.Text = ""
        CatFallback.Visible = false
        CatFallback.ZIndex = 1002
        CatFallback.Parent = OpenButton
    end
end

local function RebindRestoredHub(restoredGui)
    GUI = restoredGui
    GUI.Name = "MIAU_HUB_EXECUTOR"
    GUI.ResetOnSpawn = false
    GUI.IgnoreGuiInset = true
    GUI.DisplayOrder = 1000000
    GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    GUI.Enabled = true

    Overlay = GUI:FindFirstChild("SystemOverlay")
    MainFrame = Overlay and Overlay:FindFirstChild("MainFrame")
    MainScale = MainFrame and MainFrame:FindFirstChildOfClass("UIScale")
    local restoredHeader = MainFrame and MainFrame:FindFirstChild("Header")
    HeaderDrag = restoredHeader and restoredHeader:FindFirstChild("HeaderDrag")
    MinimizeButton = MainFrame and MainFrame:FindFirstChild("ResizeHub", true)
    ESPTab = MainFrame and MainFrame:FindFirstChild("UTLTab", true)
    TGKTab = MainFrame and MainFrame:FindFirstChild("TGKTab", true)
    Content = MainFrame and MainFrame:FindFirstChild("Content", true)
    ContentLayout = Content and Content:FindFirstChildOfClass("UIListLayout")
    ContentPadding = Content and Content:FindFirstChildOfClass("UIPadding")

    EnsureRestoredCatIcon(GUI)
    MiraXActivationCircle = GUI:FindFirstChild("MiraXActivationArea")
    MiraXActivationStroke = MiraXActivationCircle and MiraXActivationCircle:FindFirstChildOfClass("UIStroke")

    GenStatus.Panel = GUI:FindFirstChild("MiauGenStatusPanel", true)
    GenStatus.Slots = {}
    for index = 1, 3 do
        local slotFrame = GenStatus.Panel and GenStatus.Panel:FindFirstChild("GeneratorSlot" .. tostring(index))
        local progressBack = slotFrame and slotFrame:FindFirstChild("ProgressLineBack")
        GenStatus.Slots[index] = {
            Frame = slotFrame,
            Icon = slotFrame and slotFrame:FindFirstChild("GeneratorIcon" .. tostring(index)),
            FallbackIcon = slotFrame and slotFrame:FindFirstChild("GeneratorIconFallback" .. tostring(index)),
            Percent = slotFrame and slotFrame:FindFirstChild("Percent"),
            ProgressLine = progressBack and progressBack:FindFirstChild("ProgressLine"),
            Generator = nil,
            Progress = nil
        }
    end

    assert(Overlay and MainFrame and MainScale and HeaderDrag and MinimizeButton,
        "estrutura principal do Hub incompleta")
    assert(ESPTab and TGKTab and Content and OpenButton and CatImage and GenStatus.Panel,
        "controles principais do Hub incompletos")

    local savedHubPosition = GetHubSetting("HubPosition", nil)
    local savedCatPosition = GetHubSetting("CatPosition", nil)
    if typeof(savedHubPosition) == "UDim2" then MainFrame.Position = savedHubPosition end
    if typeof(savedCatPosition) == "UDim2" then OpenButton.Position = savedCatPosition end

    Overlay.Visible = MenuOpen
    MainFrame.Visible = MenuOpen
    MainScale.Scale = HubReduced and 0.72 or 1
    MinimizeButton.Text = HubReduced and "+" or "-"
    -- Uma reconstrução sempre revela o botão de gato e reinicia o carregamento
    -- do asset; o estado minimizado/aba/posições continuam preservados.
    CatHidden = false
    SaveHubSetting("CatHidden", false)
    GenStatus.SetCatAppearance(true)
    GenStatus.ReloadCatArtwork()
    GenStatus.RenderTab(CurrentTab)
    GenStatus.BindHubControls()
    pcall(UpdateMiraXActivationCircle)
    pcall(function() GenStatus.Update(true) end)
end

local recoveryBusy = false
local lastRecoveryAt = 0
local function AttemptHubRecovery(preferredTemplate, reason)
    if not Session.Alive or HubCoreIsPresent() then
        return HubCoreIsPresent()
    end
    if recoveryBusy or os.clock() - lastRecoveryAt < 0.22 then
        return false
    end
    recoveryBusy = true
    lastRecoveryAt = os.clock()

    local oldGui = GUI
    if oldGui then
        pcall(function() oldGui:Destroy() end)
    end

    local restored = false
    local lastError = nil
    for offset = 0, 2 do
        local templateIndex = ((preferredTemplate + offset - 1) % 3) + 1
        local template = RecoveryTemplates[templateIndex]
        local okClone, cloneOrError = pcall(function()
            assert(template, "backup " .. tostring(templateIndex) .. " ausente")
            return template:Clone()
        end)
        if okClone and cloneOrError then
            local clone = cloneOrError
            clone.Name = "MIAU_HUB_EXECUTOR"
            clone.Parent = PlayerGui
            local okBind, bindError = pcall(RebindRestoredHub, clone)
            if okBind and HubCoreIsPresent() then
                restored = true
                break
            else
                lastError = bindError or "estrutura clonada inválida"
                pcall(function() clone:Destroy() end)
            end
        else
            lastError = cloneOrError
        end
    end

    recoveryBusy = false
    if restored then
        warn("MIAU HUB: interface reconstruída pelo sistema " .. tostring(preferredTemplate)
            .. " (" .. tostring(reason) .. ").")
    else
        warn("MIAU HUB: recuperação falhou: " .. tostring(lastError))
    end
    return restored
end

CreateRecoveryTemplates()

-- SISTEMA 1: sinais de remoção do PlayerGui e dos componentes críticos.
GenStatus.TrackConnection(PlayerGui.ChildRemoved:Connect(function(child)
    if child == GUI or (child and child.Name == "MIAU_HUB_EXECUTOR") then
        task.defer(function()
            AttemptHubRecovery(1, "ChildRemoved")
        end)
    end
end))
GenStatus.TrackConnection(PlayerGui.DescendantRemoving:Connect(function(object)
    if object == OpenButton or object == CatImage or object == MainFrame
        or object == Overlay or object == HeaderDrag or object == MinimizeButton
        or object == ESPTab or object == TGKTab or object == Content
        or object == MiraXActivationCircle or object == GenStatus.Panel then
        task.defer(function()
            AttemptHubRecovery(1, "DescendantRemoving")
        end)
    end
end))

-- SISTEMA 2: watchdog periódico próprio, independente dos sinais de remoção.
task.spawn(function()
    while Session.Alive do
        task.wait(0.45)
        if Session.Alive and not HubCoreIsPresent() then
            AttemptHubRecovery(2, "watchdog periódico")
        end
    end
end)

-- SISTEMA 3: verificação pelo Heartbeat com o terceiro backup de emergência.
local heartbeatRecoveryClock = 0
GenStatus.TrackConnection(RunService.Heartbeat:Connect(function(deltaTime)
    heartbeatRecoveryClock = heartbeatRecoveryClock + deltaTime
    if heartbeatRecoveryClock < 1.4 then
        return
    end
    heartbeatRecoveryClock = 0
    if Session.Alive and not HubCoreIsPresent() then
        task.defer(function()
            AttemptHubRecovery(3, "Heartbeat de emergência")
        end)
    elseif GUI and GUI.Parent == PlayerGui and not GUI.Enabled then
        pcall(function() GUI.Enabled = true end)
    end
end))

-- Hide only the cat image after inactivity; its transparent hit area remains clickable.
task.spawn(function()
    while Session.Alive do
        task.wait(0.25)
        if not Session.Alive then
            break
        end
        if not CatHidden and os.clock() - CatLastInteraction >= CAT_HIDE_SECONDS then
            GenStatus.SetCatAppearance(false)
        end
    end
end)

-- Mira-X touch capture and GENSTATUS cache/role handling have been corrected.
-- A single update loop keeps the local effects synchronized without creating duplicate loops.
task.spawn(function()
    local lastESPRefresh = 0
    local lastLiminar = 0
    local lastGenStatus = 0
    local lastGenStatusScan = 0
    local lastObstacles = 0
    local lastWarning = 0
    local lastMiraXCircleUpdate = 0
    local lastParryResultCheck = 0
    local lastParryActionCheck = 0

    while Session.Alive do
        task.wait(0.05)
        local now = os.clock()

        if now - lastWarning >= 0.18 then
            lastWarning = now
            GenStatus.UpdateKillerWarning()
        end
        if MIRA_X_ENABLED and now - lastMiraXCircleUpdate >= 0.25 then
            lastMiraXCircleUpdate = now
            pcall(UpdateMiraXActivationCircle)
        end
        if now - lastESPRefresh >= 1.1 then
            lastESPRefresh = now
            local okESP, errESP = pcall(GenStatus.RefreshAllModels)
            if not okESP then
                warn("MIAU HUB STATUS-PLR/ESP: " .. tostring(errESP))
            end
        end
        if now - lastLiminar >= 0.55 then
            lastLiminar = now
            if LIMINAR then
                GenStatus.UpdateLiminar()
            elseif next(LiminarHighlights) or next(TrapEffects) then
                GenStatus.ClearHighlightTable(LiminarHighlights)
                GenStatus.ClearTrapEffects()
            end
        end
        if now - lastGenStatus >= 0.4 then
            lastGenStatus = now
            local refreshStatusCache = now - lastGenStatusScan >= GENERATOR_CACHE_SECONDS
            if refreshStatusCache then
                lastGenStatusScan = now
            end
            local okGen, errGen = pcall(GenStatus.Update, refreshStatusCache)
            if not okGen then
                warn("MIAU HUB GENSTATUS: " .. tostring(errGen))
            end
        end
        if LIMINAR and (not ObstacleCacheReady or now - lastObstacles >= 10) then
            lastObstacles = now
            GenStatus.UpdateObstacleCache()
        end
        if AUTO_PARRY then
            GenStatus.UpdatePalletParryPause()
            if now - lastParryResultCheck >= 1.0 then
                lastParryResultCheck = now
                if not Parry.resultHook then
                    GenStatus.ConnectParryResultWatcher()
                end
            end
            if now - lastParryActionCheck >= 0.12 then
                lastParryActionCheck = now
                GenStatus.UpdateAutoParry()
            end
        elseif Parry.hook or Parry.resultHook then
            GenStatus.DisconnectParryWatcher()
            GenStatus.DisconnectParryResultWatcher()
        end
    end
end)

GUI.Enabled = true
SaveHubSetting("MenuOpen", MenuOpen)
SaveHubSetting("HubReduced", HubReduced)
SaveHubSetting("CurrentTab", CurrentTab)
print("MIAU HUB: interface local carregada com 3 sistemas de recuperação.")
