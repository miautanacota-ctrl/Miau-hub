--[[
    MIAU HUB | CARREGADOR PRINCIPAL MODULAR
    PlaceId configurado: 93978595733734

    REGRAS DESTE PROJETO
    - O Hub principal cuida apenas da interface e do carregamento dos modulos.
    - Cada funcao fica em seu proprio arquivo Lua, com Start() e Stop().
    - Nenhum modulo e considerado publicado ate receber uma URL RAW verificada.
    - O UTL e global por padrao, mas pode ser bloqueado por PlaceId.
    - O TGK mostra somente as categorias cadastradas para o PlaceId atual.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local Environment = _G
if type(getgenv) == "function" then
    local ok, env = pcall(getgenv)
    if ok and type(env) == "table" then
        Environment = env
    end
end

local SETTINGS_KEY = "MIAU_HUB_MODULAR_SETTINGS_V2"
local settings = Environment[SETTINGS_KEY]
if type(settings) ~= "table" then
    settings = {}
    Environment[SETTINGS_KEY] = settings
end

local currentPlaceId = game.PlaceId

--[[
    MODULOS
    As URLs ficam vazias intencionalmente: os arquivos ainda nao foram
    publicados no GitHub. Depois de publicar e verificar cada URL RAW,
    somente o campo url daquele modulo deve ser preenchido.

    Contrato de cada arquivo remoto:
        local module = {}
        function module.Start() ... end
        function module.Stop() ... end
        return module
]]
local MODULES = {
    -- UTL / categoria ESP (global, exceto nos PlaceIds bloqueados)
    ESP_PLAYER = {
        file = "ESPPlayer.lua", url = "", display = "ESP PLAYER",
        group = "UTL", category = "ESP", ready = false, default = false,
    },
    ESP_NPC = {
        file = "ESPNPC.lua", url = "", display = "ESP NPC",
        group = "UTL", category = "ESP", ready = false, default = false,
    },
    ESP_PNG = {
        file = "ESPNPCPNG.lua", url = "", display = "ESP NPCs-PNG",
        group = "UTL", category = "ESP", ready = false, default = false,
    },

    -- TGK / Distrito da Violencia: ordem solicitada pelo usuario
    AUTO_PARRY = {
        file = "AutoParry.lua", url = "", display = "AUTO PARRY",
        group = "TGK", ready = false, default = false,
    },
    MIRA_X = {
        file = "MiraX.lua", url = "", display = "MIRA-X",
        group = "TGK", ready = false, default = false,
    },
    AUTO_SKILLCHECK = {
        file = "AutoSkillcheck.lua", url = "", display = "AUTO SKILLCHECK",
        group = "TGK", ready = false, default = false,
    },
    STATUS_PLR = {
        file = "StatusPLR.lua", url = "", display = "STATUS-PLR",
        group = "TGK", ready = false, default = false,
    },
    GENSTATUS = {
        file = "GenStatus.lua", url = "", display = "GEN-STATUS",
        group = "TGK", ready = false, default = false,
    },
    LIMINAR = {
        file = "Liminar.lua", url = "", display = "LIMINAR",
        group = "TGK", ready = false, default = false,
    },
    AUTO_PALET = {
        file = "AutoPalet.lua", url = "", display = "AUTO-PALET",
        group = "TGK", ready = false, default = false,
    },
}

-- Categorias UTL disponiveis globalmente por padrao.
-- Por enquanto, a unica categoria cadastrada e ESP.
local UTL_CATEGORIES = {
    { id = "ESP", title = "ESP", modules = {"ESP_PLAYER", "ESP_NPC", "ESP_PNG"} },
}

-- Categorias TGK: cada uma pertence somente aos PlaceIds cadastrados.
local CATEGORY_DEFINITIONS = {
    DISTRITO_DA_VIOLENCIA = {
        title = "DISTRITO DA VIOLÊNCIA",
        modules = {
            "AUTO_PARRY",
            "MIRA_X",
            "AUTO_SKILLCHECK",
            "STATUS_PLR",
            "GENSTATUS",
            "LIMINAR",
            "AUTO_PALET",
        },
    },
}

--
-- REGRAS DE MAPAS
-- utl = false: esconde a aba UTL inteira neste mapa.
-- utl = true ou nil: libera todas as categorias UTL cadastradas.
-- utl = {"ESP"}: libera somente as categorias UTL listadas para este mapa.
-- tgk = {...}: libera somente as categorias TGK indicadas.
--
local PLACE_RULES = {
    [93978595733734] = {
        utl = false,
        tgk = {"DISTRITO_DA_VIOLENCIA"},
    },
}

local function getCurrentUtlCategories()
    local rule = PLACE_RULES[currentPlaceId]
    local policy = rule and rule.utl

    if policy == false then
        return {}
    end

    local result = {}
    for _, category in ipairs(UTL_CATEGORIES) do
        local allowed = policy == nil or policy == true

        if type(policy) == "table" then
            for _, allowedId in ipairs(policy) do
                if allowedId == category.id then
                    allowed = true
                    break
                end
            end
        end

        if allowed then
            table.insert(result, category)
        end
    end
    return result
end

local function getCurrentTgkCategories()
    local rule = PLACE_RULES[currentPlaceId]
    local categoryIds = rule and rule.tgk
    local result = {}

    if type(categoryIds) ~= "table" then
        return result
    end

    for _, categoryId in ipairs(categoryIds) do
        local definition = CATEGORY_DEFINITIONS[categoryId]
        if definition then
            table.insert(result, {id = categoryId, definition = definition})
        end
    end

    return result
end

local function isUtlAllowed()
    return #getCurrentUtlCategories() > 0
end

local savedTab = settings.CurrentTab
local currentTab = (savedTab == "UTL" and isUtlAllowed()) and "UTL" or "TGK"
local menuOpen = settings.MenuOpen == true
local minimized = settings.Minimized == true

local states = {}
local loadedModules = {}
local toggleButtons = {}
local dragConnections = {}
local startupSound = nil

local function moduleIsAllowed(key)
    local definition = MODULES[key]
    if not definition then
        return false
    end

    if definition.group == "UTL" then
        for _, category in ipairs(getCurrentUtlCategories()) do
            if category.id == definition.category then
                for _, moduleKey in ipairs(category.modules) do
                    if moduleKey == key then
                        return true
                    end
                end
            end
        end
        return false
    end

    if definition.group == "TGK" then
        for _, category in ipairs(getCurrentTgkCategories()) do
            for _, moduleKey in ipairs(category.definition.modules) do
                if moduleKey == key then
                    return true
                end
            end
        end
    end

    return false
end

local function moduleIsPublished(definition)
    return definition
        and definition.ready == true
        and type(definition.url) == "string"
        and definition.url:match("^https://raw%.githubusercontent%.com/") ~= nil
end

for key, definition in pairs(MODULES) do
    local saved = settings[key]
    if type(saved) ~= "boolean" then
        saved = definition.default
    end
    states[key] = saved == true and moduleIsPublished(definition) and moduleIsAllowed(key)
end

local function safeDisconnect(connection)
    if connection then
        pcall(function()
            connection:Disconnect()
        end)
    end
end

local function clearTable(target)
    for key in pairs(target) do
        target[key] = nil
    end
end

local function stopAllModules()
    for _, module in pairs(loadedModules) do
        if type(module) == "table" and type(module.Stop) == "function" then
            pcall(module.Stop)
        end
    end
    clearTable(loadedModules)
end

-- Encerra uma instancia anterior do Hub antes de criar outra.
if type(Environment.MIAU_HUB_MODULAR_CLEANUP) == "function" then
    pcall(Environment.MIAU_HUB_MODULAR_CLEANUP)
end

local oldGui = PlayerGui:FindFirstChild("MIAU_HUB_MODULAR_GUI")
if oldGui then
    pcall(function()
        oldGui:Destroy()
    end)
end

local function loadModule(key)
    if loadedModules[key] then
        return loadedModules[key]
    end

    local definition = MODULES[key]
    assert(definition ~= nil, "Modulo desconhecido: " .. tostring(key))
    assert(moduleIsAllowed(key), "Modulo bloqueado para o PlaceId atual")
    assert(moduleIsPublished(definition), "Modulo ainda nao publicado/verificado: " .. definition.file)
    assert(type(loadstring) == "function", "loadstring nao esta disponivel neste executor")

    local source = game:HttpGet(definition.url)
    assert(type(source) == "string" and #source > 0, "O arquivo remoto veio vazio: " .. definition.file)

    local chunk, compileError = loadstring(source)
    assert(type(chunk) == "function", compileError or ("Falha ao compilar " .. definition.file))

    local module = chunk()
    assert(
        type(module) == "table"
            and type(module.Start) == "function"
            and type(module.Stop) == "function",
        definition.file .. " precisa retornar uma tabela com Start() e Stop()"
    )

    loadedModules[key] = module
    return module
end

-- GUI PRINCIPAL
local gui = Instance.new("ScreenGui")
gui.Name = "MIAU_HUB_MODULAR_GUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
gui.Parent = PlayerGui

local function rounded(object, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    corner.Parent = object
    return corner
end

local function stroke(object, color, thickness, transparency)
    local line = Instance.new("UIStroke")
    line.Color = color or Color3.fromRGB(100, 100, 116)
    line.Thickness = thickness or 1
    line.Transparency = transparency or 0
    line.Parent = object
    return line
end

local function notify(message)
    local toast = Instance.new("Frame")
    toast.Name = "MiauHubNotification"
    toast.AnchorPoint = Vector2.new(0.5, 0)
    toast.Position = UDim2.new(0.5, 0, 0, -54)
    toast.Size = UDim2.fromOffset(245, 38)
    toast.BackgroundColor3 = Color3.fromRGB(26, 25, 34)
    toast.BackgroundTransparency = 0.04
    toast.BorderSizePixel = 0
    toast.ZIndex = 100
    toast.Parent = gui
    rounded(toast, 9)
    stroke(toast, Color3.fromRGB(174, 120, 255), 1.2, 0.1)

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.new(1, -14, 1, 0)
    label.Position = UDim2.fromOffset(7, 0)
    label.Font = Enum.Font.GothamBold
    label.Text = message
    label.TextColor3 = Color3.fromRGB(245, 242, 255)
    label.TextSize = 12
    label.ZIndex = 101
    label.Parent = toast

    TweenService:Create(toast, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, 0, 0, 18),
    }):Play()

    task.delay(3.2, function()
        if toast and toast.Parent then
            local tween = TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                Position = UDim2.new(0.5, 0, 0, -54),
                BackgroundTransparency = 1,
            })
            tween:Play()
            tween.Completed:Connect(function()
                if toast then
                    toast:Destroy()
                end
            end)
        end
    end)
