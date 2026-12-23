local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer
local playerWaitStarted = os.clock()
while not LocalPlayer and os.clock() - playerWaitStarted < 30 do
task.wait(0.1)
LocalPlayer = Players.LocalPlayer
end
if not LocalPlayer then
error("MIAU HUB: jogador local não foi carregado após 30 segundos.")
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 20)
if not PlayerGui then
error("MIAU HUB: PlayerGui não foi encontrado.")
end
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
local Session = {Alive = true, Connections = {}, CleanupCallbacks = {}}
local Connections = Session.Connections
local GUI
local function TrackConnection(connection)
if connection then
table.insert(Connections, connection)
end
return connection
end
Environment.MIAU_HUB_CLEANUP = function()
if not Session.Alive then return end
Session.Alive = false
for _, connection in ipairs(Connections) do
pcall(function() connection:Disconnect() end)
end
for _, callback in ipairs(Session.CleanupCallbacks) do
pcall(callback)
end
if GUI then
pcall(function() GUI:Destroy() end)
end
end
local GUI_PARENT = PlayerGui
local OLD_GUI_NAMES = {
    MIAU_HUB_EXECUTOR = true,
    TGKHub = true,
    MiauHub = true,
    MIAU_HUB = true
}
for _, oldGui in ipairs(PlayerGui:GetChildren()) do
    if oldGui:IsA("ScreenGui") and OLD_GUI_NAMES[oldGui.Name] then
        pcall(function()
            oldGui:Destroy()
        end)
    end
