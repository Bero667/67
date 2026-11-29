-- ==========================================================
-- Primal Evolved ESP (Matcha)
-- ==========================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- ==========================================
-- CLEAN UP A PREVIOUS RUN OF THIS SCRIPT
-- ==========================================
-- Re-running used to stack extra loops, render connections and
-- Drawings on top of the old ones. Stop the old copy first.

if type(_G) == "table" and _G.PrimalESP_Cleanup then
    pcall(_G.PrimalESP_Cleanup)
end

local alive = true
local connections = {}

local SCAN_BATCH_SIZE = 150
local PRUNE_MARGIN = 1.2 -- drop tracked objects beyond range * this

local MAX_TRACKED = {
    Notes = 100,
    Containers = 100,
    Creatures = 60,
    Sleepers = 100
}

local tracked = {
    Notes = {},
    Containers = {},
    Creatures = {},
    Sleepers = {}
}

local trackedCount = {
    Notes = 0,
    Containers = 0,
    Creatures = 0,
    Sleepers = 0
}

-- ==========================================
-- COLORS
-- ==========================================

local colors = {
    Notes = Color3.fromRGB(255, 255, 255),
    Containers = Color3.fromRGB(0, 255, 150),
    Creatures = Color3.fromRGB(255, 100, 100),
    Sleepers = Color3.fromRGB(200, 100, 255)
}

local creatureNameColor = Color3.fromRGB(255, 255, 255)
local creatureLevelColor = Color3.fromRGB(0, 255, 100)
local creatureDistanceColor = Color3.fromRGB(255, 80, 80)
local creatureMaleColor = Color3.fromRGB(80, 160, 255)
local creatureFemaleColor = Color3.fromRGB(255, 105, 180)
local creatureTorporColor = Color3.fromRGB(190, 100, 255)

local kbWidgets = {}

local scanBusy = false
local refreshRequested = false

-- ==========================================
-- MATCHA MENU
-- ==========================================