end

-- Ícone personalizado: sempre visível e recuperado para a tela caso
-- uma posição antiga salva tenha deixado o botão fora da área visível.
local defaultCatPosition = UDim2.new(0.5, -27, 0, 14)
local catPosition = defaultCatPosition
local savedCatPosition = settings.CatPosition
local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)

if typeof(savedCatPosition) == "UDim2" then
    local savedX = savedCatPosition.X.Scale * viewport.X + savedCatPosition.X.Offset
    local savedY = savedCatPosition.Y.Scale * viewport.Y + savedCatPosition.Y.Offset
    if savedX >= 0 and savedY >= 0
        and savedX <= viewport.X - 54
        and savedY <= viewport.Y - 54 then
        catPosition = savedCatPosition
    end
end

local cat = Instance.new("ImageButton")
cat.Name = "MiauCatButton"
cat.Size = UDim2.fromOffset(54, 54)
cat.Position = catPosition
cat.BackgroundColor3 = Color3.fromRGB(24, 24, 31)
cat.BackgroundTransparency = 0
cat.BorderSizePixel = 0
cat.AutoButtonColor = true
cat.Active = true
cat.Selectable = true
cat.Visible = true
local CAT_IMAGE = "rbxassetid://98334096713487"
local CAT_THUMB = "rbxthumb://type=Asset&id=98334096713487&w=150&h=150"
cat.Image = CAT_IMAGE
cat.ImageTransparency = 0
cat.ImageColor3 = Color3.fromRGB(255, 255, 255)
cat.ScaleType = Enum.ScaleType.Crop
cat.ResampleMode = Enum.ResamplerMode.Default
cat.ZIndex = 200
cat.ClipsDescendants = true
cat.Parent = gui
rounded(cat, 27)
stroke(cat, Color3.fromRGB(174, 120, 255), 1.5, 0.08)

