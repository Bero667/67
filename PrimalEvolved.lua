local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local SCAN_BATCH_SIZE = 150

local MAX_TRACKED = {
    Notes = 100,
    Containers = 100,
    Dams = 60,
    Resources = 100,
    Creatures = 60,
    Sleepers = 100
}

local tracked = {
    Notes = {},
    Containers = {},
    Dams = {},
    Resources = {},
    Creatures = {},
    Sleepers = {}
}

local trackedCount = {
    Notes = 0,
    Containers = 0,
    Dams = 0,
    Resources = 0,
    Creatures = 0,
    Sleepers = 0
}

-- ==========================================
-- COLORS
-- ==========================================

local colors = {
    Notes = Color3.fromRGB(255, 255, 255),
    Containers = Color3.fromRGB(0, 255, 150),
    Dams = Color3.fromRGB(255, 200, 0),
    Resources = Color3.fromRGB(80, 180, 255),
    Creatures = Color3.fromRGB(255, 100, 100),
    Sleepers = Color3.fromRGB(200, 100, 255)
}

local creatureNameColor = Color3.fromRGB(255, 255, 255)
local creatureLevelColor = Color3.fromRGB(0, 255, 100)
local creatureDistanceColor = Color3.fromRGB(255, 80, 80)

local scanBusy = false
local refreshRequested = false

-- ==========================================
-- MATCHA MENU
-- ==========================================

UI.AddTab("Primal Evolved", function(tab)

    -- ======================================
    -- LEFT COLUMN
    -- ======================================

    -- XP NOTES

    local notes = tab:Section("XP NOTES", "Left")

    notes:Toggle("lid_enabled", "Enable Notes ESP", true)

    notes:ColorPicker("lid_color", 1, 1, 1, 1, function(c)
        colors.Notes = c
    end)

    notes:Toggle("lid_tracer", "Show Tracers", false)

    notes:SliderInt("notes_range", "Max Distance", 100, 10000, 2500)
    notes:SliderInt("notes_size", "Text Size", 10, 30, 14)

    -- CONTAINERS

    local containers = tab:Section("CONTAINERS", "Left")

    containers:Toggle("container_enabled", "Enable Containers ESP", true)

    containers:ColorPicker("container_color", 0, 1, 0.59, 1, function(c)
        colors.Containers = c
    end)

    containers:Toggle("container_tracer", "Show Tracers", false)

    containers:SliderInt("container_range", "Max Distance", 100, 10000, 2500)
    containers:SliderInt("container_size", "Text Size", 10, 30, 14)

    -- CREATURES

    local creatures = tab:Section("CREATURES", "Left")

    creatures:Toggle("creature_enabled", "Enable Creature ESP", true)

    creatures:ColorPicker("creature_color", 1, 0.39, 0.39, 1, function(c)
        colors.Creatures = c
    end)

    creatures:ColorPicker("creature_name_color", 1, 1, 1, 1, function(c)
        creatureNameColor = c
    end)

    creatures:ColorPicker("creature_level_color", 0, 1, 0.39, 1, function(c)
        creatureLevelColor = c
    end)

    creatures:ColorPicker("creature_distance_color", 1, 0.31, 0.31, 1, function(c)
        creatureDistanceColor = c
    end)

    creatures:Toggle("creature_tracer", "Show Tracers", false)

    creatures:SliderInt("creature_range", "Max Distance", 100, 10000, 2500)
    creatures:SliderInt("creature_size", "Text Size", 10, 30, 14)

    -- SLEEPERS

    local sleepers = tab:Section("SLEEPERS", "Left")

    sleepers:Toggle("sleeper_enabled", "Enable Sleeper ESP", true)

    sleepers:ColorPicker("sleeper_color", 0.78, 0.39, 1, 1, function(c)
        colors.Sleepers = c
    end)

    sleepers:Toggle("sleeper_tracer", "Show Tracers", false)

    sleepers:SliderInt("sleeper_range", "Max Distance", 100, 10000, 2500)
    sleepers:SliderInt("sleeper_size", "Text Size", 10, 30, 14)

    -- ======================================
    -- RIGHT COLUMN
    -- ======================================

    -- BEAVER DAMS

    local dams = tab:Section("BEAVER DAMS", "Right")

    dams:Toggle("dam_enabled", "Enable Beaver Dams ESP", true)

    dams:ColorPicker("dam_color", 1, 0.78, 0, 1, function(c)
        colors.Dams = c
    end)

    dams:Toggle("dam_tracer", "Show Tracers", false)

    dams:SliderInt("dam_range", "Max Distance", 100, 2000, 500)
    dams:SliderInt("dam_size", "Text Size", 10, 30, 14)

    -- RESOURCES

    local resources = tab:Section("RESOURCES", "Right")

    resources:Toggle("resource_enabled", "Enable Resource ESP", true)

    resources:ColorPicker("resource_color", 0.31, 0.71, 1, 1, function(c)
        colors.Resources = c
    end)

    resources:Toggle("resource_tracer", "Show Tracers", false)

    resources:SliderInt("resource_range", "Max Distance", 100, 10000, 2500)
    resources:SliderInt("resource_size", "Text Size", 10, 30, 14)

    -- DISPLAY SETTINGS

    local settings = tab:Section("DISPLAY SETTINGS", "Right")

    settings:SliderInt("esp_fps", "Refresh Rate (FPS)", 1, 60, 10)
    settings:SliderInt("smooth_speed", "Smoothing", 1, 30, 8)

    -- Scan interval is now a real scan-start interval.
    settings:SliderInt(
        "scan_interval",
        "Scan Interval (Seconds)",
        1,
        30,
        5
    )

    settings:Button("Refresh All ESP", function()
        refreshRequested = true
    end)

    -- TRACK LIMITS

    local limits = tab:Section("TRACK LIMITS", "Right")

    limits:SliderInt("max_notes", "Max XP Notes", 0, 500, 100)
    limits:SliderInt("max_containers", "Max Containers", 0, 500, 100)
    limits:SliderInt("max_dams", "Max Beaver Dams", 0, 500, 60)
    limits:SliderInt("max_resources", "Max Resources", 0, 500, 100)
    limits:SliderInt("max_creatures", "Max Creatures", 0, 500, 60)
    limits:SliderInt("max_sleepers", "Max Sleepers", 0, 500, 100)

end)

