-- Building blocks of every window: rounded glass panels, the white primary button, tabs, badges,
-- switches, text fields, lists, meters and icons.
local _, ns = ...

local Widgets = {}
ns.Widgets = Widgets

local function colors()
  return ns.Theme.colors
end

-- Rounded textures from scripts/make-textures.mjs: side length and corner radius in pixels.
local ROUND = {
  large = { size = 32, radius = 12, fill = "Round12", edge = "RoundEdge12" },
  small = { size = 16, radius = 6, fill = "Round6", edge = "RoundEdge6" },
}

---A rounded rectangle filling `frame`, made of nine slices of a rounded texture. kind "fill" or
---"edge" (a 1px outline). Returns an object with :setColor(color) and :setShown(shown).
---@param frame table
---@param radius number corner size on screen
---@param color table
---@param kind string|nil "fill" (default) or "edge"
---@param layer string|nil draw layer, default BACKGROUND
---@param sublevel number|nil
---@return table
function Widgets.round(frame, radius, color, kind, layer, sublevel)
  local spec = radius >= 9 and ROUND.large or ROUND.small
  local file = ns.Theme.media .. "Textures\\" .. (kind == "edge" and spec.edge or spec.fill)
  local cut = spec.radius / spec.size
  local parts = {}
  local function piece(left, right, top, bottom)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    texture:SetTexture(file)
    texture:SetTexCoord(left, right, top, bottom)
    parts[#parts + 1] = texture
    return texture
  end
  local tl = piece(0, cut, 0, cut)
  local tr = piece(1 - cut, 1, 0, cut)
  local bl = piece(0, cut, 1 - cut, 1)
  local br = piece(1 - cut, 1, 1 - cut, 1)
  for _, corner in ipairs({ tl, tr, bl, br }) do
    corner:SetSize(radius, radius)
  end
  tl:SetPoint("TOPLEFT")
  tr:SetPoint("TOPRIGHT")
  bl:SetPoint("BOTTOMLEFT")
  br:SetPoint("BOTTOMRIGHT")
  local top = piece(cut, 1 - cut, 0, cut)
  top:SetPoint("TOPLEFT", tl, "TOPRIGHT")
  top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  local bottom = piece(cut, 1 - cut, 1 - cut, 1)
  bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT")
  bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  local left = piece(0, cut, cut, 1 - cut)
  left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT")
  left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
  local right = piece(1 - cut, 1, cut, 1 - cut)
  right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT")
  right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  local center = piece(cut, 1 - cut, cut, 1 - cut)
  center:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT")
  center:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")

  local shape = { parts = parts }
  function shape.setColor(_, value)
    for _, part in ipairs(parts) do
      part:SetVertexColor(value[1], value[2], value[3], value[4] or 1)
    end
  end
  function shape.setShown(_, shown)
    for _, part in ipairs(parts) do
      part:SetShown(shown)
    end
  end
  shape:setColor(color)
  return shape
end

---A rounded panel: fill plus hairline edge. Returns fill, edge (objects with :setColor).
---@param frame table
---@param radius number
---@param fill table|nil
---@param edge table|nil
---@return table fill
---@return table edge
function Widgets.surface(frame, radius, fill, edge)
  local back = Widgets.round(frame, radius, fill or colors().surface, "fill", "BACKGROUND", -6)
  local line = Widgets.round(frame, radius, edge or colors().line, "edge", "BACKGROUND", -5)
  return back, line
end

---@param parent table
---@param size number
---@param color table|nil
---@param kind boolean|string|nil font kind for Theme.text
---@return table FontString
function Widgets.label(parent, size, color, kind)
  local text = parent:CreateFontString(nil, "OVERLAY")
  ns.Theme.text(text, size, color or colors().ink, kind)
  text:SetJustifyH("LEFT")
  text:SetWordWrap(false)
  return text
end

---A small section label (muted, medium weight).
---@param parent table
---@param text string
---@return table FontString
function Widgets.heading(parent, text)
  local heading = Widgets.label(parent, 11, colors().mute, "medium")
  heading:SetText(text)
  return heading
end

---A hairline that fades to the right,
---@param parent table
---@return table Texture
function Widgets.rule(parent)
  local rule = parent:CreateTexture(nil, "BORDER")
  Widgets.hairline(rule)
  ns.Theme.paint(rule, colors().line)
  return rule
end

---Makes a texture exactly one screen pixel tall (or wide), whatever the UI scale, so it stays
---sharp instead of a blurred 1.3 px line.
---@param texture table
---@param vertical boolean|nil
function Widgets.hairline(texture, vertical)
  if PixelUtil then
    if vertical then
      PixelUtil.SetWidth(texture, 1, 1)
    else
      PixelUtil.SetHeight(texture, 1, 1)
    end
  elseif vertical then
    texture:SetWidth(1)
  else
    texture:SetHeight(1)
  end
  if texture.SetSnapToPixelGrid then
    texture:SetSnapToPixelGrid(true)
    texture:SetTexelSnappingBias(0)
  end
end

-- Remembers whether the mouse is on a control and paints it again when that changes. Painting for
-- any other reason (a refresh, a new text) keeps it lit.
local function follow(control, paint)
  control.over = false
  -- A control turned off under the mouse still has to know when the mouse leaves.
  if control:GetObjectType() == "Button" then
    control:SetMotionScriptsWhileDisabled(true)
  end
  control:SetScript("OnEnter", function()
    control.over = true
    paint()
  end)
  control:SetScript("OnLeave", function()
    control.over = false
    paint()
  end)
  control:SetScript("OnHide", function()
    control.over = false
    paint()
  end)
end

local BUTTONS = {
  primary = { fill = "ink", hover = "inkHover", text = "onInk", edge = nil },
  ghost = {
    fill = "surface",
    hover = "hover",
    text = "ink",
    edge = "control",
    edgeHover = "controlHover",
  },
  quiet = { fill = { 0, 0, 0, 0 }, hover = "hover", text = "mute", textHover = "ink", edge = nil },
  disabled = { fill = { 0, 0, 0, 0 }, hover = { 0, 0, 0, 0 }, text = "dim", edge = "line" },
}

local function resolve(value)
  if type(value) == "string" then
    return colors()[value]
  end
  return value
end

---A button. kind: "primary" (white, one per screen), "ghost" (secondary) or "quiet".
---@param parent table
---@param text string
---@param kind string|nil
---@param onClick function|nil
---@return table Button with :setText, :setKind, :setEnabled
function Widgets.button(parent, text, kind, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetHeight(30)
  local fill = Widgets.round(button, 6, colors().ink, "fill", "BACKGROUND", -6)
  local edge = Widgets.round(button, 6, colors().line, "edge", "BACKGROUND", -5)
  local label = button:CreateFontString(nil, "OVERLAY")
  label:SetPoint("CENTER", 0, 0)
  button.label = label
  button.kind = kind or "ghost"
  button.enabled = true

  local function paint()
    -- Disabled reads as disabled whatever the kind: flat, outlined, dim text.
    local style = button.enabled and (BUTTONS[button.kind] or BUTTONS.ghost) or BUTTONS.disabled
    local over = button.over
    fill:setColor(resolve(over and style.hover or style.fill))
    edge:setShown(style.edge ~= nil)
    if style.edge then
      edge:setColor(resolve(over and style.edgeHover or style.edge))
    end
    ns.Theme.text(label, 13, resolve(over and style.textHover or style.text), "strong")
  end

  button.extraWidth = 28

  function button.setText(_, value)
    label:SetText(value)
    button:SetWidth(math.max(64, (label:GetStringWidth() or 40) + button.extraWidth))
  end

  function button.setKind(_, value)
    button.kind = value
    paint()
  end

  function button.setEnabled(_, enabled)
    button.enabled = enabled and true or false
    button:SetEnabled(button.enabled)
    paint()
  end

  follow(button, paint)
  -- The text goes down with the press.
  button:SetScript("OnMouseDown", function()
    label:SetPoint("CENTER", 0, button.enabled and -1 or 0)
  end)
  button:SetScript("OnMouseUp", function()
    label:SetPoint("CENTER", 0, 0)
  end)
  if onClick then
    button:SetScript("OnClick", onClick)
  end
  paint()
  button:setText(text)
  return button
end

-- Line glyphs drawn with rotated textures: { angle, length, x, y } per stroke.
local GLYPHS = {
  close = { { 45, 12, 0, 0 }, { -45, 12, 0, 0 } },
  plus = { { 0, 9, 0, 0 }, { 90, 9, 0, 0 } },
  minus = { { 0, 9, 0, 0 } },
}

---Draws a glyph from GLYPHS on a frame. Returns its line textures.
---@param frame table
---@param glyph string
---@param color table
---@return table[]
function Widgets.glyph(frame, glyph, color)
  local lines = {}
  for index, stroke in ipairs(GLYPHS[glyph]) do
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetSize(stroke[2], 1.5)
    line:SetPoint("CENTER", frame, "CENTER", stroke[3], stroke[4])
    line:SetRotation(math.rad(stroke[1]))
    ns.Theme.paint(line, color)
    lines[index] = line
  end
  return lines
end

---A square header button with a glyph from GLYPHS on a rounded hover surface.
---@param parent table
---@param glyph string
---@param onClick function
---@return table Button with :setEnabled(enabled)
function Widgets.glyphButton(parent, glyph, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(28, 28)
  local hover = Widgets.round(button, 6, colors().hover)
  hover:setShown(false)
  local lines = Widgets.glyph(button, glyph, colors().mute)
  button.enabled = true
  local function paint()
    local lit = button.over and button.enabled
    hover:setShown(lit)
    for _, line in ipairs(lines) do
      ns.Theme.paint(line, lit and colors().ink or colors().mute)
      line:SetAlpha(button.enabled and 1 or 0.35)
    end
  end
  function button.setEnabled(_, enabled)
    button.enabled = enabled
    button:SetEnabled(enabled)
    paint()
  end
  follow(button, paint)
  button:SetScript("OnClick", onClick)
  return button
end

---The window's close button.
---@param parent table
---@param onClick function
---@return table Button
function Widgets.closeButton(parent, onClick)
  return Widgets.glyphButton(parent, "close", onClick)
end

---Tabs: a rounded track, the active tab raised.
---@param parent table
---@param options table[] { value, label }
---@param onSelect function(value)
---@param style table|nil { size = font size, height, pad = around each label, width = of the whole
---track, shared equally }
---@return table Frame with :setValue(value), :setLabel(value, text), :setAvailable(value, shown)
function Widgets.tabs(parent, options, onSelect, style)
  style = style or {}
  local height = style.height or 32
  local track = CreateFrame("Frame", nil, parent)
  track:SetHeight(height)
  Widgets.round(track, 9, colors().surface, "fill", "BACKGROUND", -6)
  local x = 3
  local items = {}
  for index, option in ipairs(options) do
    local tab = CreateFrame("Button", nil, track)
    tab:SetHeight(height - 6)
    tab.fill = Widgets.round(tab, 6, colors().panel2)
    tab.edge = Widgets.round(tab, 6, colors().line, "edge", "BACKGROUND", 1)
    tab.label = tab:CreateFontString(nil, "OVERLAY")
    tab.label:SetPoint("CENTER")
    ns.Theme.text(tab.label, style.size or 13, colors().mute, "medium")
    tab.label:SetText(option.label)
    tab:SetWidth(
      style.width and (style.width - 4 - 2 * #options) / #options
        or (tab.label:GetStringWidth() or 50) + (style.pad or 26)
    )
    tab:SetPoint("LEFT", x, 0)
    x = x + tab:GetWidth() + 2
    tab.value = option.value
    tab:SetScript("OnClick", function()
      onSelect(option.value)
    end)
    follow(tab, function()
      track:setValue(track.value)
    end)
    items[index] = tab
  end
  track:SetWidth(x + 1)

  ---A dot on a tab: something waits there.
  function track.setDot(_, value, shown)
    for _, tab in ipairs(items) do
      if tab.value == value then
        if not tab.dot and shown then
          tab.dot = CreateFrame("Frame", nil, tab)
          tab.dot:SetSize(6, 6)
          tab.dot:SetPoint("TOPRIGHT", -5, -4)
          tab.dot.fill = Widgets.round(tab.dot, 3, colors().zone)
        end
        if tab.dot then
          tab.dot:SetShown(shown)
          tab.dot.fill:setColor(colors().zone)
        end
      end
    end
  end

  local function layout()
    local at = 3
    for _, tab in ipairs(items) do
      if tab:IsShown() then
        tab:SetPoint("LEFT", at, 0)
        at = at + tab:GetWidth() + 2
      end
    end
    track:SetWidth(at + 1)
  end

  ---Changes the text of one tab and makes room for it.
  function track.setLabel(_, value, text)
    for _, tab in ipairs(items) do
      if tab.value == value and tab.label:GetText() ~= text then
        tab.label:SetText(text)
        tab:SetWidth(tab.label:GetStringWidth() + (style.pad or 26))
      end
    end
    layout()
  end

  ---Takes one tab away, or brings it back.
  function track.setAvailable(_, value, available)
    for _, tab in ipairs(items) do
      if tab.value == value then
        tab:SetShown(available)
      end
    end
    layout()
  end

  function track.setValue(_, value)
    track.value = value
    for _, tab in ipairs(items) do
      local on = tab.value == value
      tab.fill:setShown(on or tab.over)
      tab.fill:setColor(on and colors().panel2 or colors().raisedRow)
      tab.edge:setShown(on)
      local color = (on or tab.over) and colors().ink or colors().mute
      tab.label:SetTextColor(color[1], color[2], color[3])
    end
  end
  return track
end

local BADGES = {
  neutral = { "surface", "mute" },
  zone = { "zoneDim", "zoneBright" },
  good = { "goodDim", "good" },
  warn = { "warnDim", "warn" },
  win = { "zone", "onInk" },
  given = { "good", "onInk" },
  SR = { "zone", "onInk" },
  MS = { "zoneDim", "zoneBright" },
  OS = { "surface", "ink" },
}

---A small rounded badge.
---@param parent table
---@return table Frame with :set(text, tone)
function Widgets.badge(parent)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(40, 18)
  local fill = Widgets.round(frame, 5, colors().surface)
  local label = frame:CreateFontString(nil, "OVERLAY")
  label:SetPoint("CENTER", 0, 0)
  ns.Theme.text(label, 11, colors().mute, "medium")

  function frame.set(_, text, tone)
    local pair = BADGES[tone] or BADGES.neutral
    fill:setColor(colors()[pair[1]])
    ns.Theme.text(label, 11, colors()[pair[2]], "medium")
    label:SetText(text)
    frame:SetWidth((label:GetStringWidth() or 24) + 14)
  end
  frame:set("", "neutral")
  return frame
end

---A toggle chip for settings (a badge-like button that lights up when on).
---@param parent table
---@param text string
---@param onClick function
---@return table Button with :setOn(on), :setText(text), .tone = "good" or "warn" instead of the
---raid's accent
function Widgets.chip(parent, text, onClick)
  local chip = CreateFrame("Button", nil, parent)
  chip:SetHeight(28)
  local fill, edge = Widgets.surface(chip, 6)
  -- Over the fill of a chip that is on, so the mouse is seen there too.
  local glow = Widgets.round(chip, 6, colors().raisedRow, "fill", "BACKGROUND", -4)
  local label = chip:CreateFontString(nil, "OVERLAY")
  label:SetPoint("CENTER")
  chip.on = false

  local function paint()
    local c = colors()
    local over, tone = chip.over, chip.tone
    fill:setColor(not chip.on and (over and c.hover or c.surface) or c[(tone or "zone") .. "Dim"])
    glow:setShown(chip.on and over or false)
    edge:setColor(chip.on and c[tone or "zone"] or over and c.controlHover or c.control)
    local ink = chip.on and c[tone or "zoneBright"] or over and c.ink or c.mute
    ns.Theme.text(label, 13, ink, "medium")
  end

  function chip.setOn(_, on)
    chip.on = on and true or false
    paint()
  end

  function chip.setText(_, value)
    label:SetText(value)
    chip:SetWidth((label:GetStringWidth() or 60) + 24)
  end

  follow(chip, paint)
  chip:SetScript("OnClick", onClick)
  paint()
  chip:setText(text)
  return chip
end

---A switch with a label on its right.
---@param parent table
---@param text string
---@param onClick function
---@return table Button with :setOn(on), :setText(text), :setEnabled(enabled)
function Widgets.toggle(parent, text, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetHeight(20)
  local track = CreateFrame("Frame", nil, button)
  track:SetSize(30, 18)
  track:SetPoint("LEFT")
  local trackFill = Widgets.round(track, 9, colors().lineStrong)
  local knob = CreateFrame("Frame", nil, track)
  knob:SetSize(14, 14)
  local knobFill = Widgets.round(knob, 7, colors().ink, "fill", "ARTWORK")
  local label = button:CreateFontString(nil, "OVERLAY")
  label:SetPoint("LEFT", track, "RIGHT", 8, 0)
  button.on, button.enabled = false, true

  local function paint()
    local c = colors()
    local over = button.over and button.enabled
    trackFill:setColor(button.on and c.zone or over and c.controlHover or c.lineStrong)
    knobFill:setColor(c.ink)
    knob:ClearAllPoints()
    knob:SetPoint(
      button.on and "RIGHT" or "LEFT",
      track,
      button.on and "RIGHT" or "LEFT",
      button.on and -2 or 2,
      0
    )
    ns.Theme.text(label, 13, not button.enabled and c.dim or (over and c.ink or c.mute), "medium")
  end

  function button.setOn(_, on)
    button.on = on and true or false
    paint()
  end

  function button.setText(_, value)
    label:SetText(value)
    button:SetWidth(40 + (label:GetStringWidth() or 120))
  end

  function button.setEnabled(_, enabled)
    button.enabled = enabled and true or false
    button:SetEnabled(button.enabled)
    button:SetAlpha(button.enabled and 1 or 0.5)
    paint()
  end

  follow(button, paint)
  button:SetScript("OnClick", onClick)
  paint()
  button:setText(text)
  return button
end

---A square icon with rounded corners and a hairline edge.
---@param parent table
---@param size number
---@return table Frame with .texture and :setEdge(color)
function Widgets.roundIcon(parent, size)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(size, size)
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local mask = frame.CreateMaskTexture and frame:CreateMaskTexture()
  if mask then
    mask:SetTexture(
      ns.Theme.media .. "Textures\\IconMask",
      "CLAMPTOBLACKADDITIVE",
      "CLAMPTOBLACKADDITIVE"
    )
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end
  local edge = Widgets.round(frame, size >= 32 and 6 or 5, colors().line, "edge", "OVERLAY")
  frame.texture = icon
  function frame.setEdge(_, color)
    edge:setColor(color)
  end
  return frame
end

---An item icon with rounded corners and a thin quality edge; hovering shows the item tooltip.
---@param parent table
---@param size number
---@return table Frame with :setItem(item)
function Widgets.itemIcon(parent, size)
  local frame = Widgets.roundIcon(parent, size)
  frame:EnableMouse(true)

  function frame.setItem(_, item)
    frame.item = item
    frame.texture:SetTexture(item and item.icon or 134400)
    local r, g, b = ns.Items.qualityColor(item and item.quality)
    frame:setEdge({ r, g, b, 0.55 })
  end

  frame:SetScript("OnEnter", function(self)
    local item = self.item
    if not item then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if item.link then
      GameTooltip:SetHyperlink(item.link)
    else
      GameTooltip:SetItemByID(item.id)
    end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return frame
end

---A class colour made readable on the glass, or the ink colour when unknown.
---@param classFile string|nil
---@return number r
---@return number g
---@return number b
function Widgets.classColor(classFile)
  local color = classFile
    and (
      (C_ClassColor and C_ClassColor.GetClassColor(classFile))
      or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
    )
  if color then
    -- Text on dark glass: dark class colours (shaman blue, warlock purple) are lifted so they
    -- read; light ones barely change.
    local luminance = 0.299 * color.r + 0.587 * color.g + 0.114 * color.b
    return ns.Theme.lighten(color.r, color.g, color.b, luminance < 0.55 and 0.35 or 0.08)
  end
  local ink = colors().ink
  return ink[1], ink[2], ink[3]
end

---A thin rounded bar. Returns a frame with :setValue(fraction, color).
---@param parent table
---@param width number
---@param height number|nil
---@return table
function Widgets.bar(parent, width, height)
  height = height or 6
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  Widgets.round(bar, height / 2, colors().line)
  local fill = CreateFrame("Frame", nil, bar)
  fill:SetPoint("TOPLEFT")
  fill:SetPoint("BOTTOMLEFT")
  local fillShape = Widgets.round(fill, height / 2, colors().zone, "fill", "ARTWORK")
  bar.current, bar.target = 0, 0

  local function apply(value)
    bar.current = value
    fill:SetWidth(math.max(height, value))
    fill:SetShown(value > 0.5)
  end

  -- The fill eases to its new width.
  local function step(self, elapsed)
    local gap = self.target - self.current
    if math.abs(gap) < 0.5 then
      apply(self.target)
      self:SetScript("OnUpdate", nil)
      return
    end
    apply(self.current + gap * math.min(1, elapsed * 10))
  end

  ---@param fraction number 0..1
  ---@param color table|nil
  ---@param instant boolean|nil skip the easing
  function bar.setValue(_, fraction, color, instant)
    fraction = math.max(0, math.min(1, fraction))
    bar.target = width * fraction
    fillShape:setColor(color or colors().zone)
    if instant or not bar:IsVisible() then
      apply(bar.target)
      bar:SetScript("OnUpdate", nil)
    else
      bar:SetScript("OnUpdate", step)
    end
  end

  function bar.setWidth(_, value)
    width = value
    bar:SetWidth(value)
  end
  bar:setValue(1, nil, true)
  return bar
end

---Points a window's banner at the planned raid's artwork.
---@param frame table a frame from Widgets.window
function Widgets.paintBanner(frame)
  if frame.banner then
    frame.banner:SetTexture(ns.Theme.media .. "Art\\" .. ns.Theme.art(frame.bannerKind))
  end
end

---A movable, closable glass window with a title. Set `frame.onShow` / `frame.onHide` for show and
---hide work. Returns frame, header.
---@param name string global frame name (Escape closes it)
---@param width number
---@param height number
---@param title string
---@param saveKey string key in PugsmithCharDB.windows
---@param defaultPoint table|nil { point, relativePoint, x, y } when nothing is saved
---@param banner table|nil { kind, height } zone artwork across the top ("Main" or "Roll")
---@return table frame
---@return table header
function Widgets.window(name, width, height, title, saveKey, defaultPoint, banner)
  local c = colors()
  local frame = CreateFrame("Frame", name, UIParent)
  frame:SetSize(width, height)
  frame:SetFrameStrata("HIGH")
  frame:SetScale(PugsmithDB.settings.scale)
  frame:SetToplevel(true)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:Hide()

  Widgets.round(frame, 12, c.glass, "fill", "BACKGROUND", -7)
  -- The zone's artwork faded into the glass.
  if banner then
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    frame.bannerKind = banner.kind
    art:SetTexture(ns.Theme.media .. "Art\\" .. ns.Theme.art(banner.kind))
    art:SetPoint("TOPLEFT", 1, -1)
    art:SetPoint("TOPRIGHT", -1, -1)
    art:SetHeight(banner.height)
    frame.banner = art
  end
  Widgets.round(frame, 12, c.line, "edge", "BACKGROUND", -5)
  local lit = frame:CreateTexture(nil, "BORDER")
  lit:SetHeight(1)
  lit:SetPoint("TOPLEFT", 12, -1)
  lit:SetPoint("TOPRIGHT", -12, -1)
  lit:SetColorTexture(1, 1, 1, 0.06)

  local header = CreateFrame("Frame", nil, frame)
  header:SetPoint("TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", 0, 0)
  header:SetHeight(48)

  local titleText = Widgets.label(header, 17, c.ink, "display")
  titleText:SetPoint("LEFT", 18, 0)
  titleText:SetText(title)
  header.title = titleText

  local badge = Widgets.badge(header)
  badge:SetPoint("LEFT", titleText, "RIGHT", 10, 0)
  badge:set(ns.L["Test mode"], "warn")
  badge:Hide()
  header.badge = badge

  header.close = Widgets.closeButton(header, function()
    frame:Hide()
  end)
  header.close:SetPoint("RIGHT", -10, 0)

  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function()
    frame:StartMoving()
  end)
  header:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    local point, _, relativePoint, px, py = frame:GetPoint()
    PugsmithCharDB.windows[saveKey] = { point, relativePoint, px, py }
  end)

  local fade = frame:CreateAnimationGroup()
  local alpha = fade:CreateAnimation("Alpha")
  alpha:SetFromAlpha(0)
  alpha:SetToAlpha(1)
  alpha:SetDuration(0.15)
  frame:SetScript("OnShow", function(self)
    fade:Play()
    ns.Theme.settle()
    Widgets.paintBanner(self)
    if self.onShow then
      self.onShow(self)
    end
  end)
  frame:SetScript("OnHide", function(self)
    if self.onHide then
      self.onHide(self)
    end
  end)

  local saved = PugsmithCharDB.windows[saveKey]
  if type(saved) == "table" and type(saved[1]) == "string" then
    frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
  elseif defaultPoint then
    frame:SetPoint(defaultPoint[1], UIParent, defaultPoint[2], defaultPoint[3], defaultPoint[4])
  else
    frame:SetPoint("CENTER")
  end
  UISpecialFrames[#UISpecialFrames + 1] = name
  return frame, header
end

---The icon of a role or kind (Comp.kind), in its colour.
---@param parent table
---@param size number
---@return table Texture with :setRole(role, color)
function Widgets.roleIcon(parent, size)
  local icon = parent:CreateTexture(nil, "ARTWORK")
  icon:SetSize(size, size)
  function icon.setRole(self, role, color)
    self:SetTexture(ns.Theme.media .. "Icons\\" .. role)
    local tint = color or colors()[role]
    self:SetVertexColor(tint[1], tint[2], tint[3], tint[4] or 1)
  end
  return icon
end

local CLASS_ICON = "Interface\\Icons\\ClassIcon_"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

---A class icon with rounded corners.
---@param parent table
---@param size number
---@return table Frame with :setClass(classFile)
function Widgets.classIcon(parent, size)
  local frame = Widgets.roundIcon(parent, size)
  function frame.setClass(_, classFile)
    frame.texture:SetTexture(classFile and CLASS_ICON .. classFile or UNKNOWN_ICON)
  end
  return frame
end

---Shows a plain tooltip on a frame.
---@param frame table
---@param text string|function a function may return nil: no tooltip then
function Widgets.tip(frame, text)
  frame:EnableMouse(true)
  frame:HookScript("OnEnter", function(self)
    local value = text
    if type(text) == "function" then
      value = text()
    end
    if value and value ~= "" then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(value, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end
  end)
  frame:HookScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

---A text field. `onChange(text)` runs when the player leaves it or presses Enter.
---@param parent table
---@param width number
---@param options table { placeholder, height, multiline, onChange, onType, onEnter, max }; when
---onEnter(text) returns true the field is emptied
---@return table Frame with .box, :setText(text), :text()
function Widgets.input(parent, width, options)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(width, options.height or 30)
  local _, edge = Widgets.surface(frame, 6, nil, colors().control)
  local box = CreateFrame("EditBox", nil, frame)
  box:SetPoint("TOPLEFT", 10, options.multiline and -8 or 0)
  box:SetPoint("BOTTOMRIGHT", -10, options.multiline and 8 or 0)
  box:SetAutoFocus(false)
  box:SetMultiLine(options.multiline == true)
  if options.max then
    box:SetMaxLetters(options.max)
  end
  ns.Theme.text(box, 13, colors().ink)
  local hint = Widgets.label(frame, 13, colors().dim)
  if options.multiline then
    hint:SetPoint("TOPLEFT", 10, -8)
  else
    hint:SetPoint("LEFT", 10, 0)
  end
  hint:SetWidth(width - 20)
  hint:SetText(options.placeholder or "")
  frame.box = box
  local saved = ""

  local function paintHint()
    hint:SetShown((box:GetText() or "") == "" and not box:HasFocus())
  end
  local function commit()
    local text = strtrim(box:GetText() or "")
    if text ~= saved then
      saved = text
      if options.onChange then
        options.onChange(text)
      end
    end
  end

  function frame.setText(_, text)
    if not box:HasFocus() then
      saved = text
      box:SetText(text)
      box:SetCursorPosition(0)
      paintHint()
    end
  end
  function frame.text()
    return box:GetText() or ""
  end

  local function paintEdge()
    local c = colors()
    edge:setColor(box:HasFocus() and c.zone or box.over and c.controlHover or c.control)
  end
  follow(box, paintEdge)
  box:SetScript("OnEditFocusGained", function()
    paintEdge()
    paintHint()
  end)
  box:SetScript("OnEditFocusLost", function()
    paintEdge()
    commit()
    paintHint()
  end)
  box:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
  end)
  if not options.multiline then
    box:SetScript("OnEnterPressed", function(self)
      local text = self:GetText() or ""
      if options.onEnter and strtrim(text) ~= "" and options.onEnter(text) then
        self:SetText("")
      end
      self:ClearFocus()
    end)
  end
  box:SetScript("OnTextChanged", function(_, byPlayer)
    paintHint()
    if byPlayer and options.onType then
      options.onType(box:GetText() or "")
    end
  end)
  return frame
end

---A "− value +" control.
---@param parent table
---@param options table { min, max, step, get, set, format }
---@return table Frame with :refresh()
function Widgets.stepper(parent, options)
  local frame = CreateFrame("Frame", nil, parent)
  frame:SetSize(options.width or 104, 28)
  Widgets.surface(frame, 6, nil, colors().control)
  local value = Widgets.label(frame, 13, colors().ink, "strong")
  value:SetPoint("CENTER")
  local function move(step)
    options.set(math.max(options.min, math.min(options.max, options.get() + step)))
    frame:refresh()
  end
  local minus = Widgets.glyphButton(frame, "minus", function()
    move(-options.step)
  end)
  minus:SetPoint("LEFT", 2, 0)
  local plus = Widgets.glyphButton(frame, "plus", function()
    move(options.step)
  end)
  plus:SetPoint("RIGHT", -2, 0)
  -- Inside the outline, but pressed from its very edge.
  for _, end_ in ipairs({ minus, plus }) do
    end_:SetSize(24, 24)
    end_:SetHitRectInsets(-2, -2, -2, -2)
  end
  function frame.refresh()
    local current = options.get()
    value:SetText(options.format and options.format(current) or tostring(current))
    minus:setEnabled(current > options.min)
    plus:setEnabled(current < options.max)
  end
  return frame
end

---A list that draws only the rows in view; the mouse wheel moves it a row at a time.
---@param parent table
---@param rowHeight number
---@param create function(row) builds a row once
---@param paint function(row, item, index)
---@return table Frame with :setItems(items)
function Widgets.list(parent, rowHeight, create, paint)
  local frame = CreateFrame("Frame", nil, parent)
  frame:EnableMouseWheel(true)
  local rows, items, offset = {}, {}, 0
  -- Wider than it looks, so it can be caught.
  local rail = CreateFrame("Frame", nil, frame)
  rail:SetWidth(12)
  rail:EnableMouse(true)
  local thumb = CreateFrame("Frame", nil, rail)
  thumb:SetWidth(4)
  thumb:SetPoint("TOPRIGHT")
  thumb:SetPoint("BOTTOMRIGHT")
  local thumbFill = Widgets.round(thumb, 2, colors().lineStrong)

  local function visible()
    return math.max(1, math.floor((frame:GetHeight() + 1) / rowHeight))
  end

  local function draw()
    local count = visible()
    offset = math.max(0, math.min(offset, #items - count))
    for index = 1, math.max(count, #rows) do
      local item = index <= count and items[index + offset]
      local row = rows[index]
      if item and not row then
        row = CreateFrame("Button", nil, frame)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
        row:SetPoint("TOPRIGHT", -10, -(index - 1) * rowHeight)
        create(row)
        rows[index] = row
      end
      if row then
        row:SetShown(item ~= nil and item ~= false)
        if item then
          paint(row, item, index + offset)
        end
      end
    end
    local overflow = #items > count
    rail:SetShown(overflow)
    if overflow then
      local height = frame:GetHeight()
      local size = math.max(24, height * count / #items)
      rail:SetHeight(size)
      rail:ClearAllPoints()
      rail:SetPoint("TOPRIGHT", 0, -(height - size) * offset / (#items - count))
    end
  end

  function frame.setItems(_, value)
    items = value
    draw()
  end

  ---Goes back to the first item: the list is about to hold something else.
  function frame.toTop()
    offset = 0
  end

  ---Scrolls just enough to show an item.
  function frame.reveal(index)
    local count = visible()
    if index <= offset then
      offset = index - 1
    elseif index > offset + count then
      offset = index - count
    end
    draw()
  end

  local function cursor()
    local _, y = GetCursorPosition()
    return y / frame:GetEffectiveScale()
  end
  local function light(on)
    thumbFill:setColor(on and colors().dim or colors().lineStrong)
  end
  local function release()
    rail:SetScript("OnUpdate", nil)
    light(rail:IsMouseOver())
  end
  rail:SetScript("OnMouseDown", function()
    local grabbed, from = cursor(), offset
    rail:SetScript("OnUpdate", function()
      local travel = frame:GetHeight() - rail:GetHeight()
      local moved = (grabbed - cursor()) / math.max(1, travel) * (#items - visible())
      local target = math.max(0, math.min(from + math.floor(moved + 0.5), #items - visible()))
      if target ~= offset then
        offset = target
        draw()
      end
    end)
  end)
  rail:SetScript("OnMouseUp", release)
  rail:SetScript("OnHide", release)
  rail:SetScript("OnEnter", function()
    light(true)
  end)
  rail:SetScript("OnLeave", function()
    light(rail:GetScript("OnUpdate") ~= nil)
  end)
  frame:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta
    draw()
  end)
  return frame
end

---A dark card.
---@param parent table
---@return table Frame
function Widgets.card(parent)
  local frame = CreateFrame("Frame", nil, parent)
  Widgets.round(frame, 9, colors().card, "fill", "BACKGROUND", -6)
  Widgets.round(frame, 9, colors().line, "edge", "BACKGROUND", -5)
  return frame
end

---What a card says while it has nothing to show: an icon, a title, a line of help and, if there is
---something to do about it, a button. Place it with SetPoint("CENTER").
---@param parent table
---@param icon string file in Media/Icons
---@param width number|nil
---@return table Frame with :set(title, help, action, onClick)
function Widgets.empty(parent, icon, width)
  local frame = CreateFrame("Frame", nil, parent)
  width = width or 360
  frame:SetSize(width, 190)
  local plate = CreateFrame("Frame", nil, frame)
  plate:SetSize(52, 52)
  plate:SetPoint("TOP")
  local fill = Widgets.round(plate, 12, colors().zoneDim)
  local glyph = plate:CreateTexture(nil, "ARTWORK")
  glyph:SetSize(24, 24)
  glyph:SetPoint("CENTER")
  glyph:SetTexture(ns.Theme.media .. "Icons\\" .. icon)
  local title = Widgets.label(frame, 16, colors().ink, "display")
  title:SetPoint("TOP", 0, -68)
  local help = Widgets.label(frame, 13, colors().mute)
  help:SetPoint("TOP", 0, -94)
  help:SetWidth(width)
  help:SetJustifyH("CENTER")
  help:SetWordWrap(true)
  help:SetSpacing(4)
  local act
  local button = Widgets.button(frame, "", "primary", function()
    act()
  end)
  button:SetPoint("TOP", help, "BOTTOM", 0, -16)

  function frame.set(_, name, text, action, onClick)
    fill:setColor(colors().zoneDim)
    local tint = colors().zoneBright
    glyph:SetVertexColor(tint[1], tint[2], tint[3])
    title:SetText(name)
    help:SetText(text)
    act = onClick
    button:SetShown(action ~= nil)
    if action then
      button:setText(action)
    end
  end
  return frame
end

---Lights a row up under the mouse, also while it is on one of the row's own buttons: for the game
---that is leaving the row.
---@param row table
---@param pieces table[]|nil the row's buttons and icons
function Widgets.hoverRow(row, pieces)
  local fill = Widgets.round(row, 6, colors().raisedRow, "fill", "BACKGROUND", -4)
  fill:setShown(false)
  local all = { row }
  for _, piece in ipairs(pieces or {}) do
    all[#all + 1] = piece
  end
  for _, piece in ipairs(all) do
    piece:HookScript("OnEnter", function()
      fill:setShown(true)
    end)
    piece:HookScript("OnLeave", function()
      fill:setShown(row:IsMouseOver())
    end)
  end
  row:HookScript("OnHide", function()
    fill:setShown(false)
  end)
end

return Widgets
