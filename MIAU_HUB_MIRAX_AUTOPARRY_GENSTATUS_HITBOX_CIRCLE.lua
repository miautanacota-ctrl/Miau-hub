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
local MiraXActivationCircle
local UpdateMiraXActivationCircle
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
local GENSTATUS = false
local MIRA_X_ENABLED = false
local AUTO_PARRY = false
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
    mobileButton = nil
}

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
local TrapEffects = {}
local GeneratorEffects = {}
local GeneratorProgressState = {}
local GeneratorBrokenState = {}
local GeneratorBrokenExpiry = {}
local GeneratorRevealExpiry = 0
local CachedGenerators = {}
local GenStatus = {
    CachedGenerators = {},
    Rows = {}
}
local CachedObstacles = {}
local CachedButcherTraps = {}
local ObstacleCacheReady = false
local TRAP_ESP_RANGE = 20
local SharedGeneratorCache = {}
local SharedGeneratorCacheAt = 0
local GENERATOR_CACHE_SECONDS = 8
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
    if not model then
        return nil
    end
    return Players:GetPlayerFromCharacter(model)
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

local function IsKillerPlayer(player)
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

local function GetKillerPlayers()
    local result = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if IsKillerPlayer(player) then
            table.insert(result, player)
        end
    end
    return result
end

local KillerCharacterCache = {}
local KillerCacheUpdatedAt = 0
local KILLER_CACHE_SECONDS = 0.4

local function CollectKillerCharacters(forceRefresh)
    local now = os.clock()
    if not forceRefresh and now - KillerCacheUpdatedAt < KILLER_CACHE_SECONDS then
        return KillerCharacterCache
    end

    local result = {}
    local seen = {}
    local function add(model)
        if model and model:IsA("Model") and model ~= LocalPlayer.Character and not seen[model] then
            local humanoid = GetHumanoid(model)
            if humanoid and humanoid.Health > 0 and GetRoot(model) then
                seen[model] = true
                table.insert(result, model)
            end
        end
    end

    for _, player in ipairs(GetKillerPlayers()) do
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
local function GetNearestKiller()
    local localRoot = GetRoot(LocalPlayer.Character)
    if not localRoot then
        return nil, math.huge
    end

    local nearestModel
    local nearestDistance = math.huge
    for _, character in ipairs(CollectKillerCharacters()) do
        local root = GetRoot(character)
        if root then
            local distance = (root.Position - localRoot.Position).Magnitude
            if distance < nearestDistance then
                nearestDistance = distance
                nearestModel = GetPlayerFromModel(character)
            end
        end
    end
    return nearestModel, nearestDistance
end

local function IsLocalSurvivor()
    local role = LocalPlayer:GetAttribute("Role")
    if role == "Killer" or LocalPlayer:GetAttribute("IsKiller") == true then
        return false
    end

    if role == "Survivor" or role == "Survivors" then
        return true
    end

    local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
    return string.find(teamName, "survivor", 1, true) ~= nil
end

local function IsLocalKiller()
    local role = string.lower(tostring(LocalPlayer:GetAttribute("Role") or ""))
    if LocalPlayer:GetAttribute("IsKiller") == true
        or string.find(role, "killer", 1, true)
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
            or string.find(characterRole, "killer", 1, true)
            or string.find(characterRole, "slasher", 1, true)
            or string.find(characterRole, "hunter", 1, true)
            or string.find(characterRole, "monster", 1, true) then
            return true
        end
    end

    local teamName = LocalPlayer.Team and string.lower(LocalPlayer.Team.Name) or ""
    return string.find(teamName, "killer", 1, true) ~= nil
        or string.find(teamName, "slasher", 1, true) ~= nil
        or string.find(teamName, "hunter", 1, true) ~= nil
        or string.find(teamName, "monster", 1, true) ~= nil
end

local function IsLocalInActiveGameTeam()
    if IsLocalKiller() then
        return false
    end
    local character = LocalPlayer.Character
    local humanoid = GetHumanoid(character)
    return humanoid ~= nil and humanoid.Health > 0
end

local function GetNearestKillerCharacter()
    local localRoot = GetRoot(LocalPlayer.Character)
    if not localRoot then
        return nil, math.huge
    end

    local nearestModel
    local nearestDistance = math.huge
    for _, character in ipairs(CollectKillerCharacters()) do
        if character and character.Parent then
            local root = GetRoot(character)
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

local function GetRemote(path)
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

local function ResolveParryRemote()
    if Parry.remote and Parry.remote.Parent and Parry.remote:IsDescendantOf(game) then
        return Parry.remote
    end

    local remote = GetRemote("Items/Parrying Dagger/parry")
        or GetRemote("Items/ParryingDagger/parry")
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

local function ResolveParryResultRemote()
    if Parry.resultRemote and Parry.resultRemote.Parent then
        return Parry.resultRemote
    end

    local remote = GetRemote("Items/Parrying Dagger/parryResult")
        or GetRemote("Items/ParryingDagger/parryResult")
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

local function ResolveSlowRemote()
    if Parry.slowRemote and Parry.slowRemote.Parent then
        return Parry.slowRemote
    end

    local remote = GetRemote("Mechanics/Slow")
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

