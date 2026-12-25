-- Hypnosis: módulo Auto Parry extraído do código desofuscado.
-- Extração literal de Hypnosis.InitAutoParry; chamadas, nomes e valores originais preservados.
-- Reformatado apenas com quebras de linha. Não foi executado nem testado no Roblox.

function Hypnosis.InitAutoParry()
if Hypnosis.ParryRing and Hypnosis.ParryRing.Parent then
    pcall(
    function() Hypnosis.ParryRing:Destroy()
end
)
end
if Hypnosis.ParryOverlay and Hypnosis.ParryOverlay.Parent then
    pcall(
    function() Hypnosis.ParryOverlay:Destroy()
end
)
end
if Hypnosis.ParryOverlayKeybinds and Hypnosis.ParryOverlayKeybinds.Parent then
    pcall(
    function() Hypnosis.ParryOverlayKeybinds:Destroy()
end
)
end
local VirtualInputManager = nil pcall(
function() VirtualInputManager = game:GetService("VirtualInputManager")
end
)
local radiusAdornment = Instance.new("CylinderHandleAdornment") radiusAdornment.Name = "Hypnosis_AutoParryRadius" radiusAdornment.Height = 0.08 radiusAdornment.Color3 = Color3.fromRGB(255, 255, 255) radiusAdornment.Transparency = 1 radiusAdornment.ZIndex = 5 radiusAdornment.AlwaysOnTop = false radiusAdornment.Visible = false radiusAdornment.Parent = Camera Hypnosis.ParryRing = radiusAdornment
local overlayBar = nil pcall(
function() overlayBar = Instance.new("CanvasGroup") overlayBar.GroupTransparency = 0
end
)
if not overlayBar then
    overlayBar = Instance.new("Frame")
end
overlayBar.Name = "Hypnosis_ParryOverlay" overlayBar.Size = UDim2.new(0, 160, 0, 48) overlayBar.Position = UDim2.new(0.5, - 80, 0.84, 0) overlayBar.BackgroundColor3 = Color3.fromRGB(10, 10, 12) overlayBar.BackgroundTransparency = 0.15 overlayBar.BorderSizePixel = 0 overlayBar.ZIndex = 6 overlayBar.Visible = false overlayBar.Parent = ScreenGui Hypnosis.ParryOverlay = overlayBar
local barCorner = Instance.new("UICorner", overlayBar) barCorner.CornerRadius = UDim.new(0, 5)
local barStroke = Instance.new("UIStroke", overlayBar) barStroke.Color = Color3.fromRGB(255, 255, 255) barStroke.Transparency = 0.90 barStroke.Thickness = 1
local barTitleLbl = Instance.new("TextLabel", overlayBar) barTitleLbl.Size = UDim2.new(1, - 70, 0, 14) barTitleLbl.Position = UDim2.new(0, 8, 0, 6) barTitleLbl.BackgroundTransparency = 1 barTitleLbl.Font = Enum.Font.GothamBold barTitleLbl.Text = "PARRY STATUS" barTitleLbl.TextSize = 10 barTitleLbl.TextColor3 = Color3.fromRGB(160, 160, 165) barTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
local barStatusLbl = Instance.new("TextLabel", overlayBar) barStatusLbl.Size = UDim2.new(0, 62, 0, 14) barStatusLbl.Position = UDim2.new(1, - 70, 0, 6) barStatusLbl.BackgroundTransparency = 1 barStatusLbl.Font = Enum.Font.GothamBold barStatusLbl.Text = "READY" barStatusLbl.TextSize = 10 barStatusLbl.TextColor3 = Color3.fromRGB(255, 255, 255) barStatusLbl.TextXAlignment = Enum.TextXAlignment.Right
local barBg = Instance.new("Frame", overlayBar) barBg.Size = UDim2.new(1, - 16, 0, 5) barBg.Position = UDim2.new(0, 8, 0, 28) barBg.BackgroundColor3 = Color3.fromRGB(26, 26, 30) barBg.BorderSizePixel = 0
local barBgCorner = Instance.new("UICorner", barBg) barBgCorner.CornerRadius = UDim.new(0, 3)
local barFill = Instance.new("Frame", barBg) barFill.Size = UDim2.new(1, 0, 1, 0) barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255) barFill.BorderSizePixel = 0
local fillCorner = Instance.new("UICorner", barFill) fillCorner.CornerRadius = UDim.new(0, 3) Hypnosis.RegisterSavedPosition("UI_Pos_ParryOverlay", overlayBar, UDim2.new(0.5, - 80, 0.84, 0)) Hypnosis.MakeDraggableHud(overlayBar, nil, { PosKey = "UI_Pos_ParryOverlay" })
local currentAlpha = 0.0
local currentRadius = 14.0
local isParryOnCooldown = false
local isPermanentCooldown = false
local isParryResolving = false
local cooldownEndTime = 0
local maxCooldownReceived = 60
local lastParryTick = 0
local parryRemote = nil
local parryResultRemote = nil
local slowRemote = nil
local
function resolveRemotes() pcall(
function()
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
local items = remotes and remotes:FindFirstChild("Items")
local dagger = items and(items:FindFirstChild("Parrying Dagger") or items:FindFirstChild("ParryingDagger"))
if dagger then
    parryRemote = dagger:FindFirstChild("parry") parryResultRemote = dagger:FindFirstChild("parryResult")
end
local mechanics = remotes and remotes:FindFirstChild("Mechanics")
if mechanics then
    slowRemote = mechanics:FindFirstChild("Slow")
end
end
)
if not parryRemote then
    for _, desc in ipairs(ReplicatedStorage:GetDescendants())do
        if desc.Name = = "parry" and desc:IsA("RemoteEvent")then
            parryRemote = desc
            break
        end
    end
