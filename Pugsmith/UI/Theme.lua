-- Colours, fonts and artwork: dark glass over the game, white hairlines, Bricolage Grotesque
-- titles, Geist text, a white primary button, and one accent colour that comes from the raid.
local _, ns = ...

local Theme = {}
ns.Theme = Theme

local function hex(value, alpha)
  local r = tonumber(value:sub(1, 2), 16) / 255
  local g = tonumber(value:sub(3, 4), 16) / 255
  local b = tonumber(value:sub(5, 6), 16) / 255
  return { r, g, b, alpha or 1 }
end

Theme.hex = hex

---The artwork of the planned raid: kind "Main" (window banner), "Card" (raid picker), "Roll".
---@param kind string
---@param raidId string|nil default: the plan's raid
---@return string
function Theme.art(kind, raidId)
  local id = raidId or (PugsmithDB and PugsmithDB.plan.raid)
  return ns.Raids.get(id).art .. kind
end

-- The three zone colours are the planned raid's: Theme.setZone writes them.
Theme.colors = {
  bg = hex("07080a"),
  -- Nearly opaque: names and nameplates behind the window must not show through.
  glass = hex("101318", 0.985),
  card = hex("0b0d11", 0.72),
  panel = hex("0f1114"),
  panel2 = hex("171a1f"),
  line = { 1, 1, 1, 0.08 },
  lineStrong = { 1, 1, 1, 0.14 },
  -- The outline of what can be pressed or written in, and the same under the mouse.
  control = { 1, 1, 1, 0.13 },
  controlHover = { 1, 1, 1, 0.3 },
  surface = { 1, 1, 1, 0.04 },
  hover = { 1, 1, 1, 0.12 },
  bubble = { 1, 1, 1, 0.07 },
  ink = hex("eef1f5"),
  -- White buttons go a little grey under the mouse: whiter could not be seen.
  inkHover = hex("c9d0da"),
  -- Both read at 4.5:1 or more on a card; over the artwork only ink and mute do.
  mute = hex("a6adb7"),
  dim = hex("8b939e"),
  onInk = hex("0b0d10"),
  zone = hex("f6a58f"),
  zoneBright = hex("fac7b8"),
  zoneDim = hex("f6a58f", 0.14),
  good = hex("7fd49a"),
  goodDim = hex("7fd49a", 0.12),
  bad = hex("f08a7a"),
  warn = hex("f2c46d"),
  warnDim = hex("f2c46d", 0.1),
  warnLine = hex("f2c46d", 0.3),
  warnSoft = hex("f2c46d", 0.4),
  raisedRow = { 1, 1, 1, 0.06 },
  barRest = { 1, 1, 1, 0.26 },
  barMuted = { 1, 1, 1, 0.12 },
  TANK = hex("8fb8f0"),
  HEALER = hex("7fd49a"),
  DAMAGER = hex("f08a7a"),
  MELEE = hex("f08a7a"),
  RANGED = hex("bda5f5"),
}

---Takes the accent from a raid. The colour tables keep their identity, so whoever holds one sees
---the change on the next paint.
---@param accent string hex
function Theme.setZone(accent)
  local base = hex(accent)
  local c = Theme.colors
  for index = 1, 3 do
    c.zone[index] = base[index]
    c.zoneDim[index] = base[index]
    c.zoneBright[index] = base[index] + (1 - base[index]) * 0.45
  end
end

local MEDIA = "Interface\\AddOns\\Pugsmith\\Media\\"
Theme.media = MEDIA

Theme.fonts = {
  display = MEDIA .. "Fonts\\BricolageGrotesque-SemiBold.ttf",
  text = MEDIA .. "Fonts\\Geist-Regular.ttf",
  medium = MEDIA .. "Fonts\\Geist-Medium.ttf",
  strong = MEDIA .. "Fonts\\Geist-SemiBold.ttf",
  fallback = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",
}

local KINDS = {
  [true] = "display",
  display = "display",
  title = "display",
  number = "display",
  medium = "medium",
  strong = "strong",
}

---Fills a texture with a theme colour.
---@param texture table
---@param color table
function Theme.paint(texture, color)
  texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

-- Every font string drawn, to draw them again.
local drawn = setmetatable({}, { __mode = "k" })

local function redraw()
  for fontString in pairs(drawn) do
    local text = fontString:GetText()
    if ns.Group.readable(text) and text ~= "" then
      fontString:SetText("")
      fontString:SetText(text)
    end
  end
end

---Writes every text again a moment after a window appears: on a font's first use the client can
---leave whole texts blank, with the right width, until something sets them again.
function Theme.settle()
  C_Timer.After(0.1, redraw)
  C_Timer.After(0.6, redraw)
end

---Sets font, size and colour of a font string. `kind`: "display" (Bricolage Grotesque),
---"strong" / "medium" (Geist SemiBold / Medium), nil (Geist Regular).
---@param fontString table
---@param size number
---@param color table
---@param kind boolean|string|nil
function Theme.text(fontString, size, color, kind)
  local file = Theme.fonts[kind ~= nil and KINDS[kind] or "text"] or Theme.fonts.text
  fontString:SetFont(file, size, "")
  -- A font file the client cannot read leaves the string without a font: use the game's.
  if not fontString:GetFont() then
    fontString:SetFont(Theme.fonts.fallback, size, "")
  end
  -- Text fields come through here too; theirs belongs to the player.
  if fontString:GetObjectType() == "FontString" then
    drawn[fontString] = true
  end
  fontString:SetShadowOffset(0, 0)
  fontString:SetTextColor(color[1], color[2], color[3], color[4] or 1)
end

---A colour mixed with white, for text that must read on the dark glass (epic purple is too dark).
---@param r number
---@param g number
---@param b number
---@param amount number|nil 0..1, default 0.25
---@return number r
---@return number g
---@return number b
function Theme.lighten(r, g, b, amount)
  amount = amount or 0.3
  return r + (1 - r) * amount, g + (1 - g) * amount, b + (1 - b) * amount
end

---Colour as a |c escape for chat and font strings.
---@param color table { r, g, b }
---@return string
function Theme.escape(color)
  return string.format(
    "|cff%02x%02x%02x",
    math.floor(color[1] * 255 + 0.5),
    math.floor(color[2] * 255 + 0.5),
    math.floor(color[3] * 255 + 0.5)
  )
end

return Theme
