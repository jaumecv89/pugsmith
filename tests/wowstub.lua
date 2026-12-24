-- The WoW client as far as Pugsmith needs it, for busted and for the preview (scripts/preview.mjs).
-- Frames remember where they are anchored and what they show, so a window can be drawn from them.
-- An unknown method is an error: a typo must not pass.
-- busted gives each spec file its own globals: specs read and write WoW globals through _G.

local stub = { count = 0 }

function stub.reset()
  stub.locale = "enUS"
  stub.time = 1000 -- GetTime()
  stub.now = 1797000000 -- time()
  stub.version = "@project-version@"
  stub.frames = {}
  stub.printed = {}
  stub.secret = {}
  stub.lockdown = false
  stub.chatLocked = false
  stub.player = { name = "Tester", class = "WARRIOR" }
  stub.timers = {}
  stub.chat = {}
  stub.invited = {}
  stub.items = {}
  stub.channels = {}
  stub.moves = {}
  stub.group = { raid = false, lead = true, members = {} }
  stub.finder = { searches = {}, results = {}, listed = false }
  _G.PugsmithDB, _G.PugsmithCharDB = nil, nil
  _G.SlashCmdList = {}
end

function stub.fire(event, ...)
  for _, frame in ipairs(stub.frames) do
    local handler = frame.scripts.OnEvent
    if frame.events[event] and handler then
      handler(frame, event, ...)
    end
  end
end

---Advances both clocks in steps of at most a second, runs due timers and OnUpdate.
function stub.tick(seconds)
  while seconds > 0 do
    local step = math.min(1, seconds)
    seconds = seconds - step
    stub.time, stub.now = stub.time + step, stub.now + step
    local index = 1
    while index <= #stub.timers do
      local timer = stub.timers[index]
      if timer.due <= stub.time and not timer.cancelled then
        timer.due = timer.due + timer.interval
        if timer.once then
          timer.cancelled = true
        end
        timer.fn(timer)
      end
      index = index + 1
    end
    for _, frame in ipairs(stub.frames) do
      local handler = frame.scripts.OnUpdate
      if handler and frame:IsVisible() then
        handler(frame, step)
      end
    end
  end
end

---A stand-in for a secret value.
function stub.makeSecret()
  local box = setmetatable({}, {
    __tostring = function()
      return "secret"
    end,
  })
  stub.secret[box] = true
  return box
end

---Text width in pixels; the preview replaces it with the fonts' real advances.
function stub.measure(text, _, size)
  return #text * size * 0.5
end

local methods = {}
stub.methods = methods

-- Known methods with nothing to do here.
for _, name in ipairs({
  "EnableMouse",
  "EnableMouseWheel",
  "RegisterForClicks",
  "RegisterForDrag",
  "SetAutoFocus",
  "SetBlendMode",
  "SetClampedToScreen",
  "SetCursorPosition",
  "SetDuration",
  "SetFromAlpha",
  "SetToAlpha",
  "SetHighlightTexture",
  "SetMaxLetters",
  "SetMovable",
  "SetShadowOffset",
  "SetSnapToPixelGrid",
  "SetTexelSnappingBias",
  "SetToplevel",
  "HighlightText",
  "Play",
  "StartMoving",
  "StopMovingOrSizing",
  "SetOwner",
  "SetHyperlink",
  "SetItemByID",
  "AddLine",
}) do
  methods[name] = function() end
end

local LEVELS = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5 }
stub.STRATA = LEVELS

local function newObject(kind, parent)
  stub.count = stub.count + 1
  local object = {
    kind = kind,
    parent = parent,
    events = {},
    scripts = {},
    points = {},
    children = {},
    regions = {},
    shown = true,
    alpha = 1,
    order = stub.count,
  }
  return setmetatable(object, {
    __index = function(_, key)
      local method = methods[key]
      if not method and type(key) == "string" and key:find("^%u") then
        error("unknown method " .. kind .. ":" .. key, 2)
      end
      return method
    end,
  })
end

function methods:RegisterEvent(event)
  self.events[event] = true
end
function methods:RegisterUnitEvent(event)
  self.events[event] = true
end
function methods:SetScript(name, fn)
  self.scripts[name] = fn
end
function methods:GetScript(name)
  return self.scripts[name]
end
function methods:HookScript(name, fn)
  local old = self.scripts[name]
  self.scripts[name] = old and function(...)
    old(...)
    fn(...)
  end or fn
end
---Presses a button as the player would.
function methods:Click()
  if rawget(self, "disabled") then
    return
  end
  self.scripts.OnClick(self, "LeftButton")
end
function methods:SetEnabled(enabled)
  self.disabled = not enabled
end
function methods:SetShown(shown)
  shown = shown and true or false
  if self.shown == shown then
    return
  end
  self.shown = shown
  local script = self.scripts[shown and "OnShow" or "OnHide"]
  if script then
    script(self)
  end
end
function methods:Show()
  self:SetShown(true)
end
function methods:Hide()
  self:SetShown(false)
end
function methods:IsShown()
  return self.shown
end
function methods:IsVisible()
  return self.shown and (self.parent == nil or self.parent:IsVisible())
end
function methods:SetAlpha(alpha)
  self.alpha = alpha
end
function methods:GetAlpha()
  return self.alpha
end
function methods:SetScale(scale)
  self.scale = scale
end
function methods:GetEffectiveScale()
  local own = rawget(self, "scale") or 1
  return self.parent and own * self.parent:GetEffectiveScale() or own
end
function methods:SetFrameStrata(strata)
  self.strata = LEVELS[strata]
end
function methods:SetClipsChildren(clips)
  self.clips = clips
end
function methods:SetFrameLevel(level)
  self.level = level
end

local POINTS = {
  TOPLEFT = { 0, 1 },
  TOP = { 0.5, 1 },
  TOPRIGHT = { 1, 1 },
  LEFT = { 0, 0.5 },
  CENTER = { 0.5, 0.5 },
  RIGHT = { 1, 0.5 },
  BOTTOMLEFT = { 0, 0 },
  BOTTOM = { 0.5, 0 },
  BOTTOMRIGHT = { 1, 0 },
}

function methods:SetPoint(point, relative, relativePoint, x, y)
  assert(POINTS[point], "bad point " .. tostring(point))
  if type(relative) == "number" then
    relative, relativePoint, x, y = nil, nil, relative, relativePoint
  elseif type(relativePoint) == "number" then
    relativePoint, x, y = nil, relativePoint, x
  end
  self.points[point] = {
    relative = relative or self.parent,
    to = relativePoint or point,
    x = x or 0,
    y = y or 0,
  }
end
function methods:ClearAllPoints()
  self.points = {}
end
function methods:SetAllPoints(relative)
  self.points = {}
  self:SetPoint("TOPLEFT", relative or self.parent, "TOPLEFT", 0, 0)
  self:SetPoint("BOTTOMRIGHT", relative or self.parent, "BOTTOMRIGHT", 0, 0)
end
function methods:GetPoint()
  return "CENTER", nil, "CENTER", 0, 0
end
function methods:SetWidth(width)
  assert(type(width) == "number", "width")
  self.width = width
end
function methods:SetHeight(height)
  assert(type(height) == "number", "height")
  self.height = height
end
function methods:SetSize(width, height)
  self:SetWidth(width)
  self:SetHeight(height or width)
end

---Screen rectangle: left, bottom, right, top.
function stub.rect(object, depth)
  depth = (depth or 0) + 1
  assert(depth < 60, "anchor loop")
  if object == _G.UIParent then
    return 0, 0, stub.screenWidth or 1920, stub.screenHeight or 1080
  end
  local scale = object:GetEffectiveScale()
  local xs, ys = {}, {}
  for point, anchor in pairs(object.points) do
    local left, bottom, right, top = stub.rect(anchor.relative or _G.UIParent, depth)
    local at, own = POINTS[anchor.to], POINTS[point]
    xs[own[1]] = left + (right - left) * at[1] + anchor.x * scale
    ys[own[2]] = bottom + (top - bottom) * at[2] + anchor.y * scale
  end
  local function solve(spots, size)
    if spots[0] and spots[1] then
      return spots[0], spots[1]
    end
    if spots[0] then
      return spots[0], spots[0] + size
    elseif spots[1] then
      return spots[1] - size, spots[1]
    end
    local center = spots[0.5] or 0
    return center - size / 2, center + size / 2
  end
  local width, height = rawget(object, "width"), rawget(object, "height")
  if object.kind == "FontString" then
    if not width or width == 0 then
      width = object:GetStringWidth()
    end
    height = height or object:GetStringHeight()
  end
  local left, right = solve(xs, (width or 0) * scale)
  local bottom, top = solve(ys, (height or 0) * scale)
  return left, bottom, right, top
end

function methods:GetWidth()
  local left, _, right = stub.rect(self)
  return (right - left) / self:GetEffectiveScale()
end
function methods:GetHeight()
  local _, bottom, _, top = stub.rect(self)
  return (top - bottom) / self:GetEffectiveScale()
end
function methods:GetCenter()
  local left, bottom, right, top = stub.rect(self)
  return (left + right) / 2, (bottom + top) / 2
end

local function region(self, kind, layer, sublevel)
  local object = newObject(kind, self)
  object.layer, object.sublevel = layer or "ARTWORK", sublevel or 0
  self.regions[#self.regions + 1] = object
  return object
end
function methods:CreateTexture(_, layer, _, sublevel)
  return region(self, "Texture", layer, sublevel)
end
function methods:CreateFontString(_, layer)
  return region(self, "FontString", layer)
end
function methods:CreateMaskTexture()
  return newObject("MaskTexture", self)
end
function methods:AddMaskTexture()
  self.masked = true
end
function methods:CreateAnimationGroup()
  return newObject("AnimationGroup")
end
function methods:CreateAnimation()
  return newObject("Animation")
end

function methods:SetTexture(file)
  self.file, self.color = file, nil
end
function methods:SetColorTexture(r, g, b, a)
  self.color, self.file = { r, g, b, a or 1 }, nil
end
function methods:SetVertexColor(r, g, b, a)
  self.tint = { r, g, b, a or 1 }
end
function methods:SetTexCoord(left, right, top, bottom)
  self.coords = { left, right, top, bottom }
end
function methods:SetRotation(radians)
  self.rotation = radians
end

-- A FontString without a font refuses text, as in the client.
function methods:SetFont(file, size)
  self.font, self.size = file, size
  return true
end
function methods:GetFont()
  return rawget(self, "font"), rawget(self, "size")
end
function methods:SetTextColor(r, g, b, a)
  self.textColor = { r, g, b, a or 1 }
end
function methods:SetText(text)
  if self.kind == "FontString" then
    assert(rawget(self, "font"), "FontString:SetText(): Font not set")
  end
  assert(self.kind ~= "GameTooltip" or type(text) == "string", "bad argument #1 to 'SetText'")
  self.text = text ~= nil and tostring(text) or ""
  if self.kind == "EditBox" and self.scripts.OnTextChanged then
    self.scripts.OnTextChanged(self, false)
  end
end
function methods:GetObjectType()
  return self.kind
end

function methods:GetText()
  return rawget(self, "text")
end
local function visibleText(text)
  return (
    text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("||", "|")
  )
end
stub.visibleText = visibleText
function methods:GetStringWidth()
  local text = visibleText(rawget(self, "text") or "")
  local width = stub.measure(text, rawget(self, "font"), rawget(self, "size") or 12)
  local limit = rawget(self, "width")
  return limit and limit > 0 and math.min(limit, width) or width
end
function methods:GetStringHeight()
  local size = rawget(self, "size") or 12
  local text, limit = visibleText(rawget(self, "text") or ""), rawget(self, "width") or 0
  local lines, used = 1, 0
  if limit > 0 and rawget(self, "wrap") ~= false then
    for word in text:gmatch("%S+%s*") do
      local width = stub.measure(word, rawget(self, "font"), size)
      if used > 0 and used + width > limit then
        lines, used = lines + 1, 0
      end
      used = used + width
    end
  end
  return lines * size * 1.2 + (lines - 1) * (rawget(self, "spacing") or 0)
end
function methods:SetMotionScriptsWhileDisabled() end
function methods:SetHitRectInsets() end
function methods:IsTruncated()
  return true
end
function methods:EnableKeyboard(on)
  self.keyboard = on
end
function methods:SetPropagateKeyboardInput(on)
  self.propagates = on
end
function methods:IsMouseOver()
  return false
end
function methods:SetJustifyH(value)
  self.justify = value
end
function methods:SetWordWrap(wrap)
  self.wrap = wrap
end
function methods:SetSpacing(spacing)
  self.spacing = spacing
end

function methods:SetMultiLine(on)
  self.multiline = on
end
function methods:SetFocus()
  if not rawget(self, "focus") then
    self.focus = true
    if self.scripts.OnEditFocusGained then
      self.scripts.OnEditFocusGained(self)
    end
  end
end
function methods:ClearFocus()
  if rawget(self, "focus") then
    self.focus = false
    if self.scripts.OnEditFocusLost then
      self.scripts.OnEditFocusLost(self)
    end
  end
end
function methods:HasFocus()
  return rawget(self, "focus") == true
end
function methods:Insert(text)
  self:SetText((rawget(self, "text") or "") .. text)
end
---Types a text and leaves the field.
function stub.type(box, text)
  box:SetFocus()
  box:SetText(text)
  box:ClearFocus()
end

-- The side tabs of the game's Group Finder.
local function sideTab(frame)
  frame.Icon = frame:CreateTexture()
  frame.SetFillToInterior = function() end
  frame.SetChecked = function() end
  frame.SetCustomOnMouseUpHandler = function(self, handler)
    self.mouseUp = handler
  end
end

_G.HideUIPanel = function(frame)
  frame:Hide()
end
_G.CreateFrame = function(kind, name, parent, template)
  local frame = newObject(kind or "Frame", parent)
  if template == "LargeSideTabButtonTemplate" then
    sideTab(frame)
  end
  stub.frames[#stub.frames + 1] = frame
  if parent then
    parent.children[#parent.children + 1] = frame
  end
  if name then
    _G[name] = frame
  end
  return frame
end
_G.UIParent = newObject("Frame")
_G.Minimap = newObject("Frame")
_G.Minimap:SetSize(140, 140)
_G.GameTooltip = newObject("GameTooltip")
_G.UISpecialFrames = {}
_G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
_G.GetCursorPosition = function()
  return 0, 0
end
_G.hooksecurefunc = function(name, hook)
  local original = _G[name]
  _G[name] = function(...)
    original(...)
    hook(...)
  end
end
_G.HandleModifiedItemClick = function() end
_G.IsAltKeyDown = function()
  return stub.alt == true
end
_G.IsShiftKeyDown = function()
  return stub.shift == true
end

_G.GetLocale = function()
  return stub.locale
end
_G.GetTime = function()
  return stub.time
end
_G.time = function()
  return stub.now
end
_G.GetCurrentKeyBoardFocus = function() end
_G.InCombatLockdown = function()
  return stub.lockdown
end
_G.issecretvalue = function(value)
  return stub.secret[value] == true
end
_G.canaccessvalue = function(value)
  return value == nil or not stub.secret[value]
end
_G.strtrim = function(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
_G.wipe = function(t)
  for key in pairs(t) do
    t[key] = nil
  end
  return t
end
_G.print = function(...)
  stub.printed[#stub.printed + 1] = table.concat({ ... }, " ")
end
_G.ReloadUI = function() end
_G.C_AddOns = {
  GetAddOnMetadata = function()
    return stub.version
  end,
}

local function newTimer(interval, fn, once)
  stub.timers[#stub.timers + 1] =
    { interval = interval, fn = fn, due = stub.time + interval, once = once }
end
_G.C_Timer = {
  NewTicker = function(interval, fn)
    newTimer(interval, fn, false)
  end,
  After = function(seconds, fn)
    newTimer(seconds, fn, true)
  end,
}

_G.C_ChatInfo = {
  InChatMessagingLockdown = function()
    return stub.chatLocked
  end,
  SendChatMessage = function(text, channel, _, target)
    assert(#text <= 255, "chat message too long")
    stub.chat[#stub.chat + 1] = { text = text, channel = channel, target = target }
  end,
}
_G.GetChannelList = function()
  local list = {}
  for _, channel in ipairs(stub.channels) do
    list[#list + 1] = channel.id
    list[#list + 1] = channel.name
    list[#list + 1] = false
  end
  return unpack(list)
end
_G.C_PartyInfo = {
  InviteUnit = function(name)
    stub.invited[#stub.invited + 1] = name
  end,
  ConvertToRaid = function()
    stub.group.raid = true
  end,
}

-- "raid3" is the third member; "party2" the third too, after the player.
local function memberOf(unit)
  local index = tonumber(unit:match("%d+"))
  return stub.group.members[unit:find("^raid") and index or index + 1]
end

_G.UnitName = function(unit)
  if unit == "player" then
    return stub.player.name
  end
  local member = memberOf(unit)
  return member and member.name
end
_G.UnitClass = function(unit)
  if unit == "player" then
    return stub.player.class, stub.player.class
  end
  local member = memberOf(unit)
  return member and member.class, member and member.class
end
_G.UnitGroupRolesAssigned = function()
  return "NONE"
end
_G.UnitIsUnit = function(a, b)
  return _G.UnitName(a) == _G.UnitName(b)
end
_G.IsInRaid = function()
  return stub.group.raid
end
_G.IsInGroup = function()
  return #stub.group.members > 1
end
_G.GetNumGroupMembers = function()
  return #stub.group.members
end
_G.GetRaidRosterInfo = function(index)
  local member = stub.group.members[index]
  return member.name, 0, member.group, 60, member.class, member.class, "", true
end
_G.UnitIsGroupLeader = function()
  return stub.group.lead
end
_G.UnitIsGroupAssistant = function()
  return false
end
_G.SetRaidSubgroup = function(index, group)
  stub.moves[#stub.moves + 1] = { index = index, group = group }
  stub.group.members[index].group = group
end
_G.SwapRaidSubgroup = function(a, b)
  stub.moves[#stub.moves + 1] = { index = a, with = b }
  local first, second = stub.group.members[a], stub.group.members[b]
  first.group, second.group = second.group, first.group
end

_G.C_Item = {
  GetItemInfo = function(id)
    local item = stub.items[id]
    if item then
      return item.name,
        item.link,
        item.quality,
        0,
        0,
        "Armor",
        "Plate",
        1,
        "INVTYPE_FEET",
        item.icon
    end
  end,
  RequestLoadItemDataByID = function() end,
  GetItemIconByID = function()
    return 134400
  end,
  GetItemQualityColor = function()
    return 0.64, 0.21, 0.93
  end,
}
-- Base64 and zlib are the client's; the stub only undoes stub.pack.
_G.Enum = {
  CompressionMethod = { Zlib = 1 },
  LFGEntryGeneralPlaystyle = { Learning = 1, FunRelaxed = 2, FunSerious = 3, Expert = 4 },
}
_G.C_EncodingUtil = {
  DecodeBase64 = function(text)
    return text:match("^packed(.+)$") and text
  end,
  DecompressString = function()
    return stub.packed
  end,
}

_G.C_LFGList = {
  GetAvailableCategories = function()
    return { 2, 114 }
  end,
  GetAvailableActivities = function(category)
    return category == 114 and { 900, 901 } or { 800 }
  end,
  GetActivityInfoTable = function(id)
    return {
      fullName = ({ [800] = "Wailing Caverns", [900] = "Hyjal Summit" })[id] or "Onyxia's Lair",
    }
  end,
  GetAvailableLanguageSearchFilter = function()
    return { "enUS", "deDE" }
  end,
  Search = function(category, _, _, languages, _, _, activities)
    table.insert(
      stub.finder.searches,
      { category = category, languages = languages, activities = activities }
    )
  end,
  GetFilteredSearchResults = function()
    local ids = {}
    for index in ipairs(stub.finder.results) do
      ids[index] = index
    end
    return #ids, ids
  end,
  GetSearchResultInfo = function(id)
    return stub.finder.results[id]
  end,
  GetSearchResultPlayerInfo = function(id)
    return stub.finder.results[id].player
  end,
  HasActiveEntryInfo = function()
    return stub.finder.listed
  end,
  CreateListing = function(listing)
    stub.finder.listed, stub.finder.listing = true, listing
  end,
  UpdateListing = function(listing)
    stub.finder.listing = listing
  end,
  GetActiveEntryInfo = function()
    local listing = stub.finder.listing
    return {
      activityIDs = listing.activityIDs,
      generalPlaystyle = listing.generalPlaystyle,
      comment = stub.finder.note or "",
      voiceMode = 1,
      newPlayerFriendly = true,
    }
  end,
  RemoveListing = function()
    stub.finder.listed = false
  end,
}

_G.date = os.date
_G.LOCALIZED_CLASS_NAMES_MALE = {
  WARRIOR = "Warrior",
  PALADIN = "Paladin",
  HUNTER = "Hunter",
  ROGUE = "Rogue",
  PRIEST = "Priest",
  SHAMAN = "Shaman",
  MAGE = "Mage",
  WARLOCK = "Warlock",
  DRUID = "Druid",
}
_G.RAID_CLASS_COLORS = {
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
  PALADIN = { r = 0.96, g = 0.55, b = 0.73 },
  HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
  ROGUE = { r = 1, g = 0.96, b = 0.41 },
  PRIEST = { r = 1, g = 1, b = 1 },
  SHAMAN = { r = 0, g = 0.44, b = 0.87 },
  MAGE = { r = 0.25, g = 0.78, b = 0.92 },
  WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
  DRUID = { r = 1, g = 0.49, b = 0.04 },
}
_G.RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
_G.ERR_ALREADY_IN_GROUP_S = "%s is already in a group."
_G.ERR_DECLINE_GROUP_S = "%s declines your group invitation."

stub.reset()
_G.wowstub = stub
return stub