local function DisconnectParryWatcher()
    if Parry.hook then
        pcall(function()
            Parry.hook:Disconnect()
        end)
        Parry.hook = nil
    end
    Parry.killer = nil
end

local function DisconnectParryResultWatcher()
    if Parry.resultHook then
        pcall(function()
            Parry.resultHook:Disconnect()
        end)
        Parry.resultHook = nil
    end
end

local function ConnectParryResultWatcher()
    if Parry.resultHook then
        return
    end

    local resultRemote = ResolveParryResultRemote()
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

local function GetParryingDagger(character)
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

local function GetFastObjectValue(object, name)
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

local function IsLocalUsingPallet()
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
                if IsTrue(GetFastObjectValue(object, flag)) then
                    return true
                end
            end
        end
    end

    local humanoid = GetHumanoid(character)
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

local function UpdatePalletParryPause(forceCheck)
    local now = os.clock()
    if forceCheck or now - Parry.palletCheckAt >= 0.12 then
        local usingPallet = IsLocalUsingPallet()
        if usingPallet and not Parry.palletActionWasActive then
            Parry.pauseUntil = now + 1
        end
        Parry.palletActionWasActive = usingPallet
        Parry.palletBlocked = usingPallet
        Parry.palletCheckAt = now
    end
    return Parry.palletBlocked or now < Parry.pauseUntil
end

local function IsKillerFacingLocalPlayer(killerRoot, localRoot)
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
local function IsAttackAnimation(animationTrack)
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

local function CanAutoParry(character, humanoid, localRoot)
    if not AUTO_PARRY or not IsLocalInActiveGameTeam() then
        return false
    end
    if not character or not humanoid or not localRoot or humanoid.Health <= 0 then
        return false
    end

    local now = os.clock()
    if Parry.resolving or Parry.permanentCooldown or now < Parry.cooldownUntil then
        return false
    end
    if now - Parry.last < 0.95 or UpdatePalletParryPause() then
        return false
    end

    if CollectionService:HasTag(character, "Silenced")
        or IsTrue(GetFastObjectValue(character, "Trapped"))
        or IsTrue(GetFastObjectValue(LocalPlayer, "IsDead"))
        or IsTrue(GetFastObjectValue(character, "IsCarried"))
        or IsTrue(GetFastObjectValue(character, "IsHooked")) then
        return false
    end

    local interaction = character:FindFirstChild("CheckInterractable")
        or character:FindFirstChild("CheckInteractable")
    if interaction then
        for _, flag in ipairs({
            "isVaulting", "isSliding", "isDroppingPallet",
            "isRepairing", "isHealing", "isUnhooking", "isExiting"
        }) do
            if IsTrue(GetFastObjectValue(interaction, flag)) then
                return false
            end
        end
    end
    return true
end

local function IsKillerAttacking(killerCharacter, animator)
    if animator then
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if IsAttackAnimation(track) then
                return true
            end
        end
    end

    for _, flag in ipairs({
        "Attacking", "m1", "M1", "m2", "M2", "Slash", "Slashing", "Swing",
        "AbysswalkerSlashViewmodelLevel", "Lunge", "Lunging", "HeavyAttacking"
    }) do
        if IsTrue(GetFastObjectValue(killerCharacter, flag)) then
            return true
        end
    end
    return false
end

local function GetMobileParryButton()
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

local function ExecuteAutoParry(killerCharacter)
    local character = LocalPlayer.Character
    local humanoid = GetHumanoid(character)
    local localRoot = GetRoot(character)
    local killerRoot = GetRoot(killerCharacter)

    if not CanAutoParry(character, humanoid, localRoot)
        or not killerRoot
        or (killerRoot.Position - localRoot.Position).Magnitude > PARRY_RANGE
        or not IsKillerFacingLocalPlayer(killerRoot, localRoot) then
        return
    end

    Parry.last = os.clock()
    Parry.resolving = true

    local daggerTool = GetParryingDagger(character)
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

    local parryRemote = ResolveParryRemote()
    local slowRemote = ResolveSlowRemote()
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

    local mobileButton = GetMobileParryButton()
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

local function BindParryWatcher()
    if not AUTO_PARRY or not IsLocalInActiveGameTeam() then
        DisconnectParryWatcher()
        return
    end

    local killerCharacter, distance = GetNearestKillerCharacter()
    if not killerCharacter or distance > PARRY_RANGE then
        DisconnectParryWatcher()
        return
    end
    if killerCharacter == Parry.killer and Parry.hook then
        return
    end

    DisconnectParryWatcher()
    local humanoid = GetHumanoid(killerCharacter)
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if not animator then
        return
    end

    Parry.killer = killerCharacter
    Parry.hook = animator.AnimationPlayed:Connect(function(animationTrack)
        if IsAttackAnimation(animationTrack) then
            ExecuteAutoParry(killerCharacter)
        end
    end)
end

