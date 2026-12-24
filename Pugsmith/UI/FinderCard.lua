-- A card beside the game's own Group Finder window: the note to type there, the playstyle and the
-- button that lists the raid. The game lets no addon write the note, nor anybody paste it.
local _, ns = ...

local FinderCard = {}
ns.FinderCard = FinderCard

local WIDTH, PAD = 300, 16
local TEXT = WIDTH - 2 * PAD - 24
local GAP = 6

local STYLES = { "Learning", "FunRelaxed", "FunSerious", "Expert" }

local L = ns.L
local card, raid, bubble, note, styleHeading, list, update, status
local chips = {}

local function c()
  return ns.Theme.colors
end

local function report(problem)
  if problem then
    print(string.format(L["%s: the game did not take the listing. Use its own window."], ns.BRAND))
  end
end

---Lists the raid or takes the listing down, and says so when the game refuses. From a click only.
function FinderCard.toggleListing()
  report(ns.Finder.toggleListing())
end

-- What is published now: the game's own window does not show a listing's playstyle.
local function statusText(listing)
  local style = ns.Words.style(listing.style) or L["unknown"]
  local text = string.format(L["Listed now: %s"], style)
  if listing.note == "" then
    local warn = ns.Theme.escape(c().warn)
    return text
      .. "\n"
      .. warn
      .. L["It has no note. Type it in the game's window and press Update."]
      .. "|r"
  elseif listing.note then
    return text .. "\n" .. ns.Theme.escape(c().mute) .. listing.note .. "|r"
  end
  return text
end

local function build(tab)
  card = CreateFrame("Frame", "PugsmithFinderCard", tab)
  -- Its foot at the tab's, so it goes up beside the window however many tabs there are.
  card:SetPoint("BOTTOMLEFT", tab, "BOTTOMRIGHT", 12, 0)
  card:SetWidth(WIDTH)
  card:SetClampedToScreen(true)
  card:EnableMouse(true)
  ns.Widgets.surface(card, 12, c().glass, c().lineStrong)

  raid = ns.Widgets.label(card, 16, c().ink, "display")
  raid:SetPoint("TOPLEFT", PAD, -15)
  raid:SetWidth(WIDTH - 2 * PAD - 26)
  local close = ns.Widgets.closeButton(card, function()
    PugsmithDB.settings.finderCard = false
    FinderCard.refresh()
  end)
  close:SetPoint("TOPRIGHT", -8, -8)
  ns.Widgets.tip(close, L["Hide it. It comes back from Settings."])

  local heading = ns.Widgets.heading(card, L["1. Type this note in the game's window"])
  heading:SetPoint("TOPLEFT", PAD, -46)
  bubble = CreateFrame("Frame", nil, card)
  bubble:SetPoint("TOPLEFT", PAD, -66)
  bubble:SetWidth(WIDTH - 2 * PAD)
  ns.Widgets.round(bubble, 9, c().surface)
  note = ns.Widgets.label(bubble, 15, c().ink, "medium")
  note:SetPoint("TOPLEFT", 12, -11)
  note:SetWidth(TEXT)
  note:SetWordWrap(true)
  note:SetSpacing(4)
  ns.Widgets.tip(
    bubble,
    L["The game does not let addons write it, nor paste it. Change it in Messages."]
  )

  styleHeading = ns.Widgets.heading(card, L["2. Playstyle"])
  styleHeading:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", 0, -14)
  local width = (WIDTH - 2 * PAD - GAP) / 2
  for index, style in ipairs(STYLES) do
    local chip = ns.Widgets.chip(card, ns.Words.style(style), function()
      ns.Recruiter.setPlan("playstyle", style)
    end)
    chip:SetWidth(width)
    local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
    chip:SetPoint("TOPLEFT", styleHeading, "BOTTOMLEFT", column * (width + GAP), -8 - row * 34)
    chips[style] = chip
  end

  list = ns.Widgets.button(card, "", "primary", FinderCard.toggleListing)
  update = ns.Widgets.button(card, L["Update"], "primary", function()
    report(ns.Finder.updateListing())
  end)
  update:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  status = ns.Widgets.label(card, 12, c().good, "medium")
  status:SetPoint("TOPLEFT", styleHeading, "BOTTOMLEFT", 0, -84)
  status:SetWidth(WIDTH - 2 * PAD)
  status:SetWordWrap(true)
  status:SetSpacing(4)
end

---Draws the card, or hides it when the player does not want it.
function FinderCard.refresh()
  if not card then
    return
  end
  card:SetShown(PugsmithDB.settings.finderCard)
  if not card:IsShown() then
    return
  end
  local plan = PugsmithDB.plan
  raid:SetText(ns.Raids.get(plan.raid).name)
  note:SetText(ns.Recruiter.message("note"))
  bubble:SetHeight(note:GetStringHeight() + 22)
  for style, chip in pairs(chips) do
    chip:setOn(style == plan.playstyle)
  end
  local listing = ns.Finder.listing()
  list:setText(listing and L["Take the listing down"] or L["List the raid"])
  list:setKind(listing and "quiet" or "primary")
  list:ClearAllPoints()
  if listing then
    list:SetPoint("BOTTOMLEFT", PAD, PAD)
  else
    list:SetPoint("BOTTOMRIGHT", -PAD, PAD)
  end
  update:SetShown(listing ~= nil)
  status:SetShown(listing ~= nil)
  status:SetText(listing and statusText(listing) or "")
  local extra = listing and status:GetStringHeight() + 14 or 0
  card:SetHeight(66 + bubble:GetHeight() + 14 + 14 + 8 + 62 + 16 + extra + 32 + PAD)
end

---@param tab table Pugsmith's tab in the game's window: the card shows and hides with it
function FinderCard.attach(tab)
  build(tab)
  tab:HookScript("OnShow", FinderCard.refresh)
  FinderCard.refresh()
end

for _, message in ipairs({ "PLAN", "FINDER" }) do
  ns.Events.subscribe(message, FinderCard.refresh)
end

return FinderCard
