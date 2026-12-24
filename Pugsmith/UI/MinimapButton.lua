-- Minimap button and addon-compartment entry: click opens the main window, drag moves the button
-- around the minimap.
local _, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local SIZE = 31
local RADIUS_OFFSET = 10
local function logo()
  return ns.Theme.media .. "Logo"
end

local L = ns.L
local atan2 = math.atan2 or math.atan
local button

local function settings()
  return PugsmithDB.minimap
end

local function place()
  local angle = math.rad(settings().angle)
  local radius = Minimap:GetWidth() / 2 + RADIUS_OFFSET
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function followCursor()
  local centerX, centerY = Minimap:GetCenter()
  local cursorX, cursorY = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  local dx, dy = cursorX / scale - centerX, cursorY / scale - centerY
  settings().angle = math.deg(atan2(dy, dx)) % 360
  place()
end

---Runs a click from the minimap button or the addon compartment.
function MinimapButton.click()
  ns.MainWindow.toggle()
end

local function showTooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("Pugsmith")
  GameTooltip:AddLine(L["Click: open the window"], 1, 1, 1)
  GameTooltip:AddLine(L["Drag: move this button"], 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- The standard minimap-button layout (tracking border ring around a round icon), so it sits next
-- to other addons' buttons and button-collector addons can pick it up.
local function build()
  button = CreateFrame("Button", "PugsmithMinimapButton", Minimap)
  button:SetSize(SIZE, SIZE)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetSize(20, 20)
  background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  background:SetPoint("TOPLEFT", 7, -5)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetSize(19, 19)
  icon:SetTexture(logo())
  icon:SetPoint("TOPLEFT", 6, -5)
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  button:SetScript("OnClick", function()
    MinimapButton.click()
  end)
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", followCursor)
  end)
  button:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)
  button:SetScript("OnEnter", showTooltip)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

---Creates the button if the client has a minimap. Called once from Core/Init.
function MinimapButton.init()
  if not Minimap then
    return
  end
  build()
  place()
  button:SetShown(not settings().hide)
end

---@param shown boolean
function MinimapButton.setShown(shown)
  settings().hide = not shown
  if button then
    button:SetShown(shown)
  end
end

-- Addon compartment (TOC: AddonCompartmentFunc). A global by the game's contract.
function Pugsmith_OnAddonCompartmentClick()
  MinimapButton.click()
end

return MinimapButton