local function UpdateAutoParry()
    if not AUTO_PARRY or not IsLocalInActiveGameTeam() then
        if Parry.hook then
            DisconnectParryWatcher()
        end
        return
    end

    local character = LocalPlayer.Character
    local humanoid = GetHumanoid(character)
    local localRoot = GetRoot(character)
    if not character or not humanoid or not localRoot or humanoid.Health <= 0 then
        return
    end

    local killerCharacter, distance = GetNearestKillerCharacter()
    if not killerCharacter or distance > PARRY_RANGE then
        if Parry.hook then
            DisconnectParryWatcher()
        end
        return
    end

    if killerCharacter ~= Parry.killer or not Parry.hook then
        BindParryWatcher()
    end

    local killerRoot = GetRoot(killerCharacter)
    if not killerRoot or not IsKillerFacingLocalPlayer(killerRoot, localRoot)
        or not CanAutoParry(character, humanoid, localRoot) then
        return
    end

    local killerHumanoid = GetHumanoid(killerCharacter)
    local animator = killerHumanoid and killerHumanoid:FindFirstChildOfClass("Animator")
    if IsKillerAttacking(killerCharacter, animator) then
        ExecuteAutoParry(killerCharacter)
    end
end

local function GetEquippedPistol()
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

local function IsMobileControlVisible(object)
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

local function IsExcludedMobileControl(object)
    local current = object
    while current and current ~= PlayerGui do
        local name = string.lower(current.Name)
        if name == "action" or name == "check"
            or string.find(name, "ability", 1, true)
            or string.find(name, "jump", 1, true)
            or string.find(name, "run", 1, true)
            or string.find(name, "sprint", 1, true)
            or string.find(name, "move", 1, true)
            or string.find(name, "joystick", 1, true)
            or string.find(name, "thumbstick", 1, true)
            or string.find(name, "crouch", 1, true)
            or string.find(name, "pallet", 1, true)
            or string.find(name, "dodge", 1, true) then
            return true
        end
        current = current.Parent
    end
    return false
end

local function HasGunControlName(object)
    local current = object
    while current and current ~= PlayerGui do
        local name = string.lower(current.Name)
        for _, hint in ipairs({"shoot", "fire", "pistol", "gun", "weapon", "bullet", "m1"}) do
            if string.find(name, hint, 1, true) then
                return true
            end
        end
        current = current.Parent
    end
    return false
end

local MIRAX_ZONE_CENTER_X = 0.78
local MIRAX_ZONE_CENTER_Y = 0.58 -- deslocada para cima em relação à área anterior
local MIRAX_ZONE_RADIUS_SCALE = 0.075

local function GetMiraXActivationZone(viewport)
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

local function IsInsideMobileGunSlot(point, viewport)
    local center, radius = GetMiraXActivationZone(viewport)
    return radius > 0 and (point - center).Magnitude <= radius
end

local function GetMobileGunButton()
    local camera = Workspace.CurrentCamera
    if not camera then
        return nil
    end

    local viewport = camera.ViewportSize
    local gunPoint = GetMiraXActivationZone(viewport)
    local bestNamedButton
    local bestNamedDistance = math.huge
    local bestSlotButton
    local bestSlotDistance = math.huge

    for _, screenName in ipairs({"Survivor-mob", "Slasher-mob"}) do
        local screen = PlayerGui:FindFirstChild(screenName)
        if screen then
            for _, object in ipairs(screen:GetDescendants()) do
                if object:IsA("GuiButton")
                    and IsMobileControlVisible(object)
                    and not IsExcludedMobileControl(object)
                    and object.AbsoluteSize.Magnitude > 0 then
                    local center = object.AbsolutePosition + object.AbsoluteSize * 0.5
                    local distance = (center - gunPoint).Magnitude

                    -- Preferir o controle identificado pelo nome como tiro/arma.
                    if HasGunControlName(object)
                        and IsInsideMobileGunSlot(center, viewport)
                        and distance < bestNamedDistance then
                        bestNamedButton = object
                        bestNamedDistance = distance
                    end

                    -- Fallback espacial restrito somente ao espaço do botão vermelho.
                    -- Nunca escolhe botões fora dessa faixa (como correr ou habilidade).
                    if IsInsideMobileGunSlot(center, viewport) and distance < bestSlotDistance then
                        bestSlotButton = object
                        bestSlotDistance = distance
                    end
                end
            end
        end
    end

    if bestNamedButton then
        return bestNamedButton
    end
    return bestSlotButton
end

local function IsTouchOnMobileGunButton(input)
    if not GetEquippedPistol() then
        return false
    end

    local point = Vector2.new(input.Position.X, input.Position.Y)
    local inset = GuiService:GetGuiInset()
    local adjustedPoint = point - inset
    local camera = Workspace.CurrentCamera
    if not camera then
        return false
    end
    local viewport = camera.ViewportSize
    local button = GetMobileGunButton()

    -- O toque precisa estar no botão selecionado E dentro da faixa exclusiva da arma.
    if button and button.Parent and IsMobileControlVisible(button) then
        local position = button.AbsolutePosition
        local size = button.AbsoluteSize
        local function inside(testPoint)
            return testPoint.X >= position.X
                and testPoint.Y >= position.Y
                and testPoint.X <= position.X + size.X
                and testPoint.Y <= position.Y + size.Y
        end
        return (inside(point) and IsInsideMobileGunSlot(point, viewport))
            or (inside(adjustedPoint) and IsInsideMobileGunSlot(adjustedPoint, viewport))
    end

    -- Sem botão identificável, aceita apenas a região estreita da arma da imagem.
    -- Não existe fallback circular/largo que alcance o botão de correr.
    return IsInsideMobileGunSlot(point, viewport)
        or IsInsideMobileGunSlot(adjustedPoint, viewport)