UI.AddTab("Primal Evolved", function(tab)

    -- ======================================
    -- LEFT COLUMN: simple ESPs
    -- ======================================

    -- XP NOTES

    local notes = tab:Section("XP NOTES", "Left")

    notes:Toggle("lid_enabled", "Enable Notes ESP", true)
    kbWidgets.Notes = notes:Keybind("lid_kb", 0x70, "toggle") -- F1

    notes:Toggle("notes_text", "Show Text", true)
    notes:ColorPicker("lid_color", 1, 1, 1, 1, function(c)
        colors.Notes = c
    end)

    notes:Toggle("lid_tracer", "Show Tracers", false)

    notes:SliderInt("notes_range", "Max Distance", 100, 10000, 2500)
    notes:SliderInt("notes_size", "Text Size", 10, 30, 14)

    -- CONTAINERS

    local containers = tab:Section("CONTAINERS", "Left")

    containers:Toggle("container_enabled", "Enable Containers ESP", true)
    kbWidgets.Containers = containers:Keybind("container_kb", 0x71, "toggle") -- F2

    containers:Toggle("container_text", "Show Text", true)
    containers:ColorPicker("container_color", 0, 1, 0.59, 1, function(c)
        colors.Containers = c
    end)

    containers:Toggle("container_tracer", "Show Tracers", false)

    containers:SliderInt("container_range", "Max Distance", 100, 10000, 2500)
    containers:SliderInt("container_size", "Text Size", 10, 30, 14)

    -- SLEEPERS

    local sleepers = tab:Section("SLEEPERS", "Left")

    sleepers:Toggle("sleeper_enabled", "Enable Sleeper ESP", true)
    kbWidgets.Sleepers = sleepers:Keybind("sleeper_kb", 0x73, "toggle") -- F4

    sleepers:Toggle("sleeper_text", "Show Text", true)
    sleepers:ColorPicker("sleeper_color", 0.78, 0.39, 1, 1, function(c)
        colors.Sleepers = c
    end)

    sleepers:Toggle("sleeper_tracer", "Show Tracers", false)

    sleepers:SliderInt("sleeper_range", "Max Distance", 100, 10000, 2500)
    sleepers:SliderInt("sleeper_size", "Text Size", 10, 30, 14)

    -- ======================================
    -- RIGHT COLUMN: creatures + settings
    -- (tabbed sections keep the long ones short;
    --  keybinds live on the FIRST page so they
    --  always exist)
    -- ======================================

    -- CREATURES

    local creatures = tab:Section(
        "CREATURES",
        "Right",
        { "General", "Filters" }
    )

    if creatures.page == 0 then

        creatures:Toggle("creature_enabled", "Enable Creature ESP", true)
        kbWidgets.Creatures = creatures:Keybind("creature_kb", 0x72, "toggle") -- F3

        creatures:Toggle("creature_show_name", "Show Name", true)
        creatures:ColorPicker("creature_name_color", 1, 1, 1, 1, function(c)
            creatureNameColor = c
        end)

        creatures:Toggle("creature_show_level", "Show Level", true)
        creatures:ColorPicker("creature_level_color", 0, 1, 0.39, 1, function(c)
            creatureLevelColor = c
        end)

        creatures:Toggle("creature_show_gender", "Show Gender", true)
        creatures:Toggle("creature_show_torpor", "Show Torpor %", true)
        creatures:ColorPicker("creature_torpor_color", 0.75, 0.39, 1, 1, function(c)
            creatureTorporColor = c
        end)

        creatures:Toggle("creature_show_distance", "Show Distance", true)
        creatures:ColorPicker("creature_distance_color", 1, 0.31, 0.31, 1, function(c)
            creatureDistanceColor = c
        end)

        creatures:Toggle("creature_tracer", "Show Tracers", false)
        creatures:ColorPicker("creature_color", 1, 0.39, 0.39, 1, function(c)
            colors.Creatures = c
        end)

        creatures:SliderInt("creature_range", "Max Distance", 100, 10000, 2500)
        creatures:SliderInt("creature_size", "Text Size", 10, 30, 14)

    elseif creatures.page == 1 then

        creatures:InputText("creature_filter", "Names (comma separated)", "")
        creatures:Tip("Part of a name works, e.g. rex, raptor. Empty = no name filter")

        creatures:Combo(
            "creature_filter_mode",
            "Name Filter Mode",
            { "Show only these", "Hide these" },
            0
        )

        creatures:SliderInt("creature_min_level", "Min Level (0 = off)", 0, 1000, 0)
        creatures:SliderInt("creature_max_level", "Max Level (0 = off)", 0, 1000, 0)
    end

    -- SETTINGS

    local settings = tab:Section(
        "SETTINGS",
        "Right",
        { "Display", "Limits" }
    )

    if settings.page == 0 then

        settings:SliderInt("esp_fps", "Refresh Rate (FPS)", 1, 60, 20)
        settings:SliderInt("smooth_speed", "Smoothing", 1, 30, 8)
        settings:SliderInt("scan_interval", "Scan Interval (Seconds)", 1, 30, 5)

        settings:Button("Refresh ESP", function()
            refreshRequested = true
        end)

        settings:Toggle("refresh_key_on", "Refresh Keybind", true)
        kbWidgets.Refresh = settings:Keybind("refresh_kb", 0x74, "toggle") -- F5

    elseif settings.page == 1 then

        settings:SliderInt("max_notes", "Max XP Notes", 0, 500, 100)
        settings:SliderInt("max_containers", "Max Containers", 0, 500, 100)
        settings:SliderInt("max_creatures", "Max Creatures", 0, 500, 60)
        settings:SliderInt("max_sleepers", "Max Sleepers", 0, 500, 100)
    end

end)

-- ==========================================
-- SETTING REFERENCES
-- ==========================================

local enabledKeys = {
    Notes = "lid_enabled",
    Containers = "container_enabled",
    Creatures = "creature_enabled",
    Sleepers = "sleeper_enabled"
}

local keybindKeys = {
    Notes = "lid_kb",
    Containers = "container_kb",
    Creatures = "creature_kb",
    Sleepers = "sleeper_kb"
}

local textKeys = {
    Notes = "notes_text",
    Containers = "container_text",
    Sleepers = "sleeper_text"
}

local tracerKeys = {
    Notes = "lid_tracer",
    Containers = "container_tracer",
    Creatures = "creature_tracer",
    Sleepers = "sleeper_tracer"
}

local rangeKeys = {
    Notes = "notes_range",
    Containers = "container_range",
    Creatures = "creature_range",
    Sleepers = "sleeper_range"
}

