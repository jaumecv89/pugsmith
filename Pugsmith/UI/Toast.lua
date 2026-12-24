-- A small notice at the top of the screen when somebody is ready to invite and the Recruit tab is
-- not on screen.
local _, ns = ...

local Toast = {}
ns.Toast = Toast

local SECONDS = 12
local L = ns.L
local frame, applicant, hideAt

local function c()
  return ns.Theme.colors
end

local function build()
  frame = CreateFrame("Button", nil, UIParent)
  frame:SetSize(460, 62)
  frame:SetPoint("TOP", 0, -120)
  frame:SetFrameStrata("DIALOG")
  ns.Widgets.round(frame, 12, c().glass, "fill", "BACKGROUND", -7)
  frame.edge = ns.Widgets.round(frame, 12, c().line, "edge", "BACKGROUND", -5)
  frame.icon = ns.Widgets.classIcon(frame, 38)
  frame.icon:SetPoint("LEFT", 12, 0)
  frame.name = ns.Widgets.label(frame, 15, c().ink, "strong")
  frame.name:SetPoint("TOPLEFT", 62, -12)
  frame.name:SetWidth(260)
  frame.detail = ns.Widgets.label(frame, 12, c().mute)
  frame.detail:SetPoint("TOPLEFT", 62, -34)
  frame.detail:SetWidth(260)
  frame.close = ns.Widgets.closeButton(frame, function()
    frame:Hide()
  end)
  frame.close:SetPoint("RIGHT", -8, 0)
  frame.invite = ns.Widgets.button(frame, L["Invite"], "primary", function()
    ns.Recruiter.invite(applicant.key)
    frame:Hide()
  end)
  frame.invite:SetPoint("RIGHT", frame.close, "LEFT", -4, 0)
  frame:SetScript("OnClick", function()
    frame:Hide()
    ns.RecruitTab.setView("whispers", applicant.key)
    ns.MainWindow.open("recruit")
  end)
  frame:SetScript("OnUpdate", function()
    if GetTime() > hideAt then
      frame:Hide()
    end
  end)
end

---@param someone table an applicant
function Toast.show(someone)
  if not frame then
    build()
  end
  applicant, hideAt = someone, GetTime() + SECONDS
  frame.icon:setClass(someone.class)
  frame.name:SetText(someone.name)
  frame.name:SetTextColor(ns.Widgets.classColor(someone.class))
  local parts =
    { someone.spec or ns.Words.class(someone.class), ns.Words.role(ns.Comp.kind(someone)) }
  if someone.score then
    parts[#parts + 1] = "GS " .. someone.score
  end
  parts[#parts + 1] = ns.Words.mark(ns.Players.get(someone.key))
  frame.detail:SetText(table.concat(parts, "  ·  "))
  frame:Show()
end

ns.Events.subscribe("READY", function(_, someone)
  if PugsmithDB.settings.toasts and ns.MainWindow.current() ~= "recruit" then
    Toast.show(someone)
    if PugsmithDB.settings.sounds and PlaySound then
      PlaySound(SOUNDKIT and SOUNDKIT.TELL_MESSAGE or 3081, "Master")
    end
  end
end)

return Toast