end
local function StopMiraX()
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

local function StartMiraX()
    if not MIRA_X_ENABLED or not GetEquippedPistol() then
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
        if not Session.Alive or not MIRA_X_ENABLED or not MiraXFireHeld or not GetEquippedPistol() then
            StopMiraX()
            return
        end

        local now = os.clock()
        if now >= MiraXTargetRefreshAt or not MiraXTargetCache or not MiraXTargetCache.Parent then
            MiraXTargetCache = GetNearestKillerCharacter()
            MiraXTargetRefreshAt = now + 0.12
        end
        local killerCharacter = MiraXTargetCache
        local camera = Workspace.CurrentCamera
        if not killerCharacter or not camera then
            return
        end

        -- Prioriza a peça Hitbox do killer; se o jogo não a expuser,
        -- usa o centro da caixa delimitadora completa do personagem.
        local hitbox = killerCharacter:FindFirstChild("Hitbox", true)
        local aimPosition

        if hitbox and hitbox:IsA("BasePart") then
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
            if root and root:IsA("BasePart") then
                aimPosition = root.Position
            else
                return
            end
        end

        -- A câmera aponta diretamente para o centro da hitbox do killer.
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

local function SetMiraX(enabled)
    MIRA_X_ENABLED = enabled
    if not enabled then
        StopMiraX()
    end
    if UpdateMiraXActivationCircle then
        UpdateMiraXActivationCircle()
    end
end

local function SetAutoParry(enabled)
    AUTO_PARRY = enabled
    if enabled then
        Parry.resolving = false
        Parry.permanentCooldown = false
        Parry.cooldownUntil = 0
        ConnectParryResultWatcher()
        BindParryWatcher()
    else
        DisconnectParryWatcher()
        DisconnectParryResultWatcher()
        Parry.resolving = false
        Parry.permanentCooldown = false
        Parry.cooldownUntil = 0
    end
end

TrackConnection(UserInputService.InputBegan:Connect(function(input)
    if not MIRA_X_ENABLED or not GetEquippedPistol() then
        return
    end

    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        StartMiraX()
    elseif input.UserInputType == Enum.UserInputType.Touch and IsTouchOnMobileGunButton(input) then
        MiraXTouchInput = input
        StartMiraX()
    end
end))

TrackConnection(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        StopMiraX()
    elseif input.UserInputType == Enum.UserInputType.Touch and MiraXTouchInput == input then
        StopMiraX()
    end
end))

TrackConnection(UserInputService.WindowFocusReleased:Connect(StopMiraX))

table.insert(Session.CleanupCallbacks, function()
    StopMiraX()
    DisconnectParryWatcher()
    DisconnectParryResultWatcher()
end)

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
    if not IsLocalSurvivor() then
        return false
    end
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

local function HasTrapIdentifier(object)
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
        if IsTrue(GetObjectValue(object, attribute)) then
            return true
        end
    end

    for _, attribute in ipairs({"TrapType", "Type", "OwnerRole"}) do
        local value = GetObjectValue(object, attribute)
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

local function IsButcherTrapObject(object)
    if not object or not (object:IsA("Model") or object:IsA("BasePart")) then
        return false
    end

    -- Evita criar ESP duplicado em cada peça de uma armadilha que já tem Model.
    if object:IsA("BasePart") then
        local ancestor = object.Parent
        while ancestor and ancestor ~= Workspace do
            if ancestor:IsA("Model") and HasTrapIdentifier(ancestor) then
                return false
            end
            ancestor = ancestor.Parent
        end
    end

    return HasTrapIdentifier(object)
end

local function RemoveTrapEffect(trap)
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

local function ClearTrapEffects()
    for trap in pairs(TrapEffects) do
        RemoveTrapEffect(trap)
    end
end

local function EnsureTrapEffect(trap)
    local effect = TrapEffects[trap]
    if effect
        and effect.Highlight and effect.Highlight.Parent
        and effect.Billboard and effect.Billboard.Parent then
        return effect
    end

    RemoveTrapEffect(trap)

    local adornee = FindAdornee(trap)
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

local function UpdateTrapESP()
    if not LIMINAR then
        ClearTrapEffects()
        return
    end

    local localRoot = GetRoot(LocalPlayer.Character)
    local closeTraps = {}

    if localRoot then
        for _, trap in ipairs(CachedButcherTraps) do
            if trap and trap.Parent then
                local trapPart = FindAdornee(trap)
                if trapPart and (trapPart.Position - localRoot.Position).Magnitude <= TRAP_ESP_RANGE then
                    closeTraps[trap] = true
                    EnsureTrapEffect(trap)
                end
            end
        end
    end

    for trap in pairs(TrapEffects) do
        if not closeTraps[trap] or not trap.Parent then
            RemoveTrapEffect(trap)
        end
    end
