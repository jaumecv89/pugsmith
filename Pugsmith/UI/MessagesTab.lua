-- The Messages tab: every text Pugsmith sends, with a preview filled in, and the ad's channels.
local _, ns = ...

local MessagesTab = {}
ns.MessagesTab = MessagesTab

local L = ns.L
local LEFT, RIGHT = 316, 740
local ROW = 24

local SECTIONS = {
  { "Finding people", "advert", "note", "scout", "ask", "invite", "full", "low", "grouped" },
  { "Answers", "need", "sr", "hr", "loot", "time" },
  { "In the raid", "rules", "srpost", "remind", "rollsr", "rollopen", "rollfree", "award" },
}
local rows = {}
for _, section in ipairs(SECTIONS) do
  rows[#rows + 1] = { header = section[1] }
  for index = 2, #section do
    rows[#rows + 1] = { kind = section[index] }
  end
end

local variableChips = {}

local selected = "advert"
local kinds, title, when, editor, preview, size, restore
local channelCard, channelChips, channelEmpty, channelHelp = nil, {}, nil, nil
local languageChips = {}

local function c()
  return ns.Theme.colors
end

-- What the variables look like while there is no real player or item to fill them.
local function sample()
  local words = ns.Templates.WORDS[PugsmithDB.settings.chatLanguage]
  return {
    missing = words.spec .. words["and"] .. words.score,
    role = words.HEALER[1],
    item = "[Ring of Binding]",
    players = "Brasa, Lucerna",
    player = "Brasa",
  }
end

local function paintPreview(text)
  local filled = ns.Templates.fill(text, ns.Recruiter.values(sample()))
  preview:SetText(filled)
  local pieces = #ns.Templates.split(filled)
  size:SetText(string.format(L["%d of %d characters"], #filled, ns.Templates.MAX_BYTES))
  size:SetTextColor(unpack(pieces > 1 and c().warn or c().dim))
end

local function save(text)
  local default = ns.Templates.DEFAULTS[PugsmithDB.settings.chatLanguage][selected]
  PugsmithDB.templates[selected] = text ~= "" and text ~= default and text or nil
  MessagesTab.refresh()
end

local function choose(kind)
  editor.box:ClearFocus()
  selected = kind
  MessagesTab.refresh()
end

local function buildKinds(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24, 0)
  card:SetSize(LEFT, 572)
  kinds = ns.Widgets.list(card, ROW, function(row)
    ns.Widgets.hoverRow(row)
    row.on = ns.Widgets.round(row, 6, c().zoneDim, "fill", "BACKGROUND", -3)
    row.header = ns.Widgets.label(row, 11, c().dim, "medium")
    row.header:SetPoint("BOTTOMLEFT", 12, 4)
    row.label = ns.Widgets.label(row, 13, c().ink, "medium")
    row.label:SetPoint("LEFT", 12, 0)
    row.edited = ns.Widgets.label(row, 11, c().dim)
    row.edited:SetPoint("RIGHT", -10, 0)
    row.edited:SetText(L["edited"])
    row:SetScript("OnClick", function()
      choose(row.kind)
    end)
  end, function(row, item)
    local kind = item.kind
    row.kind = kind
    row:EnableMouse(kind ~= nil)
    row.header:SetText(item.header and L[item.header] or "")
    row.label:SetShown(kind ~= nil)
    if not kind then
      row.on:setShown(false)
      row.edited:Hide()
      return
    end
    row.on:setColor(c().zoneDim)
    row.on:setShown(kind == selected)
    row.label:SetText((ns.Words.message(kind)))
    row.label:SetTextColor(unpack(kind == selected and c().zoneBright or c().mute))
    row.edited:SetShown(PugsmithDB.templates[kind] ~= nil)
  end)
  kinds:SetPoint("TOPLEFT", 6, -6)
  kinds:SetSize(LEFT - 12, 562)
end

local function buildEditor(parent)
  local card = ns.Widgets.card(parent)
  card:SetPoint("TOPLEFT", 24 + LEFT + 16, 0)
  card:SetSize(RIGHT, 390)
  title = ns.Widgets.label(card, 18, c().ink, "display")
  title:SetPoint("TOPLEFT", 18, -18)
  when = ns.Widgets.label(card, 13, c().mute)
  when:SetPoint("TOPLEFT", 18, -44)
  when:SetWidth(RIGHT - 36)
  editor = ns.Widgets.input(card, RIGHT - 36, {
    height = 84,
    multiline = true,
    max = 400,
    onChange = save,
    onType = paintPreview,
  })
  editor:SetPoint("TOPLEFT", 18, -74)

  for _, variable in ipairs(ns.Templates.VARIABLES) do
    local chip = ns.Widgets.chip(card, "%" .. variable .. "%", function()
      editor.box:SetFocus()
      editor.box:Insert("%" .. variable .. "%")
      paintPreview(editor:text())
    end)
    variableChips[variable] = chip
  end

  local heading = ns.Widgets.heading(card, L["What they read"])
  heading:SetPoint("TOPLEFT", 18, -250)
  size = ns.Widgets.label(card, 11, c().dim, "medium")
  size:SetPoint("TOPRIGHT", -18, -250)
  local bubble = CreateFrame("Frame", nil, card)
  bubble:SetPoint("TOPLEFT", 18, -270)
  bubble:SetSize(RIGHT - 36, 62)
  ns.Widgets.round(bubble, 9, c().surface)
  preview = ns.Widgets.label(bubble, 14, c().ink)
  preview:SetPoint("TOPLEFT", 14, -12)
  preview:SetWidth(RIGHT - 64)
  preview:SetWordWrap(true)
  preview:SetSpacing(4)
  restore = ns.Widgets.button(card, L["Back to the original"], "quiet", function()
    editor.box:ClearFocus()
    PugsmithDB.templates[selected] = nil
    MessagesTab.refresh()
  end)
  restore:SetPoint("BOTTOMRIGHT", -18, 16)
  local label = ns.Widgets.heading(card, L["Language of the messages"])
  label:SetPoint("BOTTOMLEFT", 18, 24)
  local previous = label
  for _, language in ipairs({ { "en", "English" }, { "es", "Español" } }) do
    local chip = ns.Widgets.chip(card, language[2], function()
      PugsmithDB.settings.chatLanguage = language[1]
      MessagesTab.refresh()
    end)
    chip:SetPoint("LEFT", previous, "RIGHT", previous == label and 12 or 6, 0)
    languageChips[language[1]] = chip
    previous = chip
  end
end

local function buildChannels(parent)
  channelCard = ns.Widgets.card(parent)
  channelCard:SetPoint("TOPLEFT", 24 + LEFT + 16, -406)
  channelCard:SetSize(RIGHT, 166)
  local heading = ns.Widgets.label(channelCard, 15, c().ink, "display")
  heading:SetPoint("TOPLEFT", 18, -16)
  heading:SetText(L["Where the ad goes"])
  channelHelp = ns.Widgets.label(channelCard, 13, c().mute)
  channelHelp:SetPoint("TOPLEFT", 18, -40)
  channelHelp:SetWidth(RIGHT - 36)
  channelEmpty = ns.Widgets.label(channelCard, 13, c().dim)
  channelEmpty:SetPoint("TOPLEFT", 18, -74)
  channelEmpty:SetText(L["You are not in any channel."])
end

-- Only the variables this message fills in.
local function paintVariables()
  local usable = ns.Templates.usable(selected)
  local x, y = 18, -170
  for _, variable in ipairs(ns.Templates.VARIABLES) do
    local chip = variableChips[variable]
    chip:SetShown(usable[variable])
    if usable[variable] then
      if x + chip:GetWidth() > RIGHT - 18 then
        x, y = 18, y - 34
      end
      chip:ClearAllPoints()
      chip:SetPoint("TOPLEFT", x, y)
      x = x + chip:GetWidth() + 6
    end
  end
end

local function paintChannels()
  local channels = ns.Chat.channels()
  local x, y = 18, -72
  for index = 1, math.max(#channels, #channelChips) do
    local channel, chip = channels[index], channelChips[index]
    if channel and not chip then
      chip = ns.Widgets.chip(channelCard, "", function()
        local name = channelChips[index].channel
        PugsmithDB.channels[name] = not PugsmithDB.channels[name] or nil
        MessagesTab.refresh()
        ns.Events.send("AD")
      end)
      channelChips[index] = chip
    end
    chip:SetShown(channel ~= nil)
    if channel then
      chip.channel = channel.name
      chip:setText(channel.id .. ". " .. (channel.label or channel.name))
      chip:setOn(PugsmithDB.channels[channel.name] == true)
      if x + chip:GetWidth() > RIGHT - 18 then
        x, y = 18, y - 34
      end
      chip:ClearAllPoints()
      chip:SetPoint("TOPLEFT", x, y)
      x = x + chip:GetWidth() + 6
    end
  end
  channelEmpty:SetShown(#channels == 0)
  local none = #channels > 0 and #ns.Recruiter.adChannels() == 0
  channelHelp:SetText(
    none and L["Choose at least one channel: the ad has nowhere to go yet."]
      or L["The game only lets you post with a click or a key: use Post ad or its key binding."]
  )
  channelHelp:SetTextColor(unpack(none and c().warn or c().mute))
end

function MessagesTab.build(parent)
  buildKinds(parent)
  buildEditor(parent)
  buildChannels(parent)
end

function MessagesTab.refresh()
  kinds:setItems(rows)
  paintVariables()
  local name, moment = ns.Words.message(selected)
  title:SetText(name)
  when:SetText(moment)
  if not editor.box:HasFocus() then
    editor:setText(ns.Recruiter.template(selected))
    paintPreview(ns.Recruiter.template(selected))
  end
  restore:SetShown(PugsmithDB.templates[selected] ~= nil)
  for language, chip in pairs(languageChips) do
    chip:setOn(language == PugsmithDB.settings.chatLanguage)
  end
  paintChannels()
end

ns.MainWindow.registerTab("messages", MessagesTab)

return MessagesTab
