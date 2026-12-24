-- A tab on the side of the game's own Group Finder window that opens Pugsmith on Recruit.
-- It only adds a frame and closes that window: showing, reading or hooking the game's panels would
-- taint code that handles secret values.
local _, ns = ...

local FinderTab = {}
ns.FinderTab = FinderTab

-- The game loads its Group Finder window on demand.
local FINDER_ADDON = "Blizzard_GroupFinder_VanillaStyle"
local ICON = 30
local GAP = 2

local tab

-- Under the last tab: LFG Forever adds one of its own, before or after this one.
local function place()
  local last = _G.LFGForeverBlizzardTab or LFGParentFrame.WhoListingTab
  tab:ClearAllPoints()
  if last then
    tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -GAP)
  else
    tab:SetPoint("TOPLEFT", LFGParentFrame, "TOPRIGHT", 0, -80)
  end
end

local function open()
  ns.MainWindow.open("recruit")
  -- The player's click, the only moment the game accepts a search.
  ns.RecruitTab.searchIfOld()
  -- In combat the game refuses this to addons: both windows stay.
  if not InCombatLockdown() then
    HideUIPanel(LFGParentFrame)
  end
end

local function build()
  if tab or not LFGParentFrame then
    return
  end
  -- The game's template brings the look, the click sound and the tooltip.
  local ok, frame =
    pcall(CreateFrame, "Frame", "PugsmithFinderTab", LFGParentFrame, "LargeSideTabButtonTemplate")
  if not ok or not frame.Icon then
    return
  end
  tab = frame
  tab.Icon:SetTexture(ns.Theme.media .. "Logo")
  tab.Icon:SetSize(ICON, ICON)
  tab:SetFillToInterior(true)
  tab:SetChecked(false)
  tab.tooltipText = "Pugsmith"
  tab:SetCustomOnMouseUpHandler(function(_, button, inside)
    if button == "LeftButton" and inside then
      open()
    end
  end)
  tab:HookScript("OnShow", place)
  place()
  ns.FinderCard.attach(tab)
end

ns.Events.on("ADDON_LOADED", function(_, name)
  if name == FINDER_ADDON then
    build()
  end
end)
ns.Events.subscribe("START", build)

return FinderTab