local sizeKeys = {
    Notes = "notes_size",
    Containers = "container_size",
    Creatures = "creature_size",
    Sleepers = "sleeper_size"
}

local function getRange(category)
    return UI.GetValue(rangeKeys[category]) or 2500
end

local function getTextSize(category)
    return UI.GetValue(sizeKeys[category]) or 14
end

local function updateTrackLimits()

    MAX_TRACKED.Notes = UI.GetValue("max_notes") or 100
    MAX_TRACKED.Containers = UI.GetValue("max_containers") or 100
    MAX_TRACKED.Creatures = UI.GetValue("max_creatures") or 60
    MAX_TRACKED.Sleepers = UI.GetValue("max_sleepers") or 100

end

-- ==========================================
-- POSITION LOOKUP
-- ==========================================

local function findPositionPart(obj)

    if not obj or not obj.Parent then
        return nil
    end

    if obj:IsA("BasePart") then
        return obj
    end

    -- SLEEPER POSITION

    if obj.Name:match("^Sleeper_") then

        local sleeperBox = obj:FindFirstChild("SleeperBox")

        if sleeperBox and sleeperBox:IsA("BasePart") then
            return sleeperBox
        end

        local figure = obj:FindFirstChild("Figure")

        if figure then

            local humanoidRoot = figure:FindFirstChild("HumanoidRootPart")

            if humanoidRoot and humanoidRoot:IsA("BasePart") then
                return humanoidRoot
            end
        end
    end

    if not obj:IsA("Model") then
        return obj:FindFirstChildWhichIsA("BasePart", true)
    end

    -- CREATURE HITBOX

    if obj.Parent and obj.Parent.Name == "BadWaveCreatures" then

        local hitbox = obj:FindFirstChild("Hitbox", true)

        if hitbox and hitbox:IsA("BasePart") then
            return hitbox
        end
    end

    if obj.PrimaryPart and obj.PrimaryPart.Parent then
        return obj.PrimaryPart
    end

    return obj:FindFirstChildWhichIsA("BasePart", true)
end

local function getCreatureLevel(model)

    local level = model:GetAttribute("Level")

    if level ~= nil then
        return tostring(level)
    end

    return "?"
end

local function getCreatureGender(model)

    local female = model:GetAttribute("Female")

    if type(female) ~= "boolean" then
        return "?", Color3.fromRGB(220, 220, 220)
    end

    if female then
        return "F", creatureFemaleColor
    end

    return "M", creatureMaleColor
end

local function getCreatureTorporPercent(model)

    local current = model:GetAttribute("Torpor")
    if current == nil then current = model:GetAttribute("CurrentTorpor") end
    if current == nil then current = model:GetAttribute("TorporValue") end

    local maximum = model:GetAttribute("MaxTorpor")
    current = tonumber(current)
    maximum = tonumber(maximum)

    if current == nil or maximum == nil or maximum <= 0 then
        return nil
    end

    return math.clamp((current / maximum) * 100, 0, 100)
end

-- ==========================================
-- CREATURE FILTER
-- ==========================================

local filterCache = { raw = nil, names = {} }