end
GUI = Instance.new("ScreenGui")
GUI.Name = "MIAU_HUB_EXECUTOR"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 1000000
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Enabled = true
GUI.Parent = PlayerGui
if GUI.Parent ~= PlayerGui then
error("MIAU HUB: não foi possível adicionar a interface ao PlayerGui.")
end
print("MIAU HUB: interface criada em " .. GUI_PARENT:GetFullName())
local PlayerESP = true
local NPCESP = true
local PNGESP = true
local AutoSkillCheck = false
local Minimized = false
local MenuOpen = false
local TrackedModels = {}
local Highlights = {}
local PlayerConnections = {}
local NPC_COLOR = Color3.fromRGB(255, 145, 0)
local CAT_IMAGE = "rbxassetid://98334096713487"
local CAT_THUMB = "rbxthumb://type=Asset&id=98334096713487&w=150&h=150"
local Overlay = Instance.new("Frame")
Overlay.Name = "SystemOverlay"
Overlay.Size = UDim2.fromScale(1, 1)
Overlay.BackgroundColor3 = Color3.new(0, 0, 0)
Overlay.BackgroundTransparency = 0.28
Overlay.BorderSizePixel = 0
Overlay.Visible = false
Overlay.ZIndex = 50
Overlay.Parent = GUI
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0.86, 0, 0.76, 0)
MainFrame.Position = UDim2.fromScale(0.5, 0.5)
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.ZIndex = 200
MainFrame.Parent = Overlay
local SizeLimit = Instance.new("UISizeConstraint")
SizeLimit.MinSize = Vector2.new(270, 300)
SizeLimit.MaxSize = Vector2.new(620, 520)
SizeLimit.Parent = MainFrame
local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 9)
Corner.Parent = MainFrame
local Header = Instance.new("Frame")
Header.Name = "Header"
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
Header.BorderSizePixel = 0
Header.Active = true
Header.ZIndex = 201
Header.Parent = MainFrame
local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 9)
HeaderCorner.Parent = Header
local DragArea = Instance.new("TextButton")
DragArea.Name = "DragArea"
DragArea.Size = UDim2.new(1, -42, 1, 0)
DragArea.BackgroundTransparency = 1
DragArea.Text = "MIAU HUB"
DragArea.TextColor3 = Color3.new(1, 1, 1)
DragArea.TextSize = 15
DragArea.Font = Enum.Font.GothamBold
DragArea.AutoButtonColor = false
DragArea.Active = true
DragArea.ZIndex = 202
DragArea.Parent = Header
local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "Minimize"
MinimizeButton.Size = UDim2.fromOffset(32, 28)
MinimizeButton.Position = UDim2.new(1, -36, 0, 5)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
MinimizeButton.Text = "-"
MinimizeButton.TextColor3 = Color3.new(1, 1, 1)
MinimizeButton.TextSize = 20
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.ZIndex = 202
MinimizeButton.Parent = Header
local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = MinimizeButton
local OpenButton = Instance.new("ImageButton")
OpenButton.Name = "MiauOpenButton"
OpenButton.Size = UDim2.fromOffset(72, 72)
OpenButton.Position = UDim2.fromScale(0.5, 0.5)
OpenButton.AnchorPoint = Vector2.new(0.5, 0.5)
OpenButton.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
OpenButton.BackgroundTransparency = 0
OpenButton.Image = CAT_IMAGE
OpenButton.ScaleType = Enum.ScaleType.Fit
OpenButton.AutoButtonColor = false
OpenButton.Active = true
OpenButton.ZIndex = 100
OpenButton.Parent = GUI
local OpenCorner = Instance.new("UICorner")
OpenCorner.CornerRadius = UDim.new(1, 0)
OpenCorner.Parent = OpenButton
local OpenStroke = Instance.new("UIStroke")
OpenStroke.Color = Color3.fromRGB(100, 100, 115)
OpenStroke.Thickness = 2
OpenStroke.Parent = OpenButton
OpenButton.Visible = true
OpenButton.Active = true
OpenButton.ZIndex = 1000
local CatFallback = Instance.new("TextLabel")
CatFallback.Name = "CatFallback"
CatFallback.Size = UDim2.fromScale(1, 1)
CatFallback.BackgroundTransparency = 1
CatFallback.Text = "🐱"
CatFallback.TextSize = 24
CatFallback.Visible = true
CatFallback.ZIndex = 1001
CatFallback.Parent = OpenButton
task.spawn(function()
pcall(function()
ContentProvider:PreloadAsync({OpenButton})
end)
task.wait(1)
if not OpenButton.IsLoaded then
OpenButton.Image = CAT_THUMB
pcall(function()
ContentProvider:PreloadAsync({OpenButton})
end)
task.wait(1.5)
end
if OpenButton.IsLoaded then
CatFallback.Visible = false
OpenButton.ImageTransparency = 0
else
OpenButton.ImageTransparency = 1
CatFallback.Visible = true
end
end)
local Tabs = Instance.new("Frame")
Tabs.Name = "Tabs"
Tabs.Position = UDim2.fromOffset(8, 46)
Tabs.Size = UDim2.new(1, -16, 0, 34)
Tabs.BackgroundTransparency = 1
Tabs.ZIndex = 202
Tabs.Parent = MainFrame
local function MakeTab(name, x)
local button = Instance.new("TextButton")
button.Name = name
button.Size = UDim2.new(0.5, -4, 1, 0)
button.Position = UDim2.new(x, 0, 0, 0)
button.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
button.Text = name
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 13
button.Font = Enum.Font.GothamBold
button.ZIndex = 203
button.Parent = Tabs
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = button
return button
end
local ESPTab = MakeTab("ESP", 0)
local TGKTab = MakeTab("TGK", 0.5)
local Content = Instance.new("Frame")
Content.Name = "Content"
Content.Position = UDim2.fromOffset(8, 88)
Content.Size = UDim2.new(1, -16, 1, -96)
Content.BackgroundTransparency = 1
Content.ZIndex = 202
Content.Parent = MainFrame
local function CreateButton(name, text, position, parent)
local button = Instance.new("TextButton")
button.Name = name
button.Size = UDim2.new(1, 0, 0, 39)
button.Position = position
button.BackgroundColor3 = Color3.fromRGB(45, 45, 58)
button.Text = text
button.TextColor3 = Color3.new(1, 1, 1)
button.TextSize = 13
button.Font = Enum.Font.GothamBold
button.ZIndex = 203
button.Parent = parent
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 7)
corner.Parent = button
return button
end
local function CreateLabel(text, position, parent, height)
local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, 0, 0, height or 32)
label.Position = position
label.BackgroundTransparency = 1
label.Text = text
label.TextColor3 = Color3.fromRGB(190, 190, 200)
label.TextSize = 12
label.Font = Enum.Font.Gotham
label.TextWrapped = true
label.ZIndex = 203
label.Parent = parent
return label
end
local function BindDrag(handle, target, onClick)
    local dragging = false
    local moved = false
    local activeInput = nil
    local dragStart = nil
    local startCenter = nil

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            activeInput = input
            dragStart = input.Position
            startCenter = target.AbsolutePosition + (target.AbsoluteSize / 2)
        end
    end)

    TrackConnection(UserInputService.InputChanged:Connect(function(input)
        if not dragging or not activeInput then
            return
        end

        local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
            and activeInput.UserInputType == Enum.UserInputType.MouseButton1
        local isTouchMove = input == activeInput
            or (input.UserInputType == Enum.UserInputType.Touch
                and activeInput.UserInputType == Enum.UserInputType.Touch)

        if not isMouseMove and not isTouchMove then
            return
        end

        local delta = input.Position - dragStart
        if math.abs(delta.X) > 5 or math.abs(delta.Y) > 5 then
            moved = true
        end

        local camera = Workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
        local half = target.AbsoluteSize / 2
        local centerX = math.clamp(startCenter.X + delta.X, half.X, viewport.X - half.X)
        local centerY = math.clamp(startCenter.Y + delta.Y, half.Y, viewport.Y - half.Y)

        target.Position = UDim2.fromOffset(centerX, centerY)
        target.AnchorPoint = Vector2.new(0.5, 0.5)
    end))

    TrackConnection(UserInputService.InputEnded:Connect(function(input)
        if not dragging or not activeInput then
            return
        end

        local ended = input == activeInput
            or (input.UserInputType == Enum.UserInputType.MouseButton1
                and activeInput.UserInputType == Enum.UserInputType.MouseButton1)

        if ended then
            dragging = false
            activeInput = nil
            if onClick and not moved then
                onClick()
            end
        end
    end))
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
local name = string.lower(model.Name)
return string.find(name, "png", 1, true) ~= nil
or model:GetAttribute("PNG") == true
or CollectionService:HasTag(model, "NPCs-PNG")
end
local function ParseRichColor(text)
if not text then
return nil
end
local hex = string.match(text, "#(%x%x%x%x%x%x)")
if not hex then
return nil
end
local r = tonumber(string.sub(hex, 1, 2), 16)
local g = tonumber(string.sub(hex, 3, 4), 16)
local b = tonumber(string.sub(hex, 5, 6), 16)
return Color3.fromRGB(r, g, b)
end
local function GetNameColor(model)
local player = GetPlayerFromModel(model)
if not player then
return NPC_COLOR
end
local humanoid = model:FindFirstChildOfClass("Humanoid")
local possibleNames = {
model.Name,
player.Name,
player.DisplayName
}
if humanoid then
table.insert(possibleNames, humanoid.DisplayName)
table.insert(possibleNames, humanoid.Name)
end
for _, object in ipairs(model:GetDescendants()) do
if object:IsA("BillboardGui") then
for _, label in ipairs(object:GetDescendants()) do
if label:IsA("TextLabel") then
for _, name in ipairs(possibleNames) do
if name and name ~= "" and string.find(
string.lower(label.Text),
string.lower(name),
1,
true
) then
local color = ParseRichColor(label.Text)
return color or label.TextColor3
end
end
end
end
end
end
for _, attribute in ipairs({"NameColor", "ESPColor", "DisplayColor"}) do
local value = model:GetAttribute(attribute)
if typeof(value) == "Color3" then
return value
end
end
if player.Team then
return player.TeamColor.Color
end
return Color3.fromRGB(255, 255, 255)
end
local function RemoveHighlight(model)
if not model then
return
end
local highlight = Highlights[model]
if highlight then
highlight:Destroy()
Highlights[model] = nil
end
end
local function RefreshModel(model)
if not model or not model.Parent then
RemoveHighlight(model)
return
end
local humanoid = model:FindFirstChildOfClass("Humanoid")
if not humanoid or humanoid.Health <= 0 then
RemoveHighlight(model)
return
end
local player = GetPlayerFromModel(model)
local png = not player and IsPNG(model)
if player and not PlayerESP then
RemoveHighlight(model)
return
end
if not player and png and not PNGESP then
RemoveHighlight(model)
return
end
if not player and not png and not NPCESP then
RemoveHighlight(model)
return
end
local highlight = Highlights[model]
if not highlight or not highlight.Parent then
highlight = Instance.new("Highlight")
highlight.Name = "LocalESP"
highlight.Adornee = model
highlight.FillTransparency = 1
highlight.OutlineTransparency = 0
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Parent = model
Highlights[model] = highlight
end
highlight.OutlineColor = player and GetNameColor(model) or NPC_COLOR
end
local function RegisterModel(model)
if not model or not model:IsA("Model") then
return
end
if not model:FindFirstChildOfClass("Humanoid") then
return
end
if GetPlayerFromModel(model) == LocalPlayer then
return
end
TrackedModels[model] = true
RefreshModel(model)
end
local function RefreshAll()
for model in pairs(TrackedModels) do
if not model.Parent then
RemoveHighlight(model)
TrackedModels[model] = nil
else
RefreshModel(model)
end
end
for _, player in ipairs(Players:GetPlayers()) do
if player.Character then
RegisterModel(player.Character)
end
end
end
local function UpdateButton(button, label, enabled)
button.Text = label .. ": " .. (enabled and "ON" or "OFF")
button.BackgroundColor3 = enabled
and Color3.fromRGB(35, 110, 65)
or Color3.fromRGB(45, 45, 58)
end
local function ClearContent()
for _, child in ipairs(Content:GetChildren()) do
child:Destroy()
end
end
local function RenderESP()
ClearContent()
local playerButton = CreateButton(
"PlayerESP",
"ESP PLAYER: " .. (PlayerESP and "ON" or "OFF"),
UDim2.fromOffset(0, 0),
Content
)
local npcButton = CreateButton(
"NPCESP",
"ESP NPC: " .. (NPCESP and "ON" or "OFF"),
UDim2.fromOffset(0, 47),
Content
)
local pngButton = CreateButton(
"PNGESP",
"ESP NPCs-PNG: " .. (PNGESP and "ON" or "OFF"),
UDim2.fromOffset(0, 94),
Content
)
UpdateButton(playerButton, "ESP PLAYER", PlayerESP)
UpdateButton(npcButton, "ESP NPC", NPCESP)
UpdateButton(pngButton, "ESP NPCs-PNG", PNGESP)
playerButton.MouseButton1Click:Connect(function()
PlayerESP = not PlayerESP
UpdateButton(playerButton, "ESP PLAYER", PlayerESP)
RefreshAll()
end)
npcButton.MouseButton1Click:Connect(function()
NPCESP = not NPCESP
UpdateButton(npcButton, "ESP NPC", NPCESP)
RefreshAll()
end)
pngButton.MouseButton1Click:Connect(function()
PNGESP = not PNGESP
UpdateButton(pngButton, "ESP NPCs-PNG", PNGESP)
RefreshAll()
end)
end
local VirtualInputManager
pcall(function()
VirtualInputManager = game:GetService("VirtualInputManager")
end)
local LIMINAR = false
local GENESP = false
local SkillHeartbeatConnection = nil
local SkillTriggered = false
local SkillInitToken = 0
local LiminarHighlights = {}
local GeneratorHighlights = {}
local GeneratorProgressState = {}
local GeneratorBrokenState = {}
local GeneratorExpiry = {}
local LastFeatureScan = 0
local TouchID = 8822
local ActionPath = "Survivor-mob.Controls.action.check"
local function GetGameValue(obj, name)
if not obj then return nil end
local attr = obj:GetAttribute(name)
if attr ~= nil then return attr end
local child = obj:FindFirstChild(name, true)
if child then
local ok, value = pcall(function()
return child.Value
end)
if ok then return value end
end
return nil
end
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
if not button or not button:IsA("GuiObject") or not button.Visible then return end
if not GuiIsVisible(button) then return end
local position = button.AbsolutePosition
local size = button.AbsoluteSize
local inset = GuiService:GetGuiInset()
local x = position.X + size.X / 2 + inset.X
local y = position.Y + size.Y / 2 + inset.Y
local sent = false
if VirtualInputManager then
sent = pcall(function()
VirtualInputManager:SendTouchEvent(TouchID, 0, x, y)
task.wait(0.01)
VirtualInputManager:SendTouchEvent(TouchID, 2, x, y)
end)
end
if not sent and button:IsA("GuiButton") then
pcall(function() button:Activate() end)
end
end
local function StopSkillCheck()
if SkillHeartbeatConnection then
SkillHeartbeatConnection:Disconnect()
SkillHeartbeatConnection = nil
end
SkillTriggered = false
end
local function StartSkillCheckFor(check, line, goal)
if SkillHeartbeatConnection then
SkillHeartbeatConnection:Disconnect()
SkillHeartbeatConnection = nil
end
SkillTriggered = false
SkillHeartbeatConnection = RunService.Heartbeat:Connect(function()
if not Session.Alive or not AutoSkillCheck then
if SkillHeartbeatConnection then
SkillHeartbeatConnection:Disconnect()
SkillHeartbeatConnection = nil
end
return
end
if not check.Parent or not line.Parent or not goal.Parent then
if SkillHeartbeatConnection then
SkillHeartbeatConnection:Disconnect()
SkillHeartbeatConnection = nil
end
return
end
if not GuiIsVisible(check) then
SkillTriggered = false
return
end
local teamName = LocalPlayer.Team and LocalPlayer.Team.Name or ""
if teamName ~= "Survivors" then
SkillTriggered = false
return
end
local relativeAngle = (line.Rotation - goal.Rotation) % 360
local inside = relativeAngle >= 101 and relativeAngle <= 115
if inside and not SkillTriggered then
SkillTriggered = true
TriggerMobileButton()
elseif not inside then
SkillTriggered = false
end
end)
TrackConnection(SkillHeartbeatConnection)
end
local function WaitForDescendant(parent, name, timeout)
local started = os.clock()
repeat
if not Session.Alive or not AutoSkillCheck then return nil end
local found = parent:FindFirstChild(name, true)
if found then return found end
task.wait(0.2)
until os.clock() - started >= timeout
return nil
end
local function InitializeAutobuy()
StopSkillCheck()
SkillInitToken += 1
local token = SkillInitToken
if not AutoSkillCheck then return end
task.spawn(function()
local prompt = WaitForDescendant(PlayerGui, "SkillCheckPromptGui", 60)
if not prompt or token ~= SkillInitToken then return end
local check = WaitForDescendant(prompt, "Check", 10)
if not check or token ~= SkillInitToken then return end
local line = WaitForDescendant(check, "Line", 10)
local goal = WaitForDescendant(check, "Goal", 10)
if not line or not goal or not AutoSkillCheck or not Session.Alive or token ~= SkillInitToken then return end
StartSkillCheckFor(check, line, goal)
end)
end
local function IsLocalPlayerChased()
local character = LocalPlayer.Character
return GetGameValue(LocalPlayer, "IsChased") == true
or GetGameValue(character, "IsChased") == true
end
local function FindAdornee(object)
if object:IsA("BasePart") then return object end
if object:IsA("Model") then
return object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart", true)
end
return object:FindFirstChildWhichIsA("BasePart", true)
end
local function SetTimedHighlight(object, name, color, duration, storage)
if not object or not object.Parent then return end
local adornee = object
if not object:IsA("Model") and not object:IsA("BasePart") then
adornee = FindAdornee(object)
end
if not adornee then return end
local highlight = storage[object]
if not highlight or not highlight.Parent then
highlight = Instance.new("Highlight")
highlight.Name = name
highlight.FillTransparency = 0.78
highlight.OutlineTransparency = 0.05
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Parent = object
storage[object] = highlight
end
highlight.Adornee = adornee
highlight.FillColor = color
highlight.OutlineColor = color
if duration then
GeneratorExpiry[object] = os.clock() + duration
end
end
local function ClearHighlightMap(storage)
for object, highlight in pairs(storage) do
if highlight then pcall(function() highlight:Destroy() end) end
storage[object] = nil
end
end
table.insert(Session.CleanupCallbacks, function()
StopSkillCheck()
for model, highlight in pairs(Highlights) do
if highlight then pcall(function() highlight:Destroy() end) end
Highlights[model] = nil
end
ClearHighlightMap(LiminarHighlights)
ClearHighlightMap(GeneratorHighlights)
table.clear(GeneratorExpiry)
end)
local function GetMapGenerators()
local map = Workspace:FindFirstChild("Map", true) or Workspace
local result = {}
for _, object in ipairs(map:GetDescendants()) do
if string.lower(object.Name) == "generator" and (object:IsA("Model") or object:IsA("BasePart")) then
table.insert(result, object)
end
end
return result
end
local function ReadGeneratorProgress(generator)
local value = GetGameValue(generator, "RepairProgress")
if value == nil then value = GetGameValue(generator, "Progress") end
if type(value) ~= "number" then return nil end
if value > 0 and value <= 1 then value = value * 100 end
return math.clamp(value, 0, 100)
end
local function IsGeneratorBroken(generator)
return GetGameValue(generator, "IsBroken") == true
or GetGameValue(generator, "Broken") == true
or GetGameValue(generator, "GeneratorBroken") == true
end
local function UpdateLiminar()
if not LIMINAR or not IsLocalPlayerChased() then
ClearHighlightMap(LiminarHighlights)
return
end
for _, object in ipairs(Workspace:GetDescendants()) do
local name = string.lower(object.Name)
if name == "window" or name == "pallet" or name == "palletwrong" then
SetTimedHighlight(object, "MiauLiminar", Color3.fromRGB(255, 70, 70), nil, LiminarHighlights)
end
end
for object, highlight in pairs(LiminarHighlights) do
if not object.Parent then
if highlight then highlight:Destroy() end
LiminarHighlights[object] = nil
end
end
end
local function UpdateGenESP()
if not GENESP then
ClearHighlightMap(GeneratorHighlights)
table.clear(GeneratorProgressState)
table.clear(GeneratorBrokenState)
table.clear(GeneratorExpiry)
return
end
local generators = GetMapGenerators()
for _, generator in ipairs(generators) do
local progress = ReadGeneratorProgress(generator)
local previousProgress = GeneratorProgressState[generator]
if progress ~= nil and previousProgress ~= nil and previousProgress < 100 and progress >= 100 then
for _, otherGenerator in ipairs(generators) do
SetTimedHighlight(otherGenerator, "MiauGenESP", Color3.fromRGB(180, 60, 255), 10, GeneratorHighlights)
end
end
if progress ~= nil then
GeneratorProgressState[generator] = progress
end
local broken = IsGeneratorBroken(generator)
local wasBroken = GeneratorBrokenState[generator]
if broken and wasBroken == false then
SetTimedHighlight(generator, "MiauGenESP", Color3.fromRGB(255, 65, 65), 8, GeneratorHighlights)
end
GeneratorBrokenState[generator] = broken
end
local now = os.clock()
for object, expiry in pairs(GeneratorExpiry) do
if not object.Parent or now >= expiry then
local highlight = GeneratorHighlights[object]
if highlight then highlight:Destroy() end
GeneratorHighlights[object] = nil
GeneratorExpiry[object] = nil
end
end
end
local function RenderTGK()
ClearContent()
CreateLabel("DISTRITO DA VIOLÊNCIA", UDim2.fromOffset(0, 0), Content, 28)
local skillButton = CreateButton(
"AutoSkillCheck",
"AUTO SKILLCHECK",
UDim2.fromOffset(0, 34),
Content
)
UpdateButton(skillButton, "AUTO SKILLCHECK", AutoSkillCheck)
skillButton.MouseButton1Click:Connect(function()
AutoSkillCheck = not AutoSkillCheck
UpdateButton(skillButton, "AUTO SKILLCHECK", AutoSkillCheck)
InitializeAutobuy()
end)
local liminarButton = CreateButton(
"Liminar",
"LIMINAR",
UDim2.fromOffset(0, 79),
Content
)
UpdateButton(liminarButton, "LIMINAR", LIMINAR)
liminarButton.MouseButton1Click:Connect(function()
LIMINAR = not LIMINAR
UpdateButton(liminarButton, "LIMINAR", LIMINAR)
if not LIMINAR then ClearHighlightMap(LiminarHighlights) end
end)
local genespButton = CreateButton(
"GenESP",
"GENESP",
UDim2.fromOffset(0, 124),
Content
)
UpdateButton(genespButton, "GENESP", GENESP)
genespButton.MouseButton1Click:Connect(function()
GENESP = not GENESP
UpdateButton(genespButton, "GENESP", GENESP)
if not GENESP then
ClearHighlightMap(GeneratorHighlights)
table.clear(GeneratorProgressState)
table.clear(GeneratorBrokenState)
table.clear(GeneratorExpiry)
end
end)
CreateLabel(
"LIMINAR: destaca pallets e janelas durante a perseguição. GENESP: geradores por 10s após concluir um e gerador quebrado por 8s.",
UDim2.fromOffset(0, 169),
Content,
45
)
end
local function RenderTab(tab)
ESPTab.BackgroundColor3 = tab == "ESP"
and Color3.fromRGB(70, 70, 90)
or Color3.fromRGB(45, 45, 58)
TGKTab.BackgroundColor3 = tab == "TGK"
and Color3.fromRGB(70, 70, 90)
or Color3.fromRGB(45, 45, 58)
if tab == "ESP" then
RenderESP()
else
RenderTGK()
end
end
ESPTab.MouseButton1Click:Connect(function()
RenderTab("ESP")
end)
TGKTab.MouseButton1Click:Connect(function()
RenderTab("TGK")
end)
MinimizeButton.MouseButton1Click:Connect(function()
Minimized = not Minimized
Tabs.Visible = not Minimized
Content.Visible = not Minimized
MainFrame.Size = Minimized
and UDim2.fromOffset(255, 38)
or UDim2.fromOffset(255, 320)
MinimizeButton.Text = Minimized and "+" or "-"
end)
BindDrag(DragArea, MainFrame)
local function ToggleMenu()
    MenuOpen = not MenuOpen
    Overlay.Visible = MenuOpen
    MainFrame.Visible = MenuOpen

    if MenuOpen then
        OpenButton.Size = UDim2.fromOffset(48, 48)
        OpenButton.Position = UDim2.new(1, -42, 0, 42)
    else
        OpenButton.Size = UDim2.fromOffset(72, 72)
    end
