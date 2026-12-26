-- SPDX-License-Identifier: GPL-2.0-only
-- Regionativo: a drafting sheet as a bar. Overrides on top of default/lib/skin.luau; every widget
-- not styled here falls back to Default.
--
-- The site's rules, carried over:
--   * a drafting sheet: square corners, strong rules, a title block of cells divided by lines
--   * Anton for headlines (workspace names, the clock, panel headings), uppercase
--   * JetBrains Mono for annotations and numbers, Inter for everything you read
--   * colour is flat and rare: one solid purple block for where you are, orange for "now"

local HEAVY = "Anton"
local SANS = "Inter"
local MONO = "JetBrains Mono"
local HOVER = "foreground/0.08"
local BASE = 38
-- Three sizes: places you work (workspaces and the like), status words you glance at, the time.
local PLACE, STATUS, TIME = 17, 15, 22
-- Tabs (the focused workspace, alert blocks): corner radius and the gap above them, at BASE height.
local TAB, TAB_INSET = 6, 4

-- Print mistakes for the workspace numbers, the icon pack's recipe (icon-pack/build.py): a tilt in
-- degrees, how far the cream plate lands off register, how far the block drifts. One fixed set per
-- number, so a workspace is always misprinted the same way.
local MISTAKES = {
    { -2.2, -0.15, 1.33, -0.02, 0.15 },
    { -2.2, 1.12, 0.41, -0.64, 0.27 },
    { 2.4, -1.08, 0.30, 0.66, -0.42 },
    { 3.3, -1.57, -0.12, 0.02, -0.02 },
    { -2.2, 1.16, -0.80, -0.61, -0.32 },
    { 2.2, 1.16, 0.74, 0.15, -0.73 },
    { 3.2, -1.13, -0.72, 0.20, -0.54 },
    { -2.2, 0.94, -1.05, -0.73, -0.20 },
    { -2.2, 1.62, 0.07, 0.79, -0.38 },
}
local function mistakes(name: string)
    local n = tonumber(name)
    if n == nil then
        n = 0
        for i = 1, #name do n += string.byte(name, i) end
    end
    return MISTAKES[(math.floor(n) - 1) % #MISTAKES + 1]
end

-- The number printed twice: `plate` off register underneath, `ink` on top, both tilted.
local function misprinted(name: string, size: number, ink: string, plate: string, m, s: number)
    return ui.text{ text = name, font = HEAVY, size = size, color = plate, rotate = m[1], dx = m[2] * s, dy = m[3] * s },
        ui.text{ text = name, font = HEAVY, size = size, color = ink, rotate = m[1] }
end

-- A misprint needs solid colour under it: a slipped cream plate shows on a block (the current
-- workspace's number), but on the bare bar a second plate only makes the letters look blurred. So
-- words on paper are printed once, with one loose sort instead: a single letter set crooked.
local LOOSE = 8  -- degrees

-- `label` with its letter number `at` crooked (nil: straight). Three pieces at most, so the rest of
-- the word keeps its kerning.
local function loose(ctx, label: string, size: number, color: string, at: number?, lean: number)
    local function piece(t: string)
        return ui.text{ text = t, font = HEAVY, size = size, color = color }
    end
    local count = utf8.len(label)
    if not at or not count or count < 2 or at > count then
        return piece(label)
    end
    local from, to = utf8.offset(label, at), utf8.offset(label, at + 1)
    local row = { gap = 0 }
    if from > 1 then row[#row + 1] = piece(string.sub(label, 1, from - 1)) end
    -- The tilt turns the drawn pixels, which blurs small type on a 1x display: draw the letter at
    -- twice its size and shrink it, so it stays as sharp as its neighbours.
    -- (Panel headings have no ctx to measure with; they are large enough for a plain tilt.)
    local letter = string.sub(label, from, to - 1)
    if not ctx then
        row[#row + 1] = ui.text{ text = letter, font = HEAVY, size = size, color = color, rotate = lean }
        if to <= #label then row[#row + 1] = piece(string.sub(label, to)) end
        return ui.row(row)
    end
    local w, h = ctx.format.measure(letter, { font = HEAVY, size = size })
    row[#row + 1] = ui.stack{ w = w, h = h or size * 1.5,
        ui.stack{ w = w * 2 + 4, h = (h or size * 1.5) * 2, scale = 0.5, rotate = lean,
            ui.text{ text = letter, font = HEAVY, size = size * 2, color = color } } }
    if to <= #label then row[#row + 1] = piece(string.sub(label, to)) end
    return ui.row(row)
end

-- A word in Anton. The word itself picks which letter is loose and which way it leans, so it is
-- always the same one and nothing jumps when the bar redraws.
local function anton(ctx, label: string, size: number, color: string)
    local sum = 0
    for i = 1, #label do sum = (sum * 31 + string.byte(label, i)) % 65521 end
    local at: number? = sum % math.max(1, utf8.len(label) or 1) + 1
    if string.find(label, "[^A-Z]") and not string.match(string.sub(label, at :: number, at :: number), "%w") then
        at = 1
    end
    return loose(ctx, label, size, color, at, if sum % 7 < 4 then LOOSE else -LOOSE)
end

-- The short orange "live" rule, a little crooked and off its mark.
local function liveRule(key: string, w: number, h: number, dy: number, s: number)
    local m = mistakes(key)
    return ui.box{ align = "bottom", dx = m[4] * 1.5 * s, dy = dy + math.min(0, m[5]) * s, w = w, h = h,
        radius = h / 2, fill = "orange", rotate = m[1] * 0.6 }
end

-- Uppercase ASCII letters only: safe for any UTF-8 (accents, "·", CJK pass through untouched).
local function caps(text: string): string
    return (string.gsub(text, "%l", string.upper))
end

local function scale(ctx): number
    return ctx.data.bar.style.height / BASE
end

-- rev. B hover: four corner crop marks instead of a fill, so hover says nothing about state (the
-- orange rule means "live" only). `node` is a ui.stack props table; the marks sit in its corners,
-- and only their opacity changes, so the tree stays stable. `key` is unique within the widget.
local function cropped(ctx, key: string, node)
    local s = ctx.data.bar.style.height / BASE
    local len, t = math.round(6 * s), math.max(1.5, math.round(1.5 * s))
    local on = if ctx.state.crop == key then 1 else 0
    for _, a in ipairs({ "topLeading", "topTrailing", "bottomLeading", "bottomTrailing" }) do
        node[#node + 1] = ui.box{ align = a, w = len, h = t, fill = "foreground", opacity = on }
        node[#node + 1] = ui.box{ align = a, w = t, h = len, fill = "foreground", opacity = on }
    end
    node.hover = nil
    node.onHover = function(c, event)
        if event.phase == "began" then
            c.state.crop = key
        elseif event.phase == "ended" and c.state.crop == key then
            c.state.crop = nil
        end
    end
    return ui.stack(node)
end

local function text(props)
    if props.color == nil and props.role == "secondary" then
        props.color = "secondaryForeground"
    end
    props.role = nil
    if props.font == nil then
        if props.style == "mono" then
            props.font = MONO
        elseif props.style == nil or props.style == "body" or props.style == "bold" or props.style == "small"
            or props.style == "rounded" or props.style == "caption" then
            props.font = SANS
            if props.style == "bold" and props.weight == nil then
                props.weight = "semibold"
            end
        end
    end
    if props.font ~= nil then
        props.style = nil
    end
    return ui.text(props)
end

-- A small mono annotation, like the site's "SPINE HEIGHT = PAGE COUNT" labels.
local function note(label: string, size: number, color: string?)
    return ui.text{ text = caps(label), font = MONO, size = size, weight = "medium", color = color or "secondaryForeground" }
end

-- Title-block cell: each bar item is a cell, separated from the previous one by a rule.
local function bar(ctx, props)
    local style = ctx.data.bar.style
    local s = scale(ctx)
    local size = style.height - 6
    props.gap = props.gap or 6 * s
    props.pad = props.pad or 6 * s
    props.radius = 0
    if props.onClick or props.onRightClick then
        props.hover = props.hover or HOVER
    end
    if props.symbol then
        table.insert(props, 1, ui.symbol{ name = props.symbol, size = 13 * s, weight = "medium",
            color = props.tint or "foreground" })
    end
    props.symbol, props.tint, props.hue, props.joined = nil, nil, nil, nil
    if style.vertical then
        props.w = props.w or size
        return ui.column(props)
    end
    props.h = props.h or size
    return ui.row(props)
end

-- The popout window rounds its own corners, so a square outline can't sit on the edge.
-- Instead the frame is inset, like the border line of a drawing sheet.
local function panel(props)
    props.pad = props.pad or 16
    props.gap = props.gap or 12
    props.radius = 0
    props.border = "border"
    props.borderWidth = 1.5
    props.center = false
    return ui.column{ pad = 7, gap = 0, radius = 14, material = "clear", fill = "background", center = false,
        ui.column(props) }
end

-- A status cell: no label and no number, just the thing's own name (or glyph) in Anton,
-- coloured by its state ("CPU" in purple when idle, red when pegged). `value` is text or an
-- element; the other arguments are kept for the call sites and ignored.
local function cell(ctx, label: string, value, color: string?, labelColor: string?, reserve: string?)
    local style = ctx.data.bar.style
    local s = scale(ctx)
    local h = style.height - 6
    local shown = if type(value) == "string"
        then anton(ctx, caps(value), STATUS * s, color or "foreground")
        else value
    return cropped(ctx, "cell " .. label, { h = h, pad = 4 * s, shown })
end

-- An on/off cell drawn like the focused app icon. The name is always plain foreground
-- (no state colours); "on" adds the short orange rule under it, as wide as the word.
local function indicator(ctx, word: string, on: boolean)
    local s = scale(ctx)
    local shown = caps(word)
    local node = { h = ctx.data.bar.style.height - 6, pad = 4 * s,
        anton(ctx, shown, STATUS * s, "foreground") }
    if on then
        local h = math.max(2, math.round(2.5 * s))
        local w = ctx.format.measure(shown, { font = HEAVY, size = STATUS * s })
        node[#node + 1] = liveRule(shown, math.round(w), h, -2 * s, s)
    end
    return cropped(ctx, "word " .. shown, node)
end

-- Every status cell is an Anton word in plain ink.
-- Colour and marks appear only when something needs you: struck through in orange (Wi-Fi down,
-- muted), red with a small mono figure (battery low, CPU hot). A hairline rule divides the
-- toggles from the system words, and the system words from the clock.
local function word(ctx, label: string, o)
    o = o or {}
    local s = scale(ctx)
    local shown = caps(label)
    local color = o.color or "foreground"
    local row = { gap = 3 * s, anton(ctx, shown, STATUS * s, color) }
    if o.figure then
        row[#row + 1] = ui.text{ text = o.figure, font = MONO, size = 9.5 * s, weight = "medium",
            color = o.figureColor or color, align = "top" }
    end
    local node = { h = ctx.data.bar.style.height - 6, pad = 4 * s, ui.row(row) }
    if o.strike then
        -- a diagonal stroke, bottom-left to top-right, like a crossed-out word on a drawing
        local w = math.round(ctx.format.measure(shown, { font = HEAVY, size = STATUS * s }) + 4)
        local t = math.max(2, math.round(2.5 * s))
        local h = math.round(math.max(7 * s, w * 0.32))
        node[#node + 1] = ui.path{ align = "leading", dx = 4 * s - 2, w = w, h = h, viewBox = { 0, 0, w, h },
            fill = "accent", d = string.format("M0 %d L0 %d L%d 0 L%d %d Z", h, h - t, w, w, t) }
    end
    return cropped(ctx, "word " .. shown, node)
end

-- The title-block divider before a group: a short hairline, outside the cell's hover.
local function divided(ctx, node)
    local s = scale(ctx)
    return ui.row{ gap = 10 * s,
        ui.box{ w = math.max(1, math.round(1.5 * s)), h = math.round(16 * s), fill = "border/0.55" },
        node }
end

-- Battery: "PWR". On battery the charge rides along as a small mono figure, red at 20% and under.
local function power(ctx, state)
    local plugged = state.charging or ((ctx.data.power or {}).source == "ac")
    if plugged or not state.level then
        return word(ctx, "PWR")
    end
    local low = state.level <= 20
    return word(ctx, "PWR", { color = if low then "red" else "foreground", figure = tostring(state.level),
        figureColor = if low then "red" else "secondaryForeground" })
end

-- "BOOKS" with a rule under it.
local function heading(label: string, width: number?)
    local w = width or 280
    return ui.column{ w = w, gap = 6, center = false,
        anton(nil, caps(label), 22, "foreground"),
        ui.box{ w = w, h = 1.5, fill = "border" } }
end

local function button(name: string, action, props)
    props = props or {}
    local color = props.color
    props.color = nil
    props.w = props.w or 28
    props.h = props.h or 28
    props.radius = 0
    props.border = props.border or "border/0.7"
    props.borderWidth = props.borderWidth or 1.5
    props.hover = props.hover or HOVER
    props.onClick = action
    props[#props + 1] = ui.symbol{ name = name, size = 12, weight = "semibold", color = color or "foreground" }
    return ui.stack(props)
end

return require("./skin")({
    base = BASE,
    hover = HOVER,
    hiddenBarHover = "accent/0.15",
    width = 320,
    size = { text = 13, small = 11, symbol = 14, icon = 24, slot = 28, time = 13, glyph = 17 },
    radius = function()
        return 0
    end,
    text = text,
    bar = bar,
    panel = function(_, props)
        return panel(props)
    end,
    group = function(props)
        props.pad = props.pad or 12
        props.gap = props.gap or 8
        props.radius = 0
        props.fill = props.fill or nil
        props.border = props.border or "border/0.45"
        props.borderWidth = props.borderWidth or 1
        props.center = false
        return ui.column(props)
    end,
    heading = heading,
    section = function(label: string, width: number?)
        return ui.row{ w = width, note(label, 10.5) }
    end,
    button = button,
    primaryButton = { w = 34, h = 34, radius = 0, fill = "accent", color = "accentForeground" },

    -- Widgets can ask the style for a chip (look.chip): here a plain
    -- cell glyph in its hue, no tile, so it sits in the title block like everything else.
    chip = function(ctx, o)
        if o.active ~= nil then  -- on/off widgets use the app-style orange rule
            return indicator(ctx, o.word or o.label or "", o.active)
        end
        if o.label then
            return cell(ctx, o.label, o.word or (string.match(o.label, "^(.-) ·") or o.label),
                if o.quiet then "secondaryForeground" else o.hue)
        end
        local size = o.size or (ctx.data.bar.style.height - 6)
        return ui.stack{ w = size, h = size,
            ui.symbol{ name = o.symbol, size = math.floor(size * 0.48), weight = "semibold",
                color = if o.quiet then "secondaryForeground" else o.hue } }
    end,

    -- 22:41 in Anton, the date as a mono annotation.
    clockBar = function(ctx, m)
        if ctx.data.bar.style.vertical then
            return nil
        end
        local s = scale(ctx)
        local style = ctx.data.bar.style
        local row = { gap = 9 * s }
        if m.showDate then
            -- rev. B: a stamped date, two mono lines right-aligned to the clock: WED over 02 DEC
            row[#row + 1] = ui.column{ gap = 3 * s, center = false, align = "trailing",
                ui.text{ text = caps(os.date("%a")), font = MONO, size = 10 * s, weight = "medium",
                    color = "mutedForeground", align = "trailing" },
                ui.text{ text = caps(os.date("%d %b")), font = MONO, size = 10 * s, weight = "medium",
                    color = "secondaryForeground", align = "trailing" } }
        end
        -- The time with an orange colon: the clock is the one cell that is literally "now".
        -- (No per-part reserve: Anton's digits aren't tabular, so "12" in a "00" slot left a gap.)
        -- One loose digit, a different one each minute.
        local minute = tonumber(m.minute) or 0
        local hours = utf8.len(m.hour) or 2
        local pick = (minute * 7 + minute // 4) % (hours + 2) + 1
        local lean = if minute % 2 == 0 then LOOSE else -LOOSE
        local time = ui.row{ gap = 0,
            loose(ctx, m.hour, TIME * s, "foreground", if pick <= hours then pick else nil, lean),
            loose(ctx, ":", TIME * s, "orange", nil, 0),
            loose(ctx, m.minute, TIME * s, "foreground", if pick > hours then pick - hours else nil, lean) }
        if m.meridiem and m.meridiem ~= "" then
            time[#time + 1] = ui.box{ w = 3 * s, h = 1 }
            time[#time + 1] = note(m.meridiem, 10.5 * s)
        end
        row[#row + 1] = time
        return divided(ctx, cropped(ctx, "clock", { h = style.height - 6, pad = 4 * s, ui.row(row) }))
    end,

    activeWindowBar = function(ctx, m)
        local s = scale(ctx)
        local item = { gap = 7 * s, hover = HOVER }
        if m.showIcon then
            item[#item + 1] = ui.icon{ app = m.bundle, w = 16 * s, h = 16 * s, placeholder = "app.dashed" }
        end
        if m.showText then
            item[#item + 1] = note(m.app or "", 10 * s, "accent")
            if m.title and m.title ~= "" and m.title ~= m.app then
                item[#item + 1] = text{ text = m.title, size = 12.5 * s, weight = "medium",
                    color = "foreground", maxWidth = m.maxWidth }
            end
        end
        return bar(ctx, item)
    end,

    -- Control Center: the word "MAC" in its own cell next to the clock. A plain word: it opens a
    -- panel and has no state of its own.
    controlCenterBar = function(ctx)
        return divided(ctx, indicator(ctx, "MAC", false))
    end,
    -- Wi-Fi: "NET", first of the system words; struck through when off or not connected.
    wifiBar = function(ctx, state)
        return divided(ctx, word(ctx, "NET", { strike = not state.power or not state.connected }))
    end,
    -- Bluetooth: "BT" with the orange rule while a device is connected (the radio being on is the
    -- normal case, so it says nothing); struck through when Bluetooth is off.
    bluetoothBar = function(ctx, state)
        if state.granted and not state.power then
            return word(ctx, "BT", { strike = true })
        end
        return indicator(ctx, "BT", state.granted and (state.connected or 0) > 0)
    end,
    -- Privacy (only shown while something records): a cell naming what is live, red for the
    -- camera, orange for the microphone alone.
    privacyBar = function(ctx, m)
        local cam, mic = false, false
        for _, indicator in m.indicators do
            if indicator.key == "camera" then cam = true elseif indicator.key == "microphone" then mic = true end
        end
        local label = if cam and mic then "Cam+Mic" elseif cam then "Cam" else "Mic"
        local color = if cam then "red" else "accent"
        return cell(ctx, label, label, color)
    end,
    -- Volume: "VOL", struck through when muted or at zero; dim when there's no output device.
    volumeBar = function(ctx, m)
        if not m.volume then
            return word(ctx, "VOL", { color = "mutedForeground" })
        end
        return word(ctx, "VOL", { strike = m.muted or m.volume == 0 })
    end,
    batteryBar = function(ctx, state)
        return power(ctx, state)
    end,
    batteryDetailsBar = function(ctx, state)
        return power(ctx, state)
    end,
    -- System stats: the frame's first child is replaced by the widget's glyph, so it is hidden.
    -- CPU only shows up while it runs hot (from 80%, until it drops under 60%), in red with its load.
    systemStatsButton = function(ctx, glyph)
        glyph.size, glyph.w, glyph.h, glyph.opacity = 1, 0, 0, 0
        local cpu = ctx.data.cpu
        if cpu then
            ctx.state.hot = if ctx.state.hot then cpu >= 60 else cpu >= 80
        end
        if not (cpu and ctx.state.hot) then
            return { gap = 0, ui.box{ w = 0, h = 0 } }
        end
        return { gap = 0, ui.box{ w = 0, h = 0 },
            word(ctx, "CPU", { color = "red", figure = tostring(math.round(cpu)) }) }
    end,

    -- Workspaces read like the site's REVISION HISTORY: the current one is the solid purple RELEASED
    -- block. A short name (the usual number) is misprinted like the icon pack: on the current
    -- workspace, ink over a slipped cream plate on an orange block that sits crooked on the tab;
    -- elsewhere, muted and only tilted. Empty ones are struck through.
    workspaceMarker = function(ctx, workspace, style, m, occupied)
        if m.indicator == "dots" or (m.compact and not style.labels) then
            return nil
        end
        local s = m.scale
        local name = caps(workspace.name)
        local short = (utf8.len(name) or #name) <= 2 and not m.vertical
        if not short or (not occupied and not workspace.focused) then
            local label = ui.text{ text = name, font = HEAVY, size = PLACE * s,
                color = if workspace.focused then "secondaryContainerForeground" else "mutedForeground" }
            if not occupied and not workspace.focused then
                label.opacity = 0.55
                return ui.stack{ label, ui.box{ w = 1, h = 1.5, fill = "accent", grow = 1 } }
            end
            return label
        end
        local slip = mistakes(name)
        local size = (if workspace.focused then 20 else 19) * s
        local figure = ctx.format.measure(name, { font = HEAVY, size = size })
        if not workspace.focused then
            local width = figure + 4 * s
            return ui.stack{ w = width, h = m.icon,
                ui.text{ text = name, font = HEAVY, size = size, color = "mutedForeground", rotate = slip[1] } }, width
        end
        local plate, ink = misprinted(name, size, "#171512FF", "#EFE9DCFF", slip, s)
        local block = math.max(29 * s, figure + 16 * s)
        -- The block hangs out of the tab on the left and at the top; `width` is what it takes inside,
        -- after the pill's own leading space (6).
        local width = block - 7.5 * s
        local left = -(block - width) / 2 + slip[4] * s / 2
        local h = style.height - TAB_INSET * s
        return ui.stack{ w = width, h = h,
            ui.box{ w = block, h = h + 2 * s, radius = 3 * s, fill = "orange", rotate = -0.6 * slip[1],
                dx = left, dy = slip[5] * s / 2 },
            ui.stack{ w = block, h = h, dx = left, plate, ink } }, width
    end,
    -- The active workspace is one solid purple block (name and its apps). The others step
    -- back through their muted names only: app icons stay at full strength so similar
    -- icons remain tellable apart.
    workspacePill = function(pill, workspace, style, m, occupied)
        -- rev. B: the focused workspace is a tab standing on the bottom rule: rounded where the
        -- purple meets open paper, square at the foot (squared off in workspaceGroup).
        pill.radius = 0
        pill.border = nil
        pill.opacity = 1
        pill.hover = nil  -- hover is crop marks, added in workspaceGroup
        if workspace.focused then
            pill.fill = "indigo"
            pill.radius = TAB * (style.height / BASE)
            pill.h = style.height - TAB_INSET * (style.height / BASE)
        else
            pill.fill = nil
        end
        -- No zoom on the block: scale is relative to width, so a full workspace grew
        -- tens of points and slid under its neighbours. The hover tint marks it, and
        -- each icon still lifts on its own hover.
        pill.hoverAnimate = "spring"
    end,
    -- The focused window's icon: OmniWM marks it with a glow (accent at 50%, which goes
    -- lavender over the purple block), set after windowIcon and workspacePill run. Once the
    -- pills are built, swap the glow for a short orange rule under the icon, like the rule
    -- under a heading. Returns nil: the stock layout is kept.
    workspaceGroup = function(ctx, pills, cells, style, m)
        local s = m.scale
        local function mark(node)
            local hit = false
            for _, child in ipairs(node) do
                if type(child) == "table" then
                    if child.shadow ~= nil and child.shadowRadius ~= nil then
                        child.shadow = nil
                        child.shadowRadius = nil
                        hit = true
                    else
                        mark(child)
                    end
                end
            end
            if hit then
                -- a short orange rule under the icon, nearly its full width
                local h = math.max(2, math.round(2.5 * s))
                node[#node + 1] = liveRule(tostring(node.key or "rule"), math.round(m.icon * 0.85), h, 0, s)
            end
        end
        mark(pills)
        -- Hover (rev. B): crop marks in the hovered workspace's corners, like every other cell. The
        -- focused cell gets a hairline rule at each side instead, so it reads as a title-block cell.
        local len, t = math.round(6 * s), math.max(1.5, math.round(1.5 * s))
        for i, node in ipairs(pills) do
            if type(node) == "table" then
                local id = node.key or i
                local focused = node.fill == "indigo"
                local wrap = { key = node.key, onHover = function(c, event)
                        if event.phase == "began" then
                            c.state.wsHover = id
                        elseif event.phase == "ended" and c.state.wsHover == id then
                            c.state.wsHover = nil
                        end
                    end, node }
                if focused then
                    -- the tab: the pill keeps its indigo fill and radius, bottom-aligned in a
                    -- full-height wrapper; a square foot behind it (half its height) cancels the
                    -- bottom radius. The foot is a path so it stretches to the pill's width (the
                    -- widget doesn't always know that width).
                    wrap.h = style.height
                    node.align = "bottom"
                    table.insert(wrap, 1, ui.path{ h = math.round(node.h / 2), align = "bottom",
                        viewBox = { 0, 0, 100, 10 }, d = "M0 0 H100 V10 H0 Z", fill = "indigo" })
                else
                    -- Every pill always carries the marks (hidden unless hovered): changing only their
                    -- opacity keeps the tree stable, so the icons aren't rebuilt (no flicker).
                    local on = if ctx.state.wsHover == id then 1 else 0
                    for _, a in ipairs({ "topLeading", "topTrailing", "bottomLeading", "bottomTrailing" }) do
                        wrap[#wrap + 1] = ui.box{ align = a, w = len, h = t, fill = "foreground", opacity = on }
                        wrap[#wrap + 1] = ui.box{ align = a, w = t, h = len, fill = "foreground", opacity = on }
                    end
                end
                if focused then
                    -- Room for the crooked number block, which hangs out of the tab on the left:
                    -- the widget clips at its own edge.
                    wrap.key = nil
                    pills[i] = ui.row{ key = node.key, gap = 0, ui.box{ w = 4 * s, h = 1 }, ui.stack(wrap) }
                else
                    pills[i] = ui.stack(wrap)
                end
            end
        end
        return nil
    end,
    -- App icons inside a workspace take the hover before the pill does, so they get the same
    -- lift on their own (Default: 1.05).
    windowIcon = function(icon, glyph, item, style, m)
        icon.hoverScale = 1.12
        icon.hoverAnimate = "spring"
    end,
    -- Floating windows: the stock marker is a thin grey SF symbol. Here it is two overlapping
    -- rounded squares in the style's muted cream, the front one solid-edged, sized to sit with
    -- the app icons that follow it.
    floatingGroup = function(icons, style, m)
        local s = m.scale
        local size = math.round(m.icon * 0.42)
        local edge = math.max(1.5, 1.5 * s)
        local off = math.round(size * 0.35)
        local marker = ui.stack{ w = size + off, h = size + off,
            ui.box{ align = "topTrailing", w = size, h = size, radius = 3 * s,
                border = "mutedForeground", borderWidth = edge },
            ui.box{ align = "bottomLeading", w = size, h = size, radius = 3 * s,
                fill = "background", border = "secondaryForeground", borderWidth = edge } }
        local gap = math.round(3 * s)
        local row = { gap = gap, ui.box{ w = 2 * s, h = 1 }, marker }
        for _, icon in ipairs(icons) do
            row[#row + 1] = icon
        end
        return ui.row(row), 2 * s + size + off + #icons * m.slot + (#icons + 1) * gap
    end,
    -- Window count on a merged app icon: a small orange tag pinned to the icon's top-right
    -- corner (left unaligned, it sat centred and hid the icon).
    countBadge = function(label, m)
        local s = m.scale
        local h = math.round(math.max(10, m.icon * 0.46))
        return ui.row{ align = "topTrailing", dx = math.round(2 * s), dy = math.round(-1 * s),
            h = h, radius = 2 * s, fill = "accent",
            ui.box{ w = 2.5 * s, h = 1 },
            ui.text{ text = label, font = MONO, size = math.max(7.5, h * 0.72), weight = "bold",
                color = "accentForeground" },
            ui.box{ w = 2.5 * s, h = 1 } }
    end,

    -- Window picker (click a merged icon): the app name as an Anton heading with its rule, each
    -- window numbered in mono with its own close button, and the focused one as the solid purple
    -- block, like the focused workspace. Default appends an orange check circle for the focused row after this hook; the
    -- flag is lowered here to skip it and raised again in pickerHeader, which runs after the rows.
    pickerRow = function(row, window, item)
        local index = 0
        for i, w in ipairs(item.windows) do
            if w.id == window.id then index = i end
        end
        local title = row[1]
        title.font = SANS
        title.style = nil
        title.color = if window.focused then "foreground" else "secondaryForeground"
        if title.maxWidth then title.maxWidth -= 24 + 30 end
        table.insert(row, 1, ui.text{ text = string.format("%02d", index), font = MONO, size = 10.5,
            weight = "medium", color = if window.focused then "foreground" else "mutedForeground" })
        row.radius = 0
        row.pad = 9
        -- Close just this window (a normal close: unsaved documents still ask to save).
        row[#row + 1] = button("xmark", "window close " .. window.id, { w = 22, h = 22,
            border = if window.focused then "foreground/0.5" else "border/0.5",
            color = if window.focused then "foreground" else "secondaryForeground",
            help = "Close " .. (if window.title ~= "" then window.title else item.name) })
        if window.focused then
            row.fill = "indigo"
            window.focused = false
            window.pickerFocused = true
        end
    end,
    pickerHeader = function(header, item)
        for _, w in ipairs(item.windows) do
            if w.pickerFocused then
                w.focused = true
                w.pickerFocused = nil
            end
        end
        header.center = false
        header[1] = heading(item.name, (header.w or 280) - 36)
    end,

    -- Sound panel: Default's content (it brings its own SOUND heading) plus a MICROPHONE box
    -- drawn like the content's own boxed sections.
    audioPanel = function(ctx, m)
        local audio = require("./audio")
        local props = { w = 348, audio.content(ctx, 320, m) }
        local mic = require("./mic").content(ctx, 296)
        if mic then
            props[#props + 1] = ui.column{ w = 320, pad = 12, gap = 10, radius = 0, center = false,
                border = "border/0.45", borderWidth = 1, heading("Microphone", 296), mic }
        end
        return panel(props)
    end,
})