-- Aguarda o Roblox carregar a arte e tenta a miniatura caso o URI direto falhe.
-- Isso evita deixar o botao criado, mas com a imagem permanentemente em branco.
task.spawn(function()
    local sources = {CAT_IMAGE, CAT_THUMB}
    for _, source in ipairs(sources) do
        if not cat or not cat.Parent then
            return
        end

        cat.Image = source
        cat.ImageTransparency = 0
        local loaded = false
        local finished = false

        task.spawn(function()
            pcall(function()
                ContentProvider:PreloadAsync({cat}, function(_, status)
                    if status == Enum.AssetFetchStatus.Success then
                        loaded = true
                    end
                end)
            end)
            finished = true
        end)

        local deadline = os.clock() + 6
        repeat
            local isLoaded = false
            pcall(function()
                isLoaded = cat.IsLoaded
            end)
            if loaded or isLoaded then
                loaded = true
                break
            end
            task.wait(0.1)
        until os.clock() >= deadline or not cat.Parent

        if loaded then
            cat.Visible = true
            return
        end

        if not finished then
            task.wait(0.2)
        end
    end

    warn("MIAU HUB: a arte do gato (98334096713487) não carregou. Verifique se o ID é de uma imagem pública/aprovada do Roblox.")
end)

local main = Instance.new("Frame")
main.Name = "MainFrame"
main.Size = UDim2.fromOffset(282, 340)
main.Position = settings.HubPosition or UDim2.new(0.5, -141, 0.5, -170)
main.BackgroundColor3 = Color3.fromRGB(19, 19, 26)
main.BorderSizePixel = 0
main.Visible = menuOpen
main.ZIndex = 10
main.Parent = gui
rounded(main, 11)
stroke(main, Color3.fromRGB(86, 76, 112), 1.2, 0.12)