end

local function UpdateLiminar()
    if not LIMINAR then
        ClearHighlightTable(LiminarHighlights)
        ClearTrapEffects()
        return
    end

    -- Paletas e janelas continuam aparecendo apenas quando o sobrevivente
    -- está perto/em perseguição pelo assassino.
    if IsBeingChasedOrNearKiller() then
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
    else
        ClearHighlightTable(LiminarHighlights)
    end

    -- O ícone ‼️ da armadilha é ativado pela proximidade do próprio jogador
    -- com a armadilha, sem depender da distância até o assassino.
    UpdateTrapESP()
end

local function CopyGeneratorCache()
    local copy = {}
    for index, generator in ipairs(SharedGeneratorCache) do
        copy[index] = generator
    end
    return copy
end

local function GetMapGenerators(forceRefresh)
    local now = os.clock()
    if SharedGeneratorCacheAt > 0
        and now - SharedGeneratorCacheAt < GENERATOR_CACHE_SECONDS then
        return CopyGeneratorCache()
    end

    local result = {}
    for _, object in ipairs(Workspace:GetDescendants()) do
        if string.lower(object.Name) == "generator" and object:IsA("Model") then
            table.insert(result, object)
        end
    end
    SharedGeneratorCache = result
    SharedGeneratorCacheAt = now
    return CopyGeneratorCache()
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
            local activeCheck = SkillCurrentCheck
            local alreadyRunning = activeCheck
                and activeCheck.Parent
                and SkillHeartbeatConnection
                and activeCheck.Visible
                and GuiIsVisible(activeCheck)

            if not alreadyRunning then
                local check, line, goal = FindSkillCheck()
                if check and check.Visible and GuiIsVisible(check) then
                    if SkillCurrentCheck ~= check or not SkillHeartbeatConnection then
                        StartSkillCheck(check, line, goal, token)
                    end
                elseif SkillHeartbeatConnection then
                    StopSkillCheck()
                end
            end

            -- Heartbeat continua cuidando da precisão; esta tarefa só procura uma UI nova.
            task.wait(0.12)
        end
    end)
end

local function UpdateObstacleCache()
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

        if IsButcherTrapObject(object) then
            table.insert(traps, object)
        end
    end

    CachedObstacles = obstacles
    CachedButcherTraps = traps
    ObstacleCacheReady = true
end

table.insert(Session.CleanupCallbacks, function()
    StopSkillCheck()
    ClearHighlightTable(PlayerHighlights)
    ClearHighlightTable(LiminarHighlights)
    ClearTrapEffects()
    ClearGeneratorEffects()
    if WarningBillboard then
        pcall(function()
            WarningBillboard:Destroy()
        end)
        WarningBillboard = nil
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

-- Círculo visível da área de ativação da Mira-X (mesmo centro/raio do toque).
MiraXActivationCircle = Instance.new("Frame")
MiraXActivationCircle.Name = "MiraXActivationArea"
MiraXActivationCircle.AnchorPoint = Vector2.new(0.5, 0.5)
MiraXActivationCircle.BackgroundColor3 = Color3.fromRGB(255, 65, 65)
MiraXActivationCircle.BackgroundTransparency = 0.88
MiraXActivationCircle.BorderSizePixel = 0
MiraXActivationCircle.Active = false
MiraXActivationCircle.Selectable = false
MiraXActivationCircle.Visible = false
MiraXActivationCircle.ZIndex = 900
MiraXActivationCircle.Parent = GUI

local MiraXActivationCorner = Instance.new("UICorner")
MiraXActivationCorner.CornerRadius = UDim.new(1, 0)
MiraXActivationCorner.Parent = MiraXActivationCircle

local MiraXActivationStroke = Instance.new("UIStroke")
MiraXActivationStroke.Color = Color3.fromRGB(255, 55, 55)
MiraXActivationStroke.Thickness = 3
MiraXActivationStroke.Transparency = 0.05
MiraXActivationStroke.Parent = MiraXActivationCircle

UpdateMiraXActivationCircle = function()
    if not MiraXActivationCircle or not MiraXActivationCircle.Parent then
        return
    end
    local camera = Workspace.CurrentCamera
    if not camera then
        MiraXActivationCircle.Visible = false
        return
    end
    local center, radius = GetMiraXActivationZone(camera.ViewportSize)
    MiraXActivationCircle.Position = UDim2.fromOffset(center.X, center.Y)
    MiraXActivationCircle.Size = UDim2.fromOffset(radius * 2, radius * 2)
    MiraXActivationCircle.Visible = MIRA_X_ENABLED and radius > 0
end

local function WatchMiraXCamera(camera)
    if camera then
        TrackConnection(camera:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateMiraXActivationCircle))
    end
    UpdateMiraXActivationCircle()
end

WatchMiraXCamera(Workspace.CurrentCamera)
TrackConnection(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    WatchMiraXCamera(Workspace.CurrentCamera)
end))

do
-- GENSTATUS HUD: mostra os dois geradores incompletos com maior progresso.
GenStatus.Panel = Instance.new("Frame")
GenStatus.Panel.Name = "MiauGenStatusPanel"
GenStatus.Panel.AnchorPoint = Vector2.new(1, 0)
GenStatus.Panel.Position = UDim2.new(1, -12, 0, 104)
GenStatus.Panel.Size = UDim2.fromOffset(188, 104)
GenStatus.Panel.BackgroundColor3 = Color3.fromRGB(20, 13, 43)
GenStatus.Panel.BackgroundTransparency = 0.06
GenStatus.Panel.BorderSizePixel = 0
GenStatus.Panel.Visible = false
GenStatus.Panel.ZIndex = 1005
GenStatus.Panel.Parent = GUI
CreateRounded(GenStatus.Panel, 10)

GenStatus.PanelStroke = Instance.new("UIStroke")
GenStatus.PanelStroke.Color = Color3.fromRGB(116, 78, 194)
GenStatus.PanelStroke.Thickness = 1.25
GenStatus.PanelStroke.Transparency = 0.12
GenStatus.PanelStroke.Parent = GenStatus.Panel

local GenStatusHeader = Instance.new("TextLabel")
GenStatusHeader.Name = "Header"
GenStatusHeader.Position = UDim2.fromOffset(10, 5)
GenStatusHeader.Size = UDim2.new(1, -20, 0, 15)
GenStatusHeader.BackgroundTransparency = 1
GenStatusHeader.Text = "GEN STATUS"
GenStatusHeader.TextColor3 = Color3.fromRGB(210, 195, 255)
GenStatusHeader.TextSize = 10
GenStatusHeader.Font = Enum.Font.GothamBold
GenStatusHeader.TextXAlignment = Enum.TextXAlignment.Left
GenStatusHeader.ZIndex = 1006
GenStatusHeader.Parent = GenStatus.Panel

local GenStatusLive = Instance.new("TextLabel")
GenStatusLive.Name = "Live"
GenStatusLive.AnchorPoint = Vector2.new(1, 0)
GenStatusLive.Position = UDim2.new(1, -9, 0, 5)
GenStatusLive.Size = UDim2.fromOffset(36, 15)
GenStatusLive.BackgroundTransparency = 1
GenStatusLive.Text = "LIVE"
GenStatusLive.TextColor3 = Color3.fromRGB(120, 225, 170)
GenStatusLive.TextSize = 8
GenStatusLive.Font = Enum.Font.GothamBold
GenStatusLive.TextXAlignment = Enum.TextXAlignment.Right
GenStatusLive.ZIndex = 1006
GenStatusLive.Parent = GenStatus.Panel

function GenStatus.ClearTarget()
    if GenStatus.SelectedHighlight then
        pcall(function() GenStatus.SelectedHighlight:Destroy() end)
        GenStatus.SelectedHighlight = nil
    end
    if GenStatus.SelectedBillboard then
        pcall(function() GenStatus.SelectedBillboard:Destroy() end)
        GenStatus.SelectedBillboard = nil
    end
    GenStatus.SelectedLabel = nil
    GenStatus.Selected = nil
end