-- ==========================================
-- SETTING REFERENCES
-- ==========================================

local enabledKeys = {
    Notes = "lid_enabled",
    Containers = "container_enabled",
    Dams = "dam_enabled",
    Resources = "resource_enabled",
    Creatures = "creature_enabled",
    Sleepers = "sleeper_enabled"
}

local tracerKeys = {
    Notes = "lid_tracer",
    Containers = "container_tracer",
    Dams = "dam_tracer",
    Resources = "resource_tracer",
    Creatures = "creature_tracer",
    Sleepers = "sleeper_tracer"
}

local rangeKeys = {
    Notes = "notes_range",
    Containers = "container_range",
    Dams = "dam_range",
    Resources = "resource_range",
    Creatures = "creature_range",
    Sleepers = "sleeper_range"
}

local sizeKeys = {
    Notes = "notes_size",
    Containers = "container_size",
    Dams = "dam_size",
    Resources = "resource_size",
    Creatures = "creature_size",
    Sleepers = "sleeper_size"
}

local function getRange(category)
    return UI.GetValue(rangeKeys[category]) or 2500
end

local function getTextSize(category)
    return UI.GetValue(sizeKeys[category]) or 14
end

-- ==========================================
-- DYNAMIC TRACK LIMITS
-- ==========================================

local function updateTrackLimits()

    MAX_TRACKED.Notes = UI.GetValue("max_notes") or 100
    MAX_TRACKED.Containers = UI.GetValue("max_containers") or 100
    MAX_TRACKED.Dams = UI.GetValue("max_dams") or 60
    MAX_TRACKED.Resources = UI.GetValue("max_resources") or 100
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

-- ==========================================
-- CREATURE LEVEL
-- ==========================================

local function getCreatureLevel(model)

    local level = model:GetAttribute("Level")

    if level ~= nil then
        return tostring(level)
    end

    return "?"
end

-- ==========================================
-- DRAWINGS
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

local function hideData(data)

    if data.Text then
        data.Text.Visible = false
    end

    if data.NameText then
        data.NameText.Visible = false
        data.LevelText.Visible = false
        data.DistanceText.Visible = false
    end

    data.Line.Visible = false
end

-- ==========================================
-- ADD OBJECT
-- ==========================================

local function addObject(obj, category)

    if not obj or not obj.Parent then
        return
    end

    if tracked[category][obj] then
        return
    end

    if trackedCount[category] >= MAX_TRACKED[category] then
        return
    end

    local part = findPositionPart(obj)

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

        data.NameText = createText(false)
        data.LevelText = createText(false)
        data.DistanceText = createText(false)

    else
        data.Text = createText(true)
    end

    data.Line = createLine()

    tracked[category][obj] = data
    trackedCount[category] = trackedCount[category] + 1
end

-- ==========================================
-- REMOVE OBJECT
-- ==========================================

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
        data.DistanceText:Remove()
    end

    data.Line:Remove()

    tracked[category][obj] = nil
    trackedCount[category] = math.max(
        0,
        trackedCount[category] - 1
    )
end