local mainScale = Instance.new("UIScale")
mainScale.Scale = minimized and 0.72 or 1
mainScale.Parent = main

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 42)
header.BackgroundColor3 = Color3.fromRGB(29, 27, 39)
header.BorderSizePixel = 0
header.ZIndex = 11
header.Parent = main
rounded(header, 10)

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(13, 0)
title.Size = UDim2.new(1, -65, 1, 0)
title.Font = Enum.Font.GothamBold
title.Text = "MIAU HUB"
title.TextColor3 = Color3.fromRGB(245, 242, 255)
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 12
title.Parent = header

local function headerButton(text, xOffset)
    local button = Instance.new("TextButton")
    button.Size = UDim2.fromOffset(27, 25)
    button.Position = UDim2.new(1, xOffset, 0, 8)
    button.BackgroundColor3 = Color3.fromRGB(46, 43, 58)
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = Color3.fromRGB(245, 242, 255)
    button.TextSize = 15
    button.Font = Enum.Font.GothamBold
    button.ZIndex = 12
    button.Parent = header
    rounded(button, 6)
    return button
end

local minimizeButton = headerButton(minimized and "+" or "-", -38)

local tabs = Instance.new("Frame")
tabs.Name = "Tabs"
tabs.Position = UDim2.fromOffset(10, 51)
tabs.Size = UDim2.new(1, -20, 0, 32)
tabs.BackgroundTransparency = 1
tabs.ZIndex = 11
tabs.Parent = main

local function makeTab(text, x)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0.5, -4, 1, 0)
    button.Position = UDim2.new(x, x == 0 and 0 or 4, 0, 0)
    button.BackgroundColor3 = Color3.fromRGB(39, 37, 50)
    button.BorderSizePixel = 0
    button.Text = text
    button.TextColor3 = Color3.fromRGB(220, 216, 232)
    button.TextSize = 11
    button.Font = Enum.Font.GothamBold
    button.ZIndex = 12
    button.Parent = tabs
    rounded(button, 7)
    return button
end

local utlTab = makeTab("UTL", 0)
local tgkTab = makeTab("TGK", 0.5)
local utlAvailable = isUtlAllowed()
utlTab.Visible = utlAvailable

if not utlAvailable then
    tgkTab.Position = UDim2.new(0, 0, 0, 0)
    tgkTab.Size = UDim2.new(1, 0, 1, 0)
end

local section = Instance.new("TextLabel")
section.Name = "SectionTitle"
section.Position = UDim2.fromOffset(12, 91)
section.Size = UDim2.new(1, -24, 0, 22)
section.BackgroundTransparency = 1
section.Font = Enum.Font.GothamBold
section.TextColor3 = Color3.fromRGB(184, 157, 255)
section.TextSize = 11
section.TextXAlignment = Enum.TextXAlignment.Left
section.ZIndex = 12
section.Parent = main

local searchBox = Instance.new("TextBox")
searchBox.Name = "UTLSearch"
searchBox.Position = UDim2.fromOffset(10, 115)
searchBox.Size = UDim2.new(1, -20, 0, 27)
searchBox.BackgroundColor3 = Color3.fromRGB(31, 30, 41)
searchBox.BorderSizePixel = 0
searchBox.ClearTextOnFocus = false
searchBox.Font = Enum.Font.Gotham
searchBox.PlaceholderText = "Pesquisar no UTL..."
searchBox.PlaceholderColor3 = Color3.fromRGB(135, 132, 148)
searchBox.Text = ""
searchBox.TextColor3 = Color3.fromRGB(240, 238, 248)
searchBox.TextSize = 11
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.Visible = false
searchBox.ZIndex = 12
searchBox.Parent = main
rounded(searchBox, 7)
stroke(searchBox, Color3.fromRGB(73, 67, 91), 1, 0.35)

local searchPadding = Instance.new("UIPadding")
searchPadding.PaddingLeft = UDim.new(0, 9)
searchPadding.PaddingRight = UDim.new(0, 7)
searchPadding.Parent = searchBox

local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.Position = UDim2.fromOffset(10, 115)
content.Size = UDim2.new(1, -20, 1, -125)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 3
content.CanvasSize = UDim2.new()
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.ScrollingDirection = Enum.ScrollingDirection.Y
content.ZIndex = 11
content.Parent = main

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 7)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local utlSearchGroups = {}
local utlNoResults = nil

local function refreshToggle(key)
    local button = toggleButtons[key]
    if not button then
        return
    end

    local definition = MODULES[key]
    local enabledNow = states[key] == true
    button.Text = definition.display .. "  |  " .. (enabledNow and "ON" or "OFF")
    button.BackgroundColor3 = enabledNow and Color3.fromRGB(36, 105, 70) or Color3.fromRGB(43, 42, 55)
end

local function setModule(key, shouldEnable)
    shouldEnable = shouldEnable == true
    local definition = MODULES[key]

    if not definition then
        return false, "Modulo desconhecido"
    end
    if not moduleIsAllowed(key) then
        return false, "Esta opcao esta bloqueada para este mapa"
    end
    if shouldEnable and not moduleIsPublished(definition) then
        return false, "O arquivo deste modulo ainda nao foi publicado/verificado"
    end

    if shouldEnable then
        local module
        local ok, result = pcall(function()
            module = loadModule(key)
            return module.Start()
        end)

        if not ok or result == false then
            if module and type(module.Stop) == "function" then
                pcall(module.Stop)
            end
            loadedModules[key] = nil
            states[key] = false
            settings[key] = false
            warn("MIAU HUB | Falha ao iniciar " .. key .. ": " .. tostring(result))
            return false, tostring(result)
        end

        states[key] = true
        settings[key] = true
        return true
    end

    local module = loadedModules[key]
    if module and type(module.Stop) == "function" then
        local ok, err = pcall(module.Stop)
        if not ok then
            warn("MIAU HUB | Falha ao parar " .. key .. ": " .. tostring(err))
        end
    end

    states[key] = false
    settings[key] = false
    return true
end

local function addInfo(message, height)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -2, 0, height or 48)
    label.BackgroundColor3 = Color3.fromRGB(29, 29, 38)
    label.BackgroundTransparency = 0.15
    label.BorderSizePixel = 0
    label.Text = message
    label.TextColor3 = Color3.fromRGB(180, 180, 192)
    label.TextSize = 11
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.Gotham
    label.ZIndex = 12
    label.Parent = content
    rounded(label, 7)

    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, 10)
    padding.PaddingRight = UDim.new(0, 8)
    padding.Parent = label

    return label
end

local function addCategoryHeader(text)
    local label = Instance.new("TextLabel")
    label.Name = "CategoryHeader"
    label.Size = UDim2.new(1, -2, 0, 23)
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.Font = Enum.Font.GothamBold
    label.Text = text
    label.TextColor3 = Color3.fromRGB(184, 157, 255)
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.ZIndex = 12
    label.Parent = content
    return label
end

local function createModuleRow(key)
    local definition = MODULES[key]
    if not definition then
        return nil
    end

    local button = Instance.new("TextButton")
    button.Name = key .. "Toggle"
    button.Size = UDim2.new(1, -2, 0, 42)
    button.BorderSizePixel = 0
    button.TextColor3 = Color3.fromRGB(250, 249, 255)
    button.TextSize = 12
    button.Font = Enum.Font.GothamBold
    button.ZIndex = 12
    button.Parent = content
    rounded(button, 7)

    if not moduleIsPublished(definition) then
        button.Text = definition.display .. "  |  NÃO PUBLICADO"
        button.BackgroundColor3 = Color3.fromRGB(54, 49, 58)
        button.TextColor3 = Color3.fromRGB(178, 172, 187)
        button.Active = false
        button.AutoButtonColor = false
        return button
    end

    toggleButtons[key] = button
    refreshToggle(key)

    button.Activated:Connect(function()
        local requested = not states[key]
        local success, err = setModule(key, requested)

        if not success and requested then
            notify("Não foi possível iniciar " .. definition.display)
            warn("MIAU HUB | " .. tostring(err))
        end

        refreshToggle(key)
    end)

    return button
end

local function clearContent()
    for _, child in ipairs(content:GetChildren()) do
        if child ~= layout then
            child:Destroy()
        end
    end

    clearTable(toggleButtons)
    clearTable(utlSearchGroups)
    utlNoResults = nil
end

local function applyUtlSearch(query)
    query = string.lower(query or "")
    query = query:gsub("^%s+", ""):gsub("%s+$", "")

    local anyVisible = false

    for _, group in ipairs(utlSearchGroups) do
        local groupHasMatch = false

        for _, entry in ipairs(group.rows) do
            local matched = query == "" or string.find(entry.searchText, query, 1, true) ~= nil
            entry.instance.Visible = matched
            if matched then
                groupHasMatch = true
                anyVisible = true
            end
        end

        group.header.Visible = query == "" or groupHasMatch
    end

    if utlNoResults then
        utlNoResults.Visible = query ~= "" and not anyVisible
    end
end

local function addUtlCategory(category)
    local headerLabel = addCategoryHeader(category.title)
    local group = {header = headerLabel, rows = {}}
    table.insert(utlSearchGroups, group)

    for _, key in ipairs(category.modules) do
        local button = createModuleRow(key)
        if button then
            table.insert(group.rows, {
                instance = button,
                searchText = string.lower(MODULES[key].display .. " " .. key),
            })
        end
    end
end

local function renderTab(tab)
    if tab == "UTL" and not isUtlAllowed() then
        tab = "TGK"
    end

    currentTab = tab
    settings.CurrentTab = tab
    clearContent()

    if tab == "UTL" then
        section.Text = "GLOBAL"
        searchBox.Visible = true
        searchBox.Text = ""
        content.Position = UDim2.fromOffset(10, 150)
        content.Size = UDim2.new(1, -20, 1, -160)

        utlTab.BackgroundColor3 = Color3.fromRGB(73, 58, 98)
        tgkTab.BackgroundColor3 = Color3.fromRGB(39, 37, 50)

        local categories = getCurrentUtlCategories()
        if #categories == 0 then
            addInfo("Nenhuma categoria UTL liberada neste mapa.", 48)
        else
            for _, category in ipairs(categories) do
                addUtlCategory(category)
            end
            utlNoResults = addInfo("Nenhum resultado encontrado.", 42)
            utlNoResults.Visible = false
        end
    else
        section.Text = "MAPA ATUAL"
        searchBox.Visible = false
        content.Position = UDim2.fromOffset(10, 115)
        content.Size = UDim2.new(1, -20, 1, -125)

        utlTab.BackgroundColor3 = Color3.fromRGB(39, 37, 50)
        tgkTab.BackgroundColor3 = Color3.fromRGB(73, 58, 98)

        local categories = getCurrentTgkCategories()
        if #categories == 0 then
            addInfo("Nenhuma categoria TGK cadastrada para este mapa. PlaceId: " .. tostring(currentPlaceId), 58)
        else
            for _, category in ipairs(categories) do
                addCategoryHeader(category.definition.title)
                for _, key in ipairs(category.definition.modules) do
                    createModuleRow(key)
                end
            end
        end
    end