end
if not parryResultRemote then
    for _, desc in ipairs(ReplicatedStorage:GetDescendants())do
        if desc.Name = = "parryResult" and desc:IsA("RemoteEvent")then
            parryResultRemote = desc
            break
        end
    end
end
if not slowRemote then
    for _, desc in ipairs(ReplicatedStorage:GetDescendants())do
        if desc.Name = = "Slow" and(desc:IsA("RemoteEvent") or desc:IsA("BindableEvent"))then
            slowRemote = desc
            break
        end
    end
end
end
resolveRemotes()
local
function hookParryResult() pcall(
function()
if not parryResultRemote or not parryResultRemote.Parent then
    resolveRemotes()
end
if parryResultRemote then
    local resConn = parryResultRemote.OnClientEvent:Connect(
    function(success, cd, permanent, cleared, targetChar)
    if targetChar and targetChar ~ = LocalPlayer.Character then
        return
    end
    if cleared = = true then
        isPermanentCooldown = false isParryOnCooldown = false isParryResolving = false cooldownEndTime = 0
        elseif permanent = = true then
            isPermanentCooldown = true isParryOnCooldown = true isParryResolving = false cooldownEndTime = math.huge
            else
                isPermanentCooldown = false
                local cdNum = tonumber(cd)
                if cdNum and cdNum > 0 then
                    maxCooldownReceived = cdNum isParryOnCooldown = true isParryResolving = false cooldownEndTime = tick() + cdNum
                    else
                        isParryResolving = false isParryOnCooldown = false cooldownEndTime = 0
                    end
                end
            end
            ) table.insert(Hypnosis.Connections, resConn)
        end
    end
    )
end
hookParryResult()
local
function getRadiusColor()
local cv = Hypnosis.Settings["Auto Parry_Radius Color_Color"]
if typeof(cv) = = "Color3"then
    return cv
end
if type(cv) = = "table" and # cv > = 3 then
    return Color3.new(cv[1], cv[2], cv[3])
end
return Color3.fromRGB(255, 255, 255)
end
local
function getInRangeColor()
local cv = Hypnosis.Settings["Auto Parry_In-Range Color_Color"]
if typeof(cv) = = "Color3"then
    return cv
end
if type(cv) = = "table" and # cv > = 3 then
    return Color3.new(cv[1], cv[2], cv[3])
end
return Color3.fromRGB(255, 55, 60)
end
local
function getParryingDagger(char)
if not char then
    return nil
end
local tool = char:FindFirstChild("Parrying Dagger") or char:FindFirstChild("ParryingDagger") or char:FindFirstChild("Parry Dagger")
if not tool then
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack") tool = bp and(bp:FindFirstChild("Parrying Dagger") or bp:FindFirstChild("ParryingDagger") or bp:FindFirstChild("Parry Dagger"))
end
if not tool then
    for _, item in ipairs(char:GetChildren())do
        if item:IsA("Tool") and(string.find(item.Name:lower(), "parry") or string.find(item.Name:lower(), "dagger"))then
            tool = item
            break
        end
    end
end
if not tool then
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    if bp then
        for _, item in ipairs(bp:GetChildren())do
            if item:IsA("Tool") and(string.find(item.Name:lower(), "parry") or string.find(item.Name:lower(), "dagger"))then
                tool = item
                break
            end
        end
    end
end
return tool
end
local
function canParry(myChar, myHum, myHrp)
if not myChar or not myHum or not myHrp or myHum.Health < = 0 then
    return false
end
if isParryResolving then
    return false
end
if isPermanentCooldown then
    return false
end
if isParryOnCooldown and tick() < cooldownEndTime then
    return false
end
if(tick() - lastParryTick) < 0.95 then
    return false
end
if CollectionService and CollectionService:HasTag(myChar, "Silenced")then
    return false
end
if myChar:GetAttribute("Trapped") or LocalPlayer:GetAttribute("IsDead") or myChar:GetAttribute("IsCarried") or myChar:GetAttribute("IsHooked")then
    return false
end
local checkInteract = myChar:FindFirstChild("CheckInterractable")
if checkInteract then
    for _, act in ipairs({ "isVaulting", "isSliding", "isDroppingPallet", "isRepairing", "isHealing", "isUnhooking", "isExiting" })do
        if checkInteract:GetAttribute(act) = = true then
            return false
        end
    end
end
return true
end
local
function executeParry(myChar, myHum, myHrp, targetKillerPos) lastParryTick = tick() isParryResolving = true
local daggerTool = getParryingDagger(myChar)
if daggerTool and daggerTool.Parent ~ = myChar then
    daggerTool.Parent = myChar
    if myHum then
        pcall(
        function() myHum:EquipTool(daggerTool)
    end
    )
end
end
if targetKillerPos and myHrp then
    pcall(
    function()
    local flatLook = Vector3.new(targetKillerPos.X, myHrp.Position.Y, targetKillerPos.Z) myHrp.CFrame = CFrame.lookAt(myHrp.Position, flatLook)
end
)
end
if typeof(getgc) = = "function"then
    pcall(
    function()
    for _, obj in ipairs(getgc(true))do
        if type(obj) = = "table" and type(obj.Parry) = = "function" and(rawget(obj, "parryEvent") or rawget(obj, "daggerFolder") or rawget(obj, "tool"))then
            obj.isParryResolving = false obj.isParryOnCooldown = false obj.isParryLocked = false pcall(obj.Parry, obj)
            break
        end
    end
end
)
end
if isSettingActive("Network Desync", "Sync On Action / Parry")then
    if Hypnosis.ResyncDesyncPosition then
        Hypnosis.ResyncDesyncPosition()
    end
end
pcall(
function()
local pRemote = parryRemote
if not pRemote or not pRemote.Parent then
    resolveRemotes() pRemote = parryRemote
end
if pRemote then
    pRemote:FireServer(myChar)
end
if slowRemote then
    pcall(
    function() slowRemote:Fire(0, 1, 0)
end
)
end
end
)
if Hypnosis.ResyncDesyncSilent and isSettingActive("Network Desync", "Sync On Action / Parry") ~ = false then
    pcall(Hypnosis.ResyncDesyncSilent)
end
pcall(
function()
if daggerTool and daggerTool:IsA("Tool")then
    daggerTool:Activate()
end
local animator = myHum and myHum:FindFirstChildOfClass("Animator")
if animator and daggerTool then
    local animId = daggerTool:GetAttribute("useanim") or "109133187196613"
    local cleanId = string.match(tostring(animId), "%d+") or "109133187196613"
    local anim = Instance.new("Animation") anim.AnimationId = "rbxassetid://"..cleanId
    local track = animator:LoadAnimation(anim) track.Priority = Enum.AnimationPriority.Action4 track:Play(0.05, 1, 1)
end
end
) pcall(
function()
local pGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
local mobGui = pGui and pGui:FindFirstChild("Survivor-mob")
if mobGui then
    local controls = mobGui:FindFirstChild("Controls") or mobGui
    for _, item in ipairs(controls:GetDescendants())do
        local iName = item.Name:lower()
        if item:IsA("GuiButton") and(iName:find("parry") or iName:find("dagger"))then
            local centerPos = item.AbsolutePosition +(item.AbsoluteSize / 2)
            local clickInput = { UserInputType = Enum.UserInputType.MouseButton1, UserInputState = Enum.UserInputState.End, KeyCode = Enum.KeyCode.Unknown, Position = Vector3.new(centerPos.X, centerPos.Y, 0), Delta = Vector3.zero } pcall(
            function() firesignal(item.MouseButton1Down, centerPos.X, centerPos.Y)
        end
        ) pcall(
        function() firesignal(item.MouseButton1Click)
    end
    ) pcall(
    function() firesignal(item.Activated, clickInput, 1)
end
) pcall(
function() item.MouseButton1Down:Fire(centerPos.X, centerPos.Y)
end
) pcall(
function() item.MouseButton1Click:Fire()
end
)
end
end
end
end
) pcall(
function()
if VirtualInputManager and UserInputService.GamepadEnabled then
    for _, btn in ipairs({ Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonY })do
        pcall(
        function() VirtualInputManager:SendKeyEvent(true, btn, false, game) task.delay(0.04,
        function() pcall(
        function() VirtualInputManager:SendKeyEvent(false, btn, false, game)
    end
    )
end
)
end
)
end
end
end
) pcall(
function()
local cas = game:GetService("ContextActionService")
for _, actName in ipairs({ "item", "Item", "parry", "Parry", "Dagger", "dagger" })do
    pcall(
    function() cas:CallFunction(actName, Enum.UserInputState.Begin, nil) task.delay(0.04,
    function() pcall(
    function() cas:CallFunction(actName, Enum.UserInputState.End, nil)
end
)
end
)
end
)
end
end
) task.delay(0.85,
function()
if isParryResolving then
    isParryResolving = false
end
end
)
end
if Hypnosis.Settings["Auto Parry_Bind"] = = "E"then
    UpdateSetting("Auto Parry_Bind", "None")
    if Hypnosis.Setters["Auto Parry_Bind"]then
        pcall(Hypnosis.Setters["Auto Parry_Bind"], "None")
    end
end
local cachedKillers = { }
local lastKillerScanTick = 0
local
function getCachedKillers()
local now = tick()
if(now - lastKillerScanTick) < 0.5 and # cachedKillers > 0 then
    local stillValid = true
    for _, k in ipairs(cachedKillers)do
        if not k or not k.Parent then
            stillValid = false
            break
        end
    end
    if stillValid then
        return cachedKillers
    end
end
lastKillerScanTick = now table.clear(cachedKillers)
for _, p in ipairs(Players:GetPlayers())do
    if p ~ = LocalPlayer then
        local isK = isKiller(p)
        if not isK then
            if p:GetAttribute("Role") = = "Killer" or p:GetAttribute("IsKiller") = = true then
                isK = true
                elseif p.Character and(p.Character:GetAttribute("Role") = = "Killer" or p.Character:GetAttribute("IsKiller") = = true or p.Character:GetAttribute("MorphedKiller") ~ = nil)then
                    isK = true
                end
            end
            if not isK then
                local team = p.Team
                if team then
                    local tName = team.Name:lower()
                    if tName:find("killer") or tName:find("slasher") or tName:find("hunter") or tName:find("monster")then
                        isK = true
                    end
                end
            end
            if isK and p.Character and p.Character:FindFirstChild("HumanoidRootPart")then
                table.insert(cachedKillers, p.Character)
            end
        end
    end
    if # cachedKillers = = 0 then
        local kFolder = workspace:FindFirstChild("Killers")
        if kFolder then
            for _, child in ipairs(kFolder:GetChildren())do
                if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") and child:FindFirstChild("HumanoidRootPart")then
                    table.insert(cachedKillers, child)
                end
            end
        end
    end
    if # cachedKillers = = 0 then
        for _, c in ipairs(workspace:GetChildren())do
            if c:IsA("Model") and c ~ = LocalPlayer.Character then
                local isK = false
                if c:FindFirstChild("MorphedKiller") or c:GetAttribute("MorphedKiller") or(CollectionService and CollectionService:HasTag(c, "Killer"))then
                    isK = true
                    else
                        local cName = c.Name:lower()
                        if cName = = "killer" or string.find(cName, "slasher") or string.find(cName, "veil") or string.find(cName, "stalker") or string.find(cName, "masked") or string.find(cName, "abysswalker")then
                            isK = true
                        end
                    end
                    if isK and c:FindFirstChildOfClass("Humanoid") and c:FindFirstChild("HumanoidRootPart")then
                        table.insert(cachedKillers, c)
                    end
                end
            end
        end
        return cachedKillers
    end
    Hypnosis.GetCachedKillers = getCachedKillers
    local
    function isAttackTrack(track)
    if not track then
        return false
    end
    local tName =(track.Name or ""):lower()
    local animObj = track.Animation
    local aName = animObj and(animObj.Name or ""):lower() or ""
    local animId = animObj and string.match(tostring(animObj.AnimationId), "%d+") or ""
    if animId = = "100014992013740"then
        return true
    end
    if tName:find("idle") or tName:find("walk") or tName:find("run") or tName:find("locomotion") or tName:find("crouch") or tName:find("jump") or tName:find("fall")then
        return false
    end
    if aName:find("idle") or aName:find("walk") or aName:find("run") or aName:find("locomotion") or aName:find("crouch") or aName:find("jump") or aName:find("fall")then
        return false
    end
    if tName:find("vault") or tName:find("break") or tName:find("pallet") or tName:find("carry") or tName:find("hook") or tName:find("pickup") or tName:find("drop")then
        return false
    end
    if tName:find("attack") or tName:find("slash") or tName:find("swing") or tName:find("m1") or tName:find("m2") or tName:find("lunge") or tName:find("strike") or tName:find("heavy") or tName:find("hit") or tName:find("slice") or tName:find("chop") or tName:find("stab")then
        return true
    end
    if aName:find("attack") or aName:find("slash") or aName:find("swing") or aName:find("m1") or aName:find("m2") or aName:find("lunge") or aName:find("strike") or aName:find("heavy") or aName:find("hit") or aName:find("slice") or aName:find("chop") or aName:find("stab")then
        return true
    end
    local prio = track.Priority
    if prio = = Enum.AnimationPriority.Action or prio = = Enum.AnimationPriority.Action2 or prio = = Enum.AnimationPriority.Action3 or prio = = Enum.AnimationPriority.Action4 then
        return true
    end
    return false