-- ==========================================
-- BATCHED SCANNER
-- ==========================================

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

    local stack = {}

    for _, child in ipairs(folder:GetChildren()) do
        stack[#stack + 1] = child
    end

    local checked = 0

    while #stack > 0 do

        if trackedCount[category] >= MAX_TRACKED[category] then
            break
        end

        local obj = stack[#stack]
        stack[#stack] = nil

        if obj and obj.Parent then

            if notesOnly then

                if obj:IsA("BasePart") and obj.Name == "Lid" then

                    if not tracked.Notes[obj] then

                        local offset = rootPosition - obj.Position

                        if offset:Dot(offset) <= rangeSquared then
                            addObject(obj, "Notes")
                        end
                    end
                end

                for _, child in ipairs(obj:GetChildren()) do
                    stack[#stack + 1] = child
                end

            else

                if obj:IsA("Model") then

                    if not tracked[category][obj] then

                        local part = findPositionPart(obj)

                        if part and part.Parent then

                            local offset = rootPosition - part.Position

                            if offset:Dot(offset) <= rangeSquared then
                                addObject(obj, category)
                            end
                        end
                    end

                elseif obj:IsA("BasePart") then

                    if not tracked[category][obj] then

                        local offset = rootPosition - obj.Position

                        if offset:Dot(offset) <= rangeSquared then
                            addObject(obj, category)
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
end

-- ==========================================
-- NOTES SCANNER
-- ==========================================

local function scanNotes(root)

    local expansion = workspace:FindFirstChild("ExpansionPOI")
    local folder = expansion and expansion:FindFirstChild("Notes")

    if folder then
        scanTree(folder, "Notes", root, true)
    end
end

-- ==========================================
-- CREATURE SCANNER
-- ==========================================

local function scanCreatures(root)

    local folder = workspace:FindFirstChild("BadWaveCreatures")

    if not folder or not root or not root.Parent then
        return
    end

    if trackedCount.Creatures >= MAX_TRACKED.Creatures then
        return
    end

    local rootPosition = root.Position
    local range = getRange("Creatures")
    local rangeSquared = range * range

    for _, creature in ipairs(folder:GetChildren()) do

        if trackedCount.Creatures >= MAX_TRACKED.Creatures then
            break
        end

        if creature:IsA("Model")
            and not tracked.Creatures[creature] then

            local part = findPositionPart(creature)

            if part and part.Parent then

                local offset = rootPosition - part.Position

                if offset:Dot(offset) <= rangeSquared then
                    addObject(creature, "Creatures")
                end
            end
        end
    end
end

-- ==========================================
-- SLEEPER SCANNER
-- ==========================================

local function scanSleepers(root)

    local folder = workspace:FindFirstChild("BadWaveSleepers")

    if not folder or not root or not root.Parent then
        return
    end

    if trackedCount.Sleepers >= MAX_TRACKED.Sleepers then
        return
    end

    local rootPosition = root.Position
    local range = getRange("Sleepers")
    local rangeSquared = range * range

    for _, sleeper in ipairs(folder:GetChildren()) do

        if trackedCount.Sleepers >= MAX_TRACKED.Sleepers then
            break
        end

        if sleeper:IsA("Model")
            and sleeper.Name:match("^Sleeper_")
            and not tracked.Sleepers[sleeper] then

            local part = findPositionPart(sleeper)

            if part and part.Parent then

                local offset = rootPosition - part.Position

                if offset:Dot(offset) <= rangeSquared then
                    addObject(sleeper, "Sleepers")
                end
            end
        end
    end
end

-- ==========================================
-- RESOURCE FOLDER
-- ==========================================

local function getResourceFolder()

    local nodes = workspace:FindFirstChild("ResourceNodes")

    return nodes and nodes:FindFirstChild("ResourceSources")
end

-- ==========================================
-- CLEAR TRACKED OBJECTS
-- ==========================================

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
-- COMPLETE SCAN
-- ==========================================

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

        -- No unnecessary waits between categories.
        scanNotes(root)

        scanTree(
            workspace:FindFirstChild("BadWaveContainers"),
            "Containers",
            root,
            false
        )

        scanTree(
            workspace:FindFirstChild("BadWaveBeaverDams"),
            "Dams",
            root,
            false
        )

        scanTree(
            getResourceFolder(),
            "Resources",
            root,
            false
        )

        scanCreatures(root)

        scanSleepers(root)
    end)

    if not success then
        warn("ESP scan error:", err)
    end

    scanBusy = false
end

-- ==========================================
-- BACKGROUND SCAN
-- ==========================================
--
-- IMPORTANT:
-- scan_interval now represents the amount of
-- time between STARTS of scans.
--
-- Example:
-- 1 = scan roughly every 1 second
-- 5 = scan roughly every 5 seconds
-- 10 = scan roughly every 10 seconds
--
-- If a scan takes longer than the selected
-- interval, another scan starts immediately
-- after the previous one finishes.
--
-- This prevents overlapping scans.
-- ==========================================

task.spawn(function()

    local nextScanTime = 0

    while true do

        local now = os.clock()

        -- Manual refresh

        if refreshRequested then

            refreshRequested = false
            clearAll()

            -- Force an immediate scan.
            nextScanTime = 0
        end

        -- Read the slider LIVE.

        local interval = UI.GetValue("scan_interval")

        if interval == nil then
            interval = 5
        end

        interval = math.clamp(interval, 1, 30)

        -- Start a scan when the timer expires.

        if now >= nextScanTime and not scanBusy then

            scanAll()

            -- Schedule the next scan.

            nextScanTime = os.clock() + interval
        end

        -- Small scheduler sleep.
        -- This is NOT the scan interval.

        task.wait(0.05)
    end
end)

-- ==========================================
-- CLEANUP
-- ==========================================

task.spawn(function()

    while true do

        for category, bucket in pairs(tracked) do

            local removeList = {}

            for obj, data in pairs(bucket) do

                if not obj.Parent then
                    removeList[#removeList + 1] = obj

                elseif data.Part and not data.Part.Parent then
                    data.Part = nil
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
-- RENDER LOOP
-- ==========================================

local accumulator = 0

RunService.RenderStepped:Connect(function(dt)

    local selectedFPS = UI.GetValue("esp_fps") or 10
    selectedFPS = math.clamp(selectedFPS, 1, 60)

    local updateInterval = 1 / selectedFPS

    accumulator = accumulator + dt

    if accumulator < updateInterval then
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

    local tracerOrigin = Vector2.new(
        viewport.X / 2,
        viewport.Y
    )

    local smoothSpeed = UI.GetValue("smooth_speed") or 8
    local alpha = 1 - math.exp(-smoothSpeed * elapsed)

    for category, bucket in pairs(tracked) do

        local enabled = UI.GetValue(enabledKeys[category])
        local tracer = UI.GetValue(tracerKeys[category])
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

            local success, screenPos, onScreen = pcall(function()
                return WorldToScreen(position)
            end)

            if not success or not screenPos or not onScreen then

                hideData(data)
                data.Position = nil

                continue
            end

            local target = Vector2.new(
                screenPos.X,
                screenPos.Y
            )

            if data.Position then

                data.Position = Vector2.new(
                    data.Position.X +
                        (target.X - data.Position.X) * alpha,

                    data.Position.Y +
                        (target.Y - data.Position.Y) * alpha
                )

            else
                data.Position = target
            end

            -- ======================================
            -- CREATURE LABELS
            -- ======================================

            if category == "Creatures" then

                local nameText = data.NameText
                local levelText = data.LevelText
                local distanceText = data.DistanceText

                local name = data.Label
                local level = "[Lvl " .. data.Level .. "]"
                local distanceLabel =
                    "[" .. math.floor(distance) .. "m]"

                if data.LastDistance ~= distanceLabel then

                    distanceText.Text = distanceLabel
                    data.LastDistance = distanceLabel
                end

                if data.LastSize ~= textSize then

                    nameText.Size = textSize
                    levelText.Size = textSize
                    distanceText.Size = textSize

                    data.LastSize = textSize
                end

                nameText.Text = name
                levelText.Text = level

                nameText.Color = creatureNameColor
                levelText.Color = creatureLevelColor
                distanceText.Color = creatureDistanceColor

                local nameWidth =
                    #name * textSize * 0.55

                local levelWidth =
                    #level * textSize * 0.55

                local distanceWidth =
                    #distanceLabel * textSize * 0.55

                local startX =
                    data.Position.X -
                    (nameWidth + levelWidth + distanceWidth) / 2

                local y = data.Position.Y

                nameText.Position =
                    Vector2.new(startX, y)

                levelText.Position =
                    Vector2.new(
                        startX + nameWidth,
                        y
                    )

                distanceText.Position =
                    Vector2.new(
                        startX +
                        nameWidth +
                        levelWidth,
                        y
                    )

                nameText.Visible = true
                levelText.Visible = true
                distanceText.Visible = true

            -- ======================================
            -- NORMAL LABELS
            -- ======================================

            else

                local text = data.Text
                local label

                if category == "Notes" then

                    label =
                        "XP Node [" ..
                        math.floor(distance) ..
                        "m]"

                elseif category == "Sleepers" then

                    label =
                        "Sleeper [" ..
                        math.floor(distance) ..
                        "m]"

                else

                    label =
                        data.Label ..
                        " [" ..
                        math.floor(distance) ..
                        "m]"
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
                text.Visible = true
            end

            -- ======================================
            -- TRACERS
            -- ======================================

            if tracer then

                data.Line.From = tracerOrigin
                data.Line.To = data.Position
                data.Line.Color = color
                data.Line.Visible = true

            else

                data.Line.Visible = false
            end
        end
    end
end)

print("Primal Evolved ESP loaded successfully!")