end

local function setMenuOpen(value)
    menuOpen = value == true
    settings.MenuOpen = menuOpen
    main.Visible = menuOpen
    cat.Visible = true
end

local function beginDrag(handle, target, saveKey)
    local dragging = false
    local dragInput
    local dragStart
    local startPosition

    local beganConnection = handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = target.Position
            dragInput = input

            local endedConnection
            endedConnection = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    safeDisconnect(endedConnection)
                    settings[saveKey] = target.Position
                end
            end)
            table.insert(dragConnections, endedConnection)
        end
    end)
    table.insert(dragConnections, beganConnection)

    local changedConnection = handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    table.insert(dragConnections, changedConnection)

    local movementConnection = UserInputService.InputChanged:Connect(function(input)
        if dragging and dragInput and input == dragInput then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPosition.X.Scale,
                startPosition.X.Offset + delta.X,
                startPosition.Y.Scale,
                startPosition.Y.Offset + delta.Y
            )
        end
    end)
    table.insert(dragConnections, movementConnection)
end

cat.Activated:Connect(function()
    setMenuOpen(not menuOpen)
end)

minimizeButton.Activated:Connect(function()
    minimized = not minimized
    settings.Minimized = minimized
    minimizeButton.Text = minimized and "+" or "-"

    TweenService:Create(mainScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Scale = minimized and 0.72 or 1,
    }):Play()
end)

utlTab.Activated:Connect(function()
    if isUtlAllowed() then
        renderTab("UTL")
    end
end)

tgkTab.Activated:Connect(function()
    renderTab("TGK")
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    if currentTab == "UTL" then
        applyUtlSearch(searchBox.Text)
    end
end)

beginDrag(cat, cat, "CatPosition")
beginDrag(header, main, "HubPosition")

local function playStartupMeow()
    local previousSound = SoundService:FindFirstChild("MiauHubStartupMeow")
    if previousSound then
        pcall(function()
            previousSound:Destroy()
        end)
    end

    local sound = Instance.new("Sound")
    startupSound = sound
    sound.Name = "MiauHubStartupMeow"
    sound.SoundId = "rbxassetid://134699420140804"
    sound.Volume = 0.65
    sound.Looped = false
    sound.Parent = SoundService

    sound.Ended:Connect(function()
        if sound then
            sound:Destroy()
        end
        if startupSound == sound then
            startupSound = nil
        end
    end)

    sound:Play()

    task.delay(15, function()
        if sound and sound.Parent then
            sound:Destroy()
        end
        if startupSound == sound then
            startupSound = nil
        end
    end)
end

-- Renderiza primeiro a aba permitida neste PlaceId.
renderTab(currentTab)

-- Registra limpeza para reexecucao sem duplicar interface, sons ou modulos.
Environment.MIAU_HUB_MODULAR_CLEANUP = function()
    stopAllModules()

    if startupSound then
        pcall(function()
            startupSound:Stop()
            startupSound:Destroy()
        end)
        startupSound = nil
    end

    for _, connection in ipairs(dragConnections) do
        safeDisconnect(connection)
    end
    clearTable(dragConnections)

    if gui then
        pcall(function()
            gui:Destroy()
        end)
    end
end

-- Nunca restaura um modulo bloqueado ou que ainda nao tenha URL RAW verificada.
for key, definition in pairs(MODULES) do
    if states[key] and moduleIsPublished(definition) and moduleIsAllowed(key) then
        local ok, err = setModule(key, true)
        if not ok then
            warn("MIAU HUB | " .. key .. " ficou OFF: " .. tostring(err))
            states[key] = false
            settings[key] = false
            refreshToggle(key)
        end
    else
        states[key] = false
        settings[key] = false
    end
end

playStartupMeow()
notify("✓  MIAU HUB CARREGADO!")
print("MIAU HUB | PlaceId: " .. tostring(currentPlaceId) .. " | UTL: " .. tostring(utlAvailable))
