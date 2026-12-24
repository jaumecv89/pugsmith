-- The Settings tab: autopilot, ad, loot, window and the people never to invite.
local _, ns = ...

local SettingsTab = {}
ns.SettingsTab = SettingsTab

local L = ns.L
local COLUMN = 528
local toggles, steppers, languageChips = {}, {}, {}
local avoidList, avoidEmpty, reload

local function c()
  return ns.Theme.colors
end

local function settings()
  return PugsmithDB.settings
end

local function card(parent, title, x, y, height)
  local frame = ns.Widgets.card(parent)
  frame:SetPoint("TOPLEFT", x, y)
  frame:SetSize(COLUMN, height)
  local heading = ns.Widgets.label(frame, 15, c().ink, "display")
  heading:SetPoint("TOPLEFT", 18, -16)
  heading:SetText(title)
  return frame
end

local function toggle(parent, field, text, y, onChange, x)
  local control = ns.Widgets.toggle(parent, text, function()
    settings()[field] = not settings()[field]
    if onChange then
      onChange()
    end
    SettingsTab.refresh()
  end)
  control:SetPoint("TOPLEFT", x or 18, y)
  toggles[field] = control
end

local function stepper(parent, field, text, y, options)
  local label = ns.Widgets.label(parent, 13, c().mute, "medium")
  label:SetPoint("TOPLEFT", 18, y - 7)
  label:SetText(text)
  options.get = function()
    return settings()[field]
  end
  options.set = function(value)
    settings()[field] = value
    if options.onChange then
      options.onChange(value)
    end
  end
  options.width = 128
  local control = ns.Widgets.stepper(parent, options)
  control:SetPoint("TOPRIGHT", -18, y)
  steppers[#steppers + 1] = control
end

local function secondsText(value)
  return value .. " s"
end

local QUALITY = { [2] = "Uncommon", [3] = "Rare", [4] = "Epic", [5] = "Legendary" }

local function buildAvoid(parent)
  local frame = card(parent, L["Never invite"], 24 + COLUMN + 16, -252, 320)
  avoidEmpty = ns.Widgets.label(frame, 13, c().dim)
  avoidEmpty:SetPoint("TOPLEFT", 18, -48)
  avoidEmpty:SetWidth(COLUMN - 36)
  avoidEmpty:SetWordWrap(true)
  avoidEmpty:SetText(L["Nobody. Choose somebody in Recruit and press Never invite."])
  avoidList = ns.Widgets.list(frame, 34, function(row)
    row.name = ns.Widgets.label(row, 13, c().ink, "medium")
    row.name:SetPoint("LEFT", 12, 0)
    row.remove = ns.Widgets.button(row, L["Take off"], "quiet", function()
      PugsmithDB.avoid[row.key] = nil
      SettingsTab.refresh()
    end)
    row.remove:SetPoint("RIGHT", -4, 0)
    ns.Widgets.hoverRow(row, { row.remove })
  end, function(row, entry)
    row.key = entry.key
    row.name:SetText(entry.name)
  end)
  avoidList:SetPoint("TOPLEFT", 6, -46)
  avoidList:SetSize(COLUMN - 12, 266)
end

function SettingsTab.build(parent)
  local pilot = card(parent, L["Autopilot"], 24, 0, 236)
  toggle(pilot, "tellFull", L["Tell people when there is no room or their GS is low"], -52)
  toggle(pilot, "fillFromWaitlist", L["When a place opens, take the next on the waiting list"], -82)
  toggle(pilot, "toasts", L["Show a notice when somebody is ready to invite"], -112)
  toggle(pilot, "adSound", L["Sound when the ad can be posted again"], -142)
  stepper(pilot, "adCooldown", L["Time between ads"], -180, {
    min = 30,
    max = 600,
    step = 30,
    format = secondsText,
  })

  local loot = card(parent, L["Loot"], 24, -252, 210)
  toggle(loot, "tooltips", L["Show who reserved an item in its tooltip"], -52)
  stepper(loot, "rollSeconds", L["Time to roll"], -86, {
    min = 5,
    max = 60,
    step = 5,
    format = secondsText,
  })
  stepper(loot, "linkMinutes", L["Time between soft reserve links"], -158, {
    min = 2,
    max = 30,
    step = 1,
    format = function(value)
      return value .. " min"
    end,
  })
  stepper(loot, "minQuality", L["Drops added from"], -122, {
    min = 2,
    max = 5,
    step = 1,
    format = function(value)
      return L[QUALITY[value]]
    end,
  })

  local look = card(parent, L["Window"], 24 + COLUMN + 16, 0, 236)
  local minimap = ns.Widgets.toggle(look, L["Minimap button"], function()
    ns.MinimapButton.setShown(PugsmithDB.minimap.hide)
    SettingsTab.refresh()
  end)
  minimap:SetPoint("TOPLEFT", 18, -52)
  toggles.minimap = minimap
  toggle(look, "sounds", L["Sounds"], -82)
  toggle(look, "finderCard", L["Card in the Group Finder"], -52, ns.FinderCard.refresh, 262)
  stepper(look, "scale", L["Size of the window"], -116, {
    min = 0.6,
    max = 1.4,
    step = 0.05,
    format = function(value)
      return math.floor(value * 100 + 0.5) .. "%"
    end,
    onChange = ns.MainWindow.setScale,
  })
  local label = ns.Widgets.label(look, 13, c().mute, "medium")
  label:SetPoint("TOPLEFT", 18, -165)
  label:SetText(L["Language"])
  local x = 110
  for _, language in ipairs({
    { "auto", L["Same as the game"] },
    { "en", "English" },
    { "es", "Español" },
  }) do
    local chip = ns.Widgets.chip(look, language[2], function()
      settings().language = language[1]
      SettingsTab.refresh()
    end)
    chip:SetPoint("TOPLEFT", x, -158)
    x = x + chip:GetWidth() + 6
    languageChips[language[1]] = chip
  end
  reload = ns.Widgets.button(look, L["Reload to change the language"], "primary", ReloadUI)
  reload:SetPoint("BOTTOMRIGHT", -18, 12)

  buildAvoid(parent)

  local test = card(parent, L["Test mode"], 24, -478, 94)
  local help = ns.Widgets.label(test, 13, c().mute)
  help:SetPoint("TOPLEFT", 18, -40)
  -- Beside the button, whose text is longest in Spanish.
  help:SetWidth(COLUMN - 36 - 200)
  help:SetWordWrap(true)
  help:SetSpacing(3)
  help:SetText(L["A made-up raid with whispers, reserves and drops. Nothing is sent."])
  SettingsTab.test = ns.Widgets.button(test, "", "ghost", function()
    ns.Simulator.toggle()
  end)
  SettingsTab.test:SetPoint("RIGHT", -18, 0)
end

function SettingsTab.refresh()
  for field, control in pairs(toggles) do
    if field == "minimap" then
      control:setOn(not PugsmithDB.minimap.hide)
    else
      control:setOn(settings()[field])
    end
  end
  for _, control in ipairs(steppers) do
    control:refresh()
  end
  for language, chip in pairs(languageChips) do
    chip:setOn(language == settings().language)
  end
  reload:SetShown(ns.Locale.resolve(settings().language) ~= ns.Locale.current)
  SettingsTab.test:setText(ns.Simulator.active and L["Leave test mode"] or L["Try it"])
  local avoided = {}
  for key, entry in pairs(PugsmithDB.avoid) do
    avoided[#avoided + 1] = { key = key, name = entry.name or key }
  end
  table.sort(avoided, function(a, b)
    return a.key < b.key
  end)
  avoidList:setItems(avoided)
  avoidEmpty:SetShown(#avoided == 0)
end

ns.MainWindow.registerTab("settings", SettingsTab)

return SettingsTab