function GenStatus.SetTarget(generator, progress)
    if not generator or not generator.Parent then
        return
    end
    if GenStatus.Selected == generator then
        GenStatus.ClearTarget()
        return
    end

    GenStatus.ClearTarget()
    GenStatus.Selected = generator

    local highlight = Instance.new("Highlight")
    highlight.Name = "MiauGenStatusTarget"
    highlight.Adornee = generator
    highlight.FillColor = Color3.fromRGB(150, 105, 255)
    highlight.OutlineColor = Color3.fromRGB(205, 175, 255)
    highlight.FillTransparency = 0.78
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = generator
    GenStatus.SelectedHighlight = highlight

    local adornee = FindAdornee(generator)
    if adornee then
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "MiauGenStatusTargetLabel"
        billboard.Adornee = adornee
        billboard.Size = UDim2.fromOffset(146, 28)
        billboard.StudsOffset = Vector3.new(0, 4, 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = 2500
        billboard.Parent = PlayerGui

        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundColor3 = Color3.fromRGB(31, 20, 62)
        label.BackgroundTransparency = 0.08
        label.BorderSizePixel = 0
        label.Text = "GEN " .. tostring(math.floor(progress + 0.5)) .. "%  •  ALVO"
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextSize = 12
        label.Font = Enum.Font.GothamBold
        label.Parent = billboard
        CreateRounded(label, 7)

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(180, 145, 255)
        stroke.Thickness = 1
        stroke.Parent = label

        GenStatus.SelectedBillboard = billboard
        GenStatus.SelectedLabel = label
    end
end

for rowIndex = 1, 2 do
    local button = Instance.new("TextButton")
    button.Name = "GenStatusRow" .. tostring(rowIndex)
    button.Position = UDim2.fromOffset(7, 25 + (rowIndex - 1) * 35)
    button.Size = UDim2.new(1, -14, 0, 31)
    button.BackgroundColor3 = Color3.fromRGB(39, 25, 75)
    button.BackgroundTransparency = 0.02
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Text = ""
    button.Visible = false
    button.ZIndex = 1006
    button.Parent = GenStatus.Panel
    CreateRounded(button, 7)

    local rowStroke = Instance.new("UIStroke")
    rowStroke.Color = Color3.fromRGB(94, 70, 145)
    rowStroke.Thickness = 1
    rowStroke.Transparency = 0.35
    rowStroke.Parent = button

    local title = Instance.new("TextLabel")
    title.Name = "Percent"
    title.Position = UDim2.fromOffset(9, 1)
    title.Size = UDim2.new(1, -46, 0, 20)
    title.BackgroundTransparency = 1
    title.Text = "GEN --%"
    title.TextColor3 = Color3.fromRGB(250, 248, 255)
    title.TextSize = 13
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.ZIndex = 1007
    title.Parent = button

    local icon = Instance.new("TextLabel")
    icon.Name = "AlertIcon"
    icon.AnchorPoint = Vector2.new(1, 0)
    icon.Position = UDim2.new(1, -8, 0, 0)
    icon.Size = UDim2.fromOffset(28, 20)
    icon.BackgroundTransparency = 1
    icon.Text = rowIndex == 1 and "‼️" or "❗"
    icon.TextColor3 = Color3.fromRGB(255, 105, 100)
    icon.TextSize = 14
    icon.Font = Enum.Font.GothamBold
    icon.ZIndex = 1007
    icon.Parent = button

    local barBack = Instance.new("Frame")
    barBack.Name = "ProgressBack"
    barBack.Position = UDim2.fromOffset(9, 23)
    barBack.Size = UDim2.new(1, -18, 0, 3)
    barBack.BackgroundColor3 = Color3.fromRGB(67, 54, 91)
    barBack.BorderSizePixel = 0
    barBack.ZIndex = 1007
    barBack.Parent = button
    CreateRounded(barBack, 2)

    local barFill = Instance.new("Frame")
    barFill.Name = "ProgressFill"
    barFill.Size = UDim2.fromScale(0, 1)
    barFill.BackgroundColor3 = Color3.fromRGB(185, 145, 255)
    barFill.BorderSizePixel = 0
    barFill.ZIndex = 1008
    barFill.Parent = barBack
    CreateRounded(barFill, 2)

    GenStatus.Rows[rowIndex] = {
        Button = button,
        Title = title,
        Icon = icon,
        BarFill = barFill,
        Generator = nil,
        Progress = nil
    }

    TrackConnection(button.Activated:Connect(function()
        local row = GenStatus.Rows[rowIndex]
        if GENSTATUS and IsLocalKiller() and row and row.Generator then
            GenStatus.SetTarget(row.Generator, row.Progress or 0)
        end
    end))
end

function GenStatus.SetEnabled(enabled)
    GENSTATUS = enabled == true
    if not GENSTATUS then
        GenStatus.Panel.Visible = false
        table.clear(GenStatus.CachedGenerators)
        GenStatus.ClearTarget()
    end
end

function GenStatus.Update(refreshCache)
    if not GENSTATUS or not IsLocalKiller() then
        GenStatus.Panel.Visible = false
        GenStatus.ClearTarget()
        return
    end

    GenStatus.Panel.Visible = true
    if refreshCache or #GenStatus.CachedGenerators == 0 then
        GenStatus.CachedGenerators = GetMapGenerators()
    end

    local ranked = {}
    for _, generator in ipairs(GenStatus.CachedGenerators) do
        if generator and generator.Parent then
            local progress = ReadGeneratorProgress(generator)
            if progress ~= nil and not IsGeneratorComplete(generator, progress) then
                table.insert(ranked, {Generator = generator, Progress = progress})
            end
        end
    end

    table.sort(ranked, function(a, b)
        if a.Progress == b.Progress then
            return a.Generator:GetFullName() < b.Generator:GetFullName()
        end
        return a.Progress > b.Progress
    end)

    local selectedStillValid = false
    for _, entry in ipairs(ranked) do
        if entry.Generator == GenStatus.Selected then
            selectedStillValid = true
            if GenStatus.SelectedLabel and GenStatus.SelectedLabel.Parent then
                GenStatus.SelectedLabel.Text = "GEN " .. tostring(math.floor(entry.Progress + 0.5)) .. "%  •  ALVO"
            end
            break
        end
    end
    if GenStatus.Selected and (not GenStatus.Selected.Parent or not selectedStillValid) then
        GenStatus.ClearTarget()
    end

    for index = 1, 2 do
        local row = GenStatus.Rows[index]
        local entry = ranked[index]
        if row then
            if entry then
                row.Generator = entry.Generator
                row.Progress = entry.Progress
                row.Title.Text = "GEN " .. tostring(math.floor(entry.Progress + 0.5)) .. "%"
                row.Icon.Text = index == 1 and "‼️" or "❗"
                row.BarFill.Size = UDim2.new(math.clamp(entry.Progress / 100, 0, 1), 0, 1, 0)
                row.Button.Visible = true
                if entry.Generator == GenStatus.Selected then
                    row.Button.BackgroundColor3 = Color3.fromRGB(65, 43, 110)
                else
                    row.Button.BackgroundColor3 = Color3.fromRGB(39, 25, 75)
                end
            else
                row.Generator = nil
                row.Progress = nil
                row.Button.Visible = false
            end
        end
    end
end

table.insert(Session.CleanupCallbacks, function()
    GenStatus.ClearTarget()
    if GenStatus.Panel then
        pcall(function() GenStatus.Panel:Destroy() end)
    end
end)
end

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

    -- Todas as opções ficam agrupadas; explicações aparecem apenas no final.
    CreateToggle("AUTO SKILLCHECK", AUTO_SKILLCHECK, function(value)
        AUTO_SKILLCHECK = value
        InitializeSkillCheck()
    end)
    CreateToggle("LIMINAR", LIMINAR, function(value)
        LIMINAR = value
        if value then
            ObstacleCacheReady = false
        else
            ObstacleCacheReady = false
            ClearHighlightTable(LiminarHighlights)
            ClearTrapEffects()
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
    CreateToggle("GENSTATUS", GENSTATUS, function(value)
        GenStatus.SetEnabled(value)
    end)
    CreateToggle("AUTO PARRY", AUTO_PARRY, function(value)
        SetAutoParry(value)
    end)
    CreateToggle("MIRA-X", MIRA_X_ENABLED, function(value)
        SetMiraX(value)
    end)

    CreateInfo("Ajuda: LIMINAR destaca paletas, janelas e armadilhas. GENESP e GENSTATUS mostram informações dos geradores. Auto Parry reage a ataques próximos. MIRA-X acompanha o assassino enquanto o botão vermelho de disparo da Twist of Fate estiver pressionado.", 82)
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

    if object:IsA("Model") and string.lower(object.Name) == "generator" then
        table.insert(SharedGeneratorCache, object)
        if CachedGenerators then table.insert(CachedGenerators, object) end
        if GenStatus and GenStatus.CachedGenerators then table.insert(GenStatus.CachedGenerators, object) end
    end

    if LIMINAR and ObstacleCacheReady then
        local lowerName = string.lower(object.Name or "")
        if (string.find(lowerName, "window", 1, true)
            or string.find(lowerName, "vault", 1, true)
            or string.find(lowerName, "pallet", 1, true))
            and (object:IsA("Model") or object:IsA("BasePart")) then
            table.insert(CachedObstacles, object)
        end
        if IsButcherTrapObject(object) then
            table.insert(CachedButcherTraps, object)
        end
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
    if TrapEffects[object] then
        RemoveTrapEffect(object)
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

TrackConnection(LocalPlayer.CharacterAdded:Connect(function(character)
    StopMiraX()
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
        InitializeSkillCheck()
    end
    if AUTO_PARRY then
        BindParryWatcher()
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
    local lastGenStatus = 0
    local lastGenStatusScan = 0
    local lastObstacles = 0
    local lastWarning = 0
    local lastParryResultCheck = 0
    local lastParryActionCheck = 0

    while Session.Alive do
        task.wait(0.05)
        local now = os.clock()

        if now - lastWarning >= 0.18 then
            lastWarning = now
            UpdateKillerWarning()
        end
        if now - lastESPRefresh >= 1.1 then
            lastESPRefresh = now
            RefreshAllModels()
        end
        if now - lastLiminar >= 0.55 then
            lastLiminar = now
            if LIMINAR then
                UpdateLiminar()
            elseif next(LiminarHighlights) or next(TrapEffects) then
                ClearHighlightTable(LiminarHighlights)
                ClearTrapEffects()
            end
        end
        if now - lastGenerators >= 0.32 then
            lastGenerators = now
            if GENESP then
                local refreshCache = now - lastGeneratorScan >= GENERATOR_CACHE_SECONDS
                if refreshCache then
                    lastGeneratorScan = now
                end
                UpdateGenESP(refreshCache)
            end
        end
        if now - lastGenStatus >= 0.4 then
            lastGenStatus = now
            local refreshStatusCache = now - lastGenStatusScan >= GENERATOR_CACHE_SECONDS
            if refreshStatusCache then
                lastGenStatusScan = now
            end
            GenStatus.Update(refreshStatusCache)
        end
        if LIMINAR and (not ObstacleCacheReady or now - lastObstacles >= 10) then
            lastObstacles = now
            UpdateObstacleCache()
        end
        if AUTO_PARRY then
            UpdatePalletParryPause()
            if now - lastParryResultCheck >= 1.0 then
                lastParryResultCheck = now
                if not Parry.resultHook then
                    ConnectParryResultWatcher()
                end
            end
            if now - lastParryActionCheck >= 0.12 then
                lastParryActionCheck = now
                UpdateAutoParry()
            end
        elseif Parry.hook or Parry.resultHook then
            DisconnectParryWatcher()
            DisconnectParryResultWatcher()
        end
    end
end)

GUI.Enabled = true
print("MIAU HUB: interface local carregada.")