end
local monitoredAnimators = { }
local lastBarStatus = ""
local lastBarColor = nil
local lastBarWidth = - 1
local lastParryMap = cachedMap
local
function resetParryState() isParryOnCooldown = false isPermanentCooldown = false isParryResolving = false cooldownEndTime = 0 maxCooldownReceived = 60 lastParryTick = 0 lastBarStatus = "" lastBarColor = nil lastBarWidth = - 1
if barStatusLbl then
    barStatusLbl.Text = "READY" barStatusLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
end
if barFill then
    barFill.Size = UDim2.new(1, 0, 1, 0) barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
end
Hypnosis.ParryLiveStatus = "READY" Hypnosis.ParryLiveColor = Color3.fromRGB(255, 255, 255)
end
Hypnosis.ResetParryState = resetParryState
local
function bindParryCharReset(c)
if not c then
    return
end
pcall(
function()
local hum = c:FindFirstChildWhichIsA("Humanoid") or c:WaitForChild("Humanoid", 5)
if hum then
    hum.Died:Connect(resetParryState)
end
end
)
end
pcall(
function() LocalPlayer:GetPropertyChangedSignal("Team"):Connect(resetParryState)
local tObj = LocalPlayer:FindFirstChild("Team")
if tObj then
    tObj.ChildAdded:Connect(resetParryState) tObj.ChildRemoved:Connect(resetParryState)
    if tObj:IsA("ValueBase")then
        tObj.Changed:Connect(resetParryState)
    end
end
LocalPlayer.CharacterAdded:Connect(
function(newChar) resetParryState() task.spawn(bindParryCharReset, newChar)
end
)
if LocalPlayer.Character then
    task.spawn(bindParryCharReset, LocalPlayer.Character)
end
end
)
local parryConn = RunService.RenderStepped:Connect(
function(dt)
if cachedMap ~ = lastParryMap then
    lastParryMap = cachedMap resetParryState()
end
if isKiller(LocalPlayer) or not isInActiveGameTeam(LocalPlayer)then
    if isPermanentCooldown or isParryOnCooldown or isParryResolving then
        resetParryState()
    end
    if radiusAdornment.Visible then
        radiusAdornment.Visible = false
    end
    if overlayBar.Visible then
        overlayBar.Visible = false
    end
    Hypnosis.ParryLiveStatus = nil currentAlpha = 0.0
    return
end
local isEnabled =(Hypnosis.Settings["Auto Parry_Enabled"] = = true)
if not isEnabled then
    if radiusAdornment.Visible then
        radiusAdornment.Visible = false
    end
    if overlayBar.Visible then
        overlayBar.Visible = false
    end
    Hypnosis.ParryLiveStatus = nil currentAlpha = 0.0
    return
end
local targetRadius = tonumber(Hypnosis.Settings["Auto Parry_Parry Radius"]) or 14
local isVisualActive = isSettingActive("Auto Parry", "View Parry Radius") = = true
local inRangeVisual = isSettingActive("Auto Parry", "View Radius In-Range") = = true
local faceCheck = isSettingActive("Auto Parry", "Face Directional Check") = = true
local showOverlay = isSettingActive("Auto Parry", "Parry Cooldown Overlay") = = true
local overlayType = tonumber(Hypnosis.Settings["Auto Parry_Overlay Type"]) or 1
local maxAngle = tonumber(Hypnosis.Settings["Auto Parry_Directional Angle"]) or 80
local myChar = LocalPlayer.Character or workspace:FindFirstChild(LocalPlayer.Name)
local myHrp = myChar and(myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChild("Torso"))
local myHum = myChar and myChar:FindFirstChildWhichIsA("Humanoid")
local isAlive = myChar and myHrp and myHum and(myHum.Health > 0)
if not isAlive and(isPermanentCooldown or isParryOnCooldown or isParryResolving)then
    resetParryState()
end
if showOverlay and isAlive then
    local isKeybinds =(overlayType = = 2)
    if isKeybinds then
        if overlayBar.Visible then
            overlayBar.Visible = false
        end
        else
            if not overlayBar.Visible then
                overlayBar.Visible = true
            end
        end
        local stateText = "READY"
        local stateColor = Color3.fromRGB(255, 255, 255)
        local fillFrac = 1.0
        if isParryResolving then
            stateText = "PARRYING" stateColor = Color3.fromRGB(255, 200, 50) fillFrac = 1.0
            elseif isPermanentCooldown then
                stateText = "LOCKED" stateColor = Color3.fromRGB(255, 55, 60) fillFrac = 0.0
                elseif isParryOnCooldown and cooldownEndTime > tick()then
                    local remaining = cooldownEndTime - tick()
                    local total = math.max(1, maxCooldownReceived) fillFrac = math.clamp(1 -(remaining / total), 0, 1) stateText = string.format("%.1fs", remaining) stateColor = Color3.fromRGB(200, 200, 205)
                end
                Hypnosis.ParryLiveStatus = stateText Hypnosis.ParryLiveColor = stateColor
                if not isKeybinds then
                    if lastBarStatus ~ = stateText then
                        lastBarStatus = stateText barStatusLbl.Text = stateText
                    end
                    if lastBarColor ~ = stateColor then
                        lastBarColor = stateColor barStatusLbl.TextColor3 = stateColor barFill.BackgroundColor3 = stateColor
                    end
                    local roundedWidth = math.floor(fillFrac * 100) / 100
                    if lastBarWidth ~ = roundedWidth then
                        lastBarWidth = roundedWidth barFill.Size = UDim2.new(fillFrac, 0, 1, 0)
                    end
                end
                else
                    if overlayBar.Visible then
                        overlayBar.Visible = false
                    end
                    Hypnosis.ParryLiveStatus = nil
                end
                local killers = isAlive and getCachedKillers() or { }
                local nearestKiller = nil
                local nearestDist = math.huge
                local killerInRange = false
                if isAlive and myHrp then
                    for _, k in ipairs(killers)do
                        local kHrp = k:FindFirstChild("HumanoidRootPart") or k:FindFirstChild("Torso") or k.PrimaryPart
                        local kHum = k:FindFirstChildOfClass("Humanoid")
                        if kHrp and kHum and kHum.Health > 0 then
                            local d =(kHrp.Position - myHrp.Position).Magnitude
                            if d < nearestDist then
                                nearestDist = d nearestKiller = k
                            end
                        end
                    end
                    if nearestKiller and nearestDist < = targetRadius then
                        local kHrp = nearestKiller:FindFirstChild("HumanoidRootPart") or nearestKiller:FindFirstChild("Torso") or nearestKiller.PrimaryPart
                        if kHrp then
                            local passesFace = true
                            if faceCheck then
                                local toPlayer = myHrp.Position - kHrp.Position
                                local flatToPlayer = Vector3.new(toPlayer.X, 0, toPlayer.Z)
                                if flatToPlayer.Magnitude > 0.05 then
                                    flatToPlayer = flatToPlayer.Unit
                                    local killerLook = Vector3.new(kHrp.CFrame.LookVector.X, 0, kHrp.CFrame.LookVector.Z).Unit
                                    local dot = math.clamp(killerLook:Dot(flatToPlayer), - 1, 1)
                                    local angleDeg = math.deg(math.acos(dot))
                                    if angleDeg > maxAngle then
                                        passesFace = false
                                    end
                                end
                            end
                            if passesFace then
                                killerInRange = true
                            end
                        end
                    end
                end
                currentRadius = currentRadius +(targetRadius - currentRadius) * math.clamp(dt * 12, 0, 1)
                local shouldShowRadius = false
                if isVisualActive and isAlive then
                    if inRangeVisual then
                        shouldShowRadius = killerInRange
                        else
                            shouldShowRadius = true
                        end
                    end
                    local targetAlpha = shouldShowRadius and 0.55 or 0.0 currentAlpha = currentAlpha +(targetAlpha - currentAlpha) * math.clamp(dt * 7, 0, 1)
                    if currentAlpha > 0.005 and isAlive then
                        local curCam = workspace.CurrentCamera or Camera
                        if curCam and radiusAdornment.Parent ~ = curCam then
                            radiusAdornment.Parent = curCam
                        end
                        radiusAdornment.Visible = true radiusAdornment.Adornee = myHrp radiusAdornment.CFrame = CFrame.new(0, - 2.5, 0) * CFrame.Angles(math.rad(90), 0, 0) radiusAdornment.Radius = currentRadius radiusAdornment.InnerRadius = math.max(0, currentRadius - 0.3)
                        local radColor = getRadiusColor() radiusAdornment.Color3 = radColor radiusAdornment.Transparency = 1 - currentAlpha
                        else
                            if radiusAdornment.Visible then
                                radiusAdornment.Visible = false
                            end
                        end
                        if not isEnabled or not isAlive then
                            return
                        end
                        if not nearestKiller or nearestDist > currentRadius then
                            return
                        end
                        local kHrp = nearestKiller:FindFirstChild("HumanoidRootPart") or nearestKiller:FindFirstChild("Torso") or nearestKiller.PrimaryPart
                        local kHum = nearestKiller:FindFirstChildOfClass("Humanoid")
                        if not kHrp or not kHum or kHum.Health < = 0 then
                            return
                        end
                        if faceCheck then
                            local toPlayer = myHrp.Position - kHrp.Position
                            local flatToPlayer = Vector3.new(toPlayer.X, 0, toPlayer.Z)
                            if flatToPlayer.Magnitude > 0.05 then
                                flatToPlayer = flatToPlayer.Unit
                                local killerLook = Vector3.new(kHrp.CFrame.LookVector.X, 0, kHrp.CFrame.LookVector.Z).Unit
                                local dot = math.clamp(killerLook:Dot(flatToPlayer), - 1, 1)
                                local angleDeg = math.deg(math.acos(dot))
                                if angleDeg > maxAngle then
                                    return
                                end
                            end
                        end
                        local kAnimator = kHum:FindFirstChildOfClass("Animator")
                        if kAnimator and not monitoredAnimators[kAnimator]then
                            monitoredAnimators[kAnimator] = true
                            local aConn = kAnimator.AnimationPlayed:Connect(
                            function(track)
                            if isAttackTrack(track) and canParry(myChar, myHum, myHrp)then
                                local curDist =(kHrp.Position - myHrp.Position).Magnitude
                                if curDist < = currentRadius then
                                    executeParry(myChar, myHum, myHrp, kHrp.Position)
                                end
                            end
                        end
                        ) table.insert(Hypnosis.Connections, aConn)
                    end
                    if canParry(myChar, myHum, myHrp)then
                        local isAttacking = false
                        if kAnimator then
                            for _, track in ipairs(kAnimator:GetPlayingAnimationTracks())do
                                if isAttackTrack(track)then
                                    isAttacking = true
                                    break
                                end
                            end
                        end
                        if not isAttacking then
                            if nearestKiller:GetAttribute("Attacking") = = true or nearestKiller:GetAttribute("m1") = = true or nearestKiller:GetAttribute("M1") = = true or nearestKiller:GetAttribute("m2") = = true or nearestKiller:GetAttribute("M2") = = true or nearestKiller:GetAttribute("Slash") = = true or nearestKiller:GetAttribute("Slashing") = = true or nearestKiller:GetAttribute("Swing") = = true or nearestKiller:GetAttribute("AbysswalkerSlashViewmodelLevel") = = true or nearestKiller:GetAttribute("Lunge") = = true or nearestKiller:GetAttribute("Lunging") = = true or nearestKiller:GetAttribute("HeavyAttacking") = = true then
                                isAttacking = true
                            end
                        end
                        if isAttacking then
                            executeParry(myChar, myHum, myHrp, kHrp.Position)
                        end
                    end
                end
                ) table.insert(Hypnosis.Connections, parryConn)
            end