end

BindDrag(OpenButton, OpenButton, ToggleMenu)
local function WatchPlayer(player)
if player == LocalPlayer then
return
end
if PlayerConnections[player] then
PlayerConnections[player]:Disconnect()
end
PlayerConnections[player] = TrackConnection(player.CharacterAdded:Connect(function(character)
task.wait(0.5)
if Session.Alive then RegisterModel(character) end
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
PlayerConnections[player]:Disconnect()
PlayerConnections[player] = nil
end
if player.Character then
RemoveHighlight(player.Character)
TrackedModels[player.Character] = nil
end
end))
for _, object in ipairs(Workspace:GetDescendants()) do
if object:IsA("Model") and object:FindFirstChildOfClass("Humanoid") then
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
if object:IsA("Model") and TrackedModels[object] then
RemoveHighlight(object)
TrackedModels[object] = nil
end
end))
TrackConnection(LocalPlayer.CharacterAdded:Connect(function()
task.wait(1)
if Session.Alive and AutoSkillCheck then InitializeAutobuy() end
end))
TrackConnection(PlayerGui.DescendantAdded:Connect(function(object)
if object.Name == "SkillCheckPromptGui" and AutoSkillCheck and Session.Alive then
InitializeAutobuy()
end
end))
RenderTab("ESP")

MenuOpen = false
MainFrame.Visible = false
Overlay.Visible = false
OpenButton.Visible = true
OpenButton.Size = UDim2.fromOffset(72, 72)
OpenButton.Position = UDim2.fromScale(0.5, 0.5)
GUI.Enabled = true
task.spawn(function()
while Session.Alive do
task.wait(0.75)
if not Session.Alive then break end
if not GUI.Parent then
GUI.Parent = GUI_PARENT
end
GUI.Enabled = true
Overlay.Visible = MenuOpen
MainFrame.Visible = MenuOpen
RefreshAll()
local now = os.clock()
if now - LastFeatureScan >= 0.5 then
LastFeatureScan = now
UpdateLiminar()
UpdateGenESP()
end
end
end)
print("MIAU HUB carregado. GUI local ativa em " .. GUI_PARENT:GetFullName())