local function getNameFilter()

    local raw = tostring(UI.GetValue("creature_filter") or "")

    if raw ~= filterCache.raw then

        filterCache.raw = raw

        local list = {}

        for token in raw:gmatch("[^,]+") do

            token = token:lower():match("^%s*(.-)%s*$")

            if token ~= "" then
                list[#list + 1] = token
            end
        end

        filterCache.names = list
    end

    return filterCache.names
end

local function creaturePasses(name, levelText)

    local names = getNameFilter()

    if #names > 0 then

        local lowered = tostring(name):lower()
        local matched = false

        for _, wanted in ipairs(names) do

            if lowered:find(wanted, 1, true) then
                matched = true
                break
            end
        end

        local mode = UI.GetValue("creature_filter_mode") or 0

        if mode == 0 and not matched then
            return false
        end

        if mode == 1 and matched then
            return false
        end
    end

    -- Unreadable levels ("?") are never filtered out by level.
    local level = tonumber(levelText)

    if level then

        local minLevel = UI.GetValue("creature_min_level") or 0
        local maxLevel = UI.GetValue("creature_max_level") or 0

        if minLevel > 0 and level < minLevel then
            return false
        end

        if maxLevel > 0 and level > maxLevel then
            return false
        end
    end

    return true
end

-- ==========================================
-- DRAWINGS (created lazily, only when first shown)
-- ==========================================

local function createText(centered)

    local drawing = Drawing.new("Text")

    drawing.Center = centered
    drawing.Outline = true
    drawing.Size = 14
    drawing.Visible = false

    return drawing
end

local function createLine()

    local line = Drawing.new("Line")

    line.Thickness = 1
    line.Visible = false

    return line
end

local function ensureText(data, category)

    if category == "Creatures" then

        if not data.NameText then
            data.NameText = createText(false)
            data.LevelText = createText(false)
            data.GenderText = createText(false)
            data.TorporText = createText(false)
            data.DistanceText = createText(false)
        end

    elseif not data.Text then
        data.Text = createText(true)
    end
end

local function ensureLine(data)

    if not data.Line then
        data.Line = createLine()
    end
end

local function hideData(data)

    if data.Text then
        data.Text.Visible = false
    end

    if data.NameText then
        data.NameText.Visible = false
        data.LevelText.Visible = false
        if data.GenderText then data.GenderText.Visible = false end
        if data.TorporText then data.TorporText.Visible = false end
        data.DistanceText.Visible = false
    end

    if data.Line then
        data.Line.Visible = false
    end
end

-- ==========================================
-- ADD / REMOVE OBJECTS
-- ==========================================

local function addObject(obj, category, knownPart)

    if not alive then
        return
    end

    if not obj or not obj.Parent then
        return
    end

    if tracked[category][obj] then
        return
    end

    if trackedCount[category] >= MAX_TRACKED[category] then
        return
    end

    local part = knownPart or findPositionPart(obj)

    if not part then
        return
    end

    local data = {
        Object = obj,
        Part = part,
        Position = nil,
        Label = obj.Name
    }

    if category == "Creatures" then
        data.Level = getCreatureLevel(obj)
        data.Gender, data.GenderColor = getCreatureGender(obj)
        data.TorporPercent = getCreatureTorporPercent(obj)
        data.NextTorporUpdate = 0
    end

    tracked[category][obj] = data
    trackedCount[category] = trackedCount[category] + 1
end

local function removeObject(obj, category)

    local data = tracked[category][obj]

    if not data then
        return
    end

    hideData(data)

    if data.Text then
        data.Text:Remove()
    end

    if data.NameText then
        data.NameText:Remove()
        data.LevelText:Remove()
        if data.GenderText then data.GenderText:Remove() end
        if data.TorporText then data.TorporText:Remove() end
        data.DistanceText:Remove()
    end

    if data.Line then
        data.Line:Remove()
    end

    tracked[category][obj] = nil
    trackedCount[category] = math.max(0, trackedCount[category] - 1)
end

local function clearAll()

    for category, bucket in pairs(tracked) do

        local objects = {}

        for obj in pairs(bucket) do
            objects[#objects + 1] = obj
        end

        for _, obj in ipairs(objects) do
            removeObject(obj, category)
        end
    end
end

-- ==========================================
-- SCANNING
-- ==========================================
-- Candidates in range are collected first, then added nearest
-- first, so the track limit is filled with the CLOSEST objects.

local function addNearest(category, candidates)

    table.sort(candidates, function(a, b)
        return a.d < b.d
    end)

    for _, candidate in ipairs(candidates) do

        if trackedCount[category] >= MAX_TRACKED[category] then
            break
        end

        addObject(candidate.obj, category, candidate.part)
    end
end

local function scanTree(folder, category, root, notesOnly)

    if not folder or not root or not root.Parent then
        return
    end

    if trackedCount[category] >= MAX_TRACKED[category] then
        return
    end

    local rootPosition = root.Position
    local range = getRange(category)
    local rangeSquared = range * range

    local candidates = {}
    local stack = {}

    for _, child in ipairs(folder:GetChildren()) do
        stack[#stack + 1] = child
    end

    local checked = 0

    while #stack > 0 do

        if not alive then
            return
        end

        local obj = stack[#stack]
        stack[#stack] = nil

        if obj and obj.Parent then

            if notesOnly then

                if obj:IsA("BasePart")
                    and obj.Name == "Lid"
                    and not tracked.Notes[obj] then

                    local offset = rootPosition - obj.Position
                    local d = offset:Dot(offset)

                    if d <= rangeSquared then
                        candidates[#candidates + 1] =
                            { obj = obj, part = obj, d = d }
                    end
                end

                for _, child in ipairs(obj:GetChildren()) do
                    stack[#stack + 1] = child
                end

            else

                if (obj:IsA("Model") or obj:IsA("BasePart"))
                    and not tracked[category][obj] then

                    local part = obj:IsA("Model")
                        and findPositionPart(obj)
                        or obj

                    if part and part.Parent then

                        local offset = rootPosition - part.Position
                        local d = offset:Dot(offset)

                        if d <= rangeSquared then
                            candidates[#candidates + 1] =
                                { obj = obj, part = part, d = d }
                        end
                    end
                end

                if obj:IsA("Folder") then

                    for _, child in ipairs(obj:GetChildren()) do
                        stack[#stack + 1] = child
                    end
                end
            end
        end

        checked = checked + 1

        if checked >= SCAN_BATCH_SIZE then
            checked = 0
            task.wait()
        end
    end

    addNearest(category, candidates)
end

-- Creatures and Sleepers share one scanner (flat folder of models).

local function scanModels(folderName, category, root, namePattern, filterFn)

    local folder = workspace:FindFirstChild(folderName)

    if not folder or not root or not root.Parent then
        return
    end

    if trackedCount[category] >= MAX_TRACKED[category] then
        return
    end

    local rootPosition = root.Position
    local range = getRange(category)
    local rangeSquared = range * range

    local candidates = {}

    for _, model in ipairs(folder:GetChildren()) do

        if model:IsA("Model")
            and not tracked[category][model]
            and (not namePattern or model.Name:match(namePattern))
            and (not filterFn or filterFn(model)) then

            local part = findPositionPart(model)

            if part and part.Parent then

                local offset = rootPosition - part.Position
                local d = offset:Dot(offset)

                if d <= rangeSquared then
                    candidates[#candidates + 1] =
                        { obj = model, part = part, d = d }
                end
            end
        end
    end

    addNearest(category, candidates)
end

local function scanAll()

    if scanBusy then
        return
    end

    updateTrackLimits()

    scanBusy = true

    local success, err = pcall(function()

        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")

        if not root then
            return
        end

        if UI.GetValue("lid_enabled") ~= false then
            local expansion = workspace:FindFirstChild("ExpansionPOI")
            scanTree(
                expansion and expansion:FindFirstChild("Notes"),
                "Notes",
                root,
                true
            )
        end

        if UI.GetValue("container_enabled") ~= false then
            scanTree(
                workspace:FindFirstChild("BadWaveContainers"),
                "Containers",
                root,
                false
            )
        end

        if UI.GetValue("creature_enabled") ~= false then
            scanModels(
                "BadWaveCreatures",
                "Creatures",
                root,
                nil,
                function(model)
                    return creaturePasses(model.Name, getCreatureLevel(model))
                end
            )
        end

        if UI.GetValue("sleeper_enabled") ~= false then
            scanModels("BadWaveSleepers", "Sleepers", root, "^Sleeper_")
        end
    end)

    if not success then
        warn("ESP scan error:", err)
    end

    scanBusy = false
end

-- ==========================================
-- KEYBINDS -> FLIP THE CHECKBOX
-- ==========================================
-- The menu keybind widget is only a key picker. We read the key
-- you chose (kb:GetKey()) and watch it with iskeypressed.

local nameToVK = {
    MouseButton1 = 0x01, MouseButton2 = 0x02, MouseButton3 = 0x04,
    Backspace = 0x08, Tab = 0x09, Return = 0x0D, Escape = 0x1B,
    Space = 0x20, PageUp = 0x21, PageDown = 0x22, End = 0x23,
    Home = 0x24, Left = 0x25, Up = 0x26, Right = 0x27, Down = 0x28,
    Insert = 0x2D, Delete = 0x2E,
    LeftShift = 0xA0, RightShift = 0xA1,
    LeftControl = 0xA2, RightControl = 0xA3,
    LeftAlt = 0xA4, RightAlt = 0xA5,
    Zero = 0x30, One = 0x31, Two = 0x32, Three = 0x33, Four = 0x34,
    Five = 0x35, Six = 0x36, Seven = 0x37, Eight = 0x38, Nine = 0x39
}

local function toVK(key)

    if key == nil then
        return 0
    end

    if type(key) == "number" then
        return key
    end

    local ok, name = pcall(function()
        return key.Name
    end)

    if not ok or type(name) ~= "string" then
        name = tostring(key):match("([^%.]+)$") or ""
    end

    if nameToVK[name] then
        return nameToVK[name]
    end

    if #name == 1 and name:match("%a") then
        return string.byte(name:upper())
    end

    local fn = name:match("^F(%d+)$")

    if fn and tonumber(fn) >= 1 and tonumber(fn) <= 12 then
        return 0x6F + tonumber(fn)
    end

    return 0
end

local hotkeyActions = {}

for category, id in pairs(enabledKeys) do

    hotkeyActions[category] = function()
        UI.SetValue(id, not UI.GetValue(id))
    end
end

hotkeyActions.Refresh = function()

    if UI.GetValue("refresh_key_on") ~= false then
        refreshRequested = true
    end
end

task.spawn(function()

    local wasDown = {}
    local lastVK = {}

    while alive do

        for name, action in pairs(hotkeyActions) do

            local kb = kbWidgets[name]
            local vk = 0

            if kb then

                local ok, key = pcall(function()
                    return kb:GetKey()
                end)

                if ok then
                    vk = toVK(key)
                end
            end

            if lastVK[name] ~= vk then

                lastVK[name] = vk
                print("ESP keybind", name, "-> VK", vk)
            end

            if vk ~= 0 then

                local ok, down = pcall(iskeypressed, vk)
                down = ok and down == true

                if down and not wasDown[name] then
                    action()
                end

                wasDown[name] = down

            else

                wasDown[name] = false
            end
        end

        task.wait(0.03)
    end
end)

-- ==========================================
-- BACKGROUND SCAN
-- ==========================================
-- Remembers when the last scan STARTED and compares it with the
-- live slider value every tick, so slider changes apply at once.

task.spawn(function()

    local lastScanStart = nil

    while alive do

        if refreshRequested then

            refreshRequested = false
            clearAll()
            lastScanStart = nil
        end

        local interval = UI.GetValue("scan_interval") or 5
        interval = math.clamp(interval, 1, 30)

        local now = os.clock()

        if not scanBusy
            and (lastScanStart == nil
                or (now - lastScanStart) >= interval) then

            lastScanStart = now
            scanAll()
        end

        task.wait(0.05)
    end
end)

-- ==========================================
-- CLEANUP LOOP
-- ==========================================
-- Drops destroyed objects AND objects that are now far out of
-- range, so old objects never hog the track limit.

task.spawn(function()

    while alive do

        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local rootPosition = root and root.Position

        for category, bucket in pairs(tracked) do

            local removeList = {}
            local pruneRange = getRange(category) * PRUNE_MARGIN
            local pruneSquared = pruneRange * pruneRange

            for obj, data in pairs(bucket) do

                if not obj.Parent then

                    removeList[#removeList + 1] = obj

                elseif category == "Creatures"
                    and not creaturePasses(data.Label, data.Level) then

                    removeList[#removeList + 1] = obj

                elseif data.Part and not data.Part.Parent then

                    data.Part = nil

                elseif rootPosition and data.Part then

                    local offset = rootPosition - data.Part.Position

                    if offset:Dot(offset) > pruneSquared then
                        removeList[#removeList + 1] = obj
                    end
                end
            end

            for _, obj in ipairs(removeList) do
                removeObject(obj, category)
            end
        end

        task.wait(3)
    end
end)

-- ==========================================
-- RENDER
-- ==========================================

local accumulator = 0

local function renderFrame(dt)

    local selectedFPS = UI.GetValue("esp_fps") or 20
    selectedFPS = math.clamp(selectedFPS, 1, 60)

    accumulator = accumulator + dt

    if accumulator < 1 / selectedFPS then
        return
    end

    local elapsed = accumulator
    accumulator = 0

    local camera = workspace.CurrentCamera
    local character = LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")

    if not camera or not root then
        return
    end

    local rootPosition = root.Position
    local viewport = camera.ViewportSize

    local tracerOrigin = Vector2.new(viewport.X / 2, viewport.Y)

    local smoothSpeed = UI.GetValue("smooth_speed") or 8
    local alpha = 1 - math.exp(-smoothSpeed * elapsed)

    -- Read UI controls once per render tick, not once for every tracked creature.
    local creatureEnabled = UI.GetValue("creature_enabled") ~= false
    local showCreatureName = UI.GetValue("creature_show_name") ~= false
    local showCreatureLevel = UI.GetValue("creature_show_level") ~= false
    local showCreatureGender = UI.GetValue("creature_show_gender") ~= false
    local showCreatureTorpor = UI.GetValue("creature_show_torpor") ~= false
    local showCreatureDistance = UI.GetValue("creature_show_distance") ~= false
    local creatureTracer = UI.GetValue("creature_tracer") ~= false

    for category, bucket in pairs(tracked) do

        local enabled
        local tracer

        if category == "Creatures" then
            enabled = creatureEnabled
            tracer = creatureTracer
        else
            enabled = UI.GetValue(enabledKeys[category])
            tracer = UI.GetValue(tracerKeys[category])
        end
        local range = getRange(category)
        local rangeSquared = range * range
        local color = colors[category]
        local textSize = getTextSize(category)

        for obj, data in pairs(bucket) do

            if not enabled or not obj.Parent then
                hideData(data)
                continue
            end

            local part = data.Part

            if not part or not part.Parent then

                data.Part = findPositionPart(obj)
                part = data.Part
            end

            if not part then
                hideData(data)
                continue
            end

            local position = part.Position
            local offset = rootPosition - position
            local distanceSquared = offset:Dot(offset)

            if distanceSquared > rangeSquared then
                hideData(data)
                continue
            end

            local distance = math.sqrt(distanceSquared)

            local success, screenPos, onScreen =
                pcall(WorldToScreen, position)

            if not success or not screenPos or not onScreen then

                hideData(data)
                data.Position = nil

                continue
            end

            local target = Vector2.new(screenPos.X, screenPos.Y)

            if data.Position then

                data.Position = Vector2.new(
                    data.Position.X + (target.X - data.Position.X) * alpha,
                    data.Position.Y + (target.Y - data.Position.Y) * alpha
                )

            else
                data.Position = target
            end

            -- ======================================
            -- CREATURE LABELS
            -- ======================================

            if category == "Creatures" then

                ensureText(data, category)

                local nameText = data.NameText
                local levelText = data.LevelText
                local genderText = data.GenderText
                local torporText = data.TorporText
                local distanceText = data.DistanceText

                local name = tostring(data.Label or "Creature")
                local level = "[lvl " .. tostring(data.Level or "?") .. "]"
                local gender = data.Gender or "?"
                local torporLabel = data.TorporPercent
                    and string.format("[T %.0f%%]", data.TorporPercent)
                    or "[T ?]"
                local distanceLabel = "[" .. math.floor(distance) .. "m]"

                -- Gender/level are effectively static. Torpor is refreshed
                -- twice per second instead of querying attributes every frame.
                local now = os.clock()
                if now >= (data.NextTorporUpdate or 0) then
                    data.Gender, data.GenderColor = getCreatureGender(obj)
                    data.TorporPercent = getCreatureTorporPercent(obj)
                    data.NextTorporUpdate = now + 0.5
                    gender = data.Gender or "?"
                    torporLabel = data.TorporPercent
                        and string.format("[T %.0f%%]", data.TorporPercent)
                        or "[T ?]"
                end

                if data.LastSize ~= textSize then
                    nameText.Size = textSize
                    levelText.Size = textSize
                    genderText.Size = textSize
                    torporText.Size = textSize
                    distanceText.Size = textSize
                    data.LastSize = textSize
                end

                if data.LastName ~= name then
                    nameText.Text = name
                    data.LastName = name
                end
                if data.LastLevel ~= level then
                    levelText.Text = level
                    data.LastLevel = level
                end
                local genderLabel = "[" .. gender .. "]"
                if data.LastGender ~= genderLabel then
                    genderText.Text = genderLabel
                    data.LastGender = genderLabel
                end
                if data.LastTorpor ~= torporLabel then
                    torporText.Text = torporLabel
                    data.LastTorpor = torporLabel
                end
                if data.LastDistance ~= distanceLabel then
                    distanceText.Text = distanceLabel
                    data.LastDistance = distanceLabel
                end

                nameText.Color = creatureNameColor
                levelText.Color = creatureLevelColor
                genderText.Color = data.GenderColor or Color3.fromRGB(220, 220, 220)
                torporText.Color = creatureTorporColor
                distanceText.Color = creatureDistanceColor

                -- Position the five text pieces directly. This avoids creating
                -- temporary tables/functions for every creature on every frame.
                local gap = textSize * 0.35
                local nameWidth = showCreatureName and math.max(#name * textSize * 0.55, textSize) or 0
                local levelWidth = showCreatureLevel and math.max(#level * textSize * 0.55, textSize) or 0
                local genderWidth = showCreatureGender and math.max(#genderLabel * textSize * 0.55, textSize) or 0
                local torporWidth = showCreatureTorpor and math.max(#torporLabel * textSize * 0.55, textSize) or 0
                local distanceWidth = showCreatureDistance and math.max(#distanceLabel * textSize * 0.55, textSize) or 0

                local visibleCount = 0
                if showCreatureName then visibleCount = visibleCount + 1 end
                if showCreatureLevel then visibleCount = visibleCount + 1 end
                if showCreatureGender then visibleCount = visibleCount + 1 end
                if showCreatureTorpor then visibleCount = visibleCount + 1 end
                if showCreatureDistance then visibleCount = visibleCount + 1 end

                local totalWidth = nameWidth + levelWidth + genderWidth + torporWidth + distanceWidth
                    + math.max(0, visibleCount - 1) * gap
                local x = data.Position.X - totalWidth / 2
                local y = data.Position.Y

                if showCreatureName then
                    nameText.Position = Vector2.new(x, y)
                    nameText.Visible = true
                    x = x + nameWidth + gap
                else
                    nameText.Visible = false
                end

                if showCreatureLevel then
                    levelText.Position = Vector2.new(x, y)
                    levelText.Visible = true
                    x = x + levelWidth + gap
                else
                    levelText.Visible = false
                end

                if showCreatureGender then
                    genderText.Position = Vector2.new(x, y)
                    genderText.Visible = true
                    x = x + genderWidth + gap
                else
                    genderText.Visible = false
                end

                if showCreatureTorpor then
                    torporText.Position = Vector2.new(x, y)
                    torporText.Visible = true
                    x = x + torporWidth + gap
                else
                    torporText.Visible = false
                end

                if showCreatureDistance then
                    distanceText.Position = Vector2.new(x, y)
                    distanceText.Visible = true
                else
                    distanceText.Visible = false
                end

            -- ======================================
            -- NORMAL LABELS
            -- ======================================

            else

                ensureText(data, category)

                local text = data.Text
                local label

                if category == "Notes" then
                    label = "XP Node [" .. math.floor(distance) .. "m]"

                elseif category == "Sleepers" then
                    label = "Sleeper [" .. math.floor(distance) .. "m]"

                else
                    label = data.Label .. " [" .. math.floor(distance) .. "m]"
                end

                if data.LastLabel ~= label then

                    text.Text = label
                    data.LastLabel = label
                end

                if data.LastSize ~= textSize then

                    text.Size = textSize
                    data.LastSize = textSize
                end

                text.Position = data.Position
                text.Color = color
                text.Visible = UI.GetValue(textKeys[category]) ~= false
            end

            -- ======================================
            -- TRACERS
            -- ======================================

            if tracer then

                ensureLine(data)

                data.Line.From = tracerOrigin
                data.Line.To = data.Position
                data.Line.Color = color
                data.Line.Visible = true

            elseif data.Line then

                data.Line.Visible = false
            end
        end
    end
end

local lastRenderWarn = 0

local renderConnection = RunService.RenderStepped:Connect(function(dt)

    if not alive then
        return
    end

    -- One bad object must not kill all drawing.
    local ok, err = pcall(renderFrame, dt)

    if not ok and (os.clock() - lastRenderWarn) > 5 then

        lastRenderWarn = os.clock()
        warn("ESP render error:", err)
    end
end)

connections[#connections + 1] = renderConnection

-- ==========================================
-- CLEANUP HOOK (used by the next re-run)
-- ==========================================

local function cleanup()

    alive = false

    for _, connection in ipairs(connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end

    pcall(clearAll)

    pcall(function()
        UI.RemoveTab("Primal Evolved")
    end)
end

if type(_G) == "table" then
    _G.PrimalESP_Cleanup = cleanup
end

print("Primal Evolved ESP loaded successfully!")