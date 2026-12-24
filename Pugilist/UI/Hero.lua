-- The strip every tab shares: the raid and what it still needs, the three role meters, the
-- autopilot and the ad.
local _, ns = ...

local Hero = {}
ns.Hero = Hero

local L = ns.L
local METER = 100
local title, subtitle, autopilot, post
local meters = {}

local MODES = {
  { value = "off", label = "Off" },
  { value = "reply", label = "Replies" },
  { value = "invite", label = "Replies and invites" },
}

local MODE_HELP = {
  off = "Autopilot off: whispers are listed, nobody is answered.",
  reply = "Asks for role and GS and answers questions. You press Invite.",
  invite = "Also invites whoever fits, until the raid is full.",
}

local function c()
  return ns.Theme.colors
end

local function buildMeter(parent, role, x)
  local icon = ns.Widgets.roleIcon(parent, 16)
  icon:setRole(role)
  icon:SetPoint("TOPLEFT", x, -26)
  local label = ns.Widgets.label(parent, 12, c().mute, "medium")
  label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
  label:SetText(ns.Words.roles(role))
  local value = ns.Widgets.label(parent, 13, c().ink, "strong")
  value:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + METER, -27)
  local bar = ns.Widgets.bar(parent, METER, 5)
  bar:SetPoint("TOPLEFT", x, -50)
  meters[role] = { value = value, bar = bar }
end

---Posts the ad; without channels it opens where they are chosen.
function Hero.post()
  local problem = ns.Recruiter.post()
  if problem == "channel" then
    print(string.format(L["%s: choose the ad's channels in Messages."], ns.BRAND))
    ns.MainWindow.open("messages")
  end
end

---@param parent table
function Hero.build(parent)
  title = ns.Widgets.label(parent, 26, c().ink, "display")
  title:SetPoint("TOPLEFT", 24, -18)
  subtitle = ns.Widgets.label(parent, 13, c().mute)
  subtitle:SetPoint("TOPLEFT", 24, -52)
  subtitle:SetWidth(306)
  for index, role in ipairs(ns.Comp.ROLES) do
    buildMeter(parent, role, 340 + (index - 1) * (METER + 14))
  end

  post = ns.Widgets.button(parent, L["Post ad"], "primary", Hero.post)
  post:SetPoint("TOPRIGHT", -24, -34)
  ns.Widgets.tip(post, function()
    return ns.Recruiter.message("advert")
  end)

  local options = {}
  for index, mode in ipairs(MODES) do
    options[index] = { value = mode.value, label = L[mode.label] }
  end
  autopilot = ns.Widgets.tabs(parent, options, function(mode)
    ns.Recruiter.setMode(mode)
  end)
  autopilot:SetScale(0.88)
  autopilot:SetPoint("RIGHT", post, "LEFT", -14, 0)
  local heading = ns.Widgets.label(parent, 11, c().mute, "medium")
  heading:SetPoint("BOTTOMLEFT", autopilot, "TOPLEFT", 4, 5)
  heading:SetText(L["Autopilot"])
  ns.Widgets.tip(autopilot, function()
    return L[MODE_HELP[ns.Recruiter.mode()]]
  end)
end

local function paintAd()
  local wait = ns.Recruiter.adWait()
  if wait > 0 then
    post:setText(string.format("%d:%02d", math.floor(wait / 60), wait % 60))
    post:setEnabled(false)
  else
    post:setText(L["Post ad"])
    post:setEnabled(true)
  end
  post:SetWidth(96)
end

function Hero.refresh()
  local plan = PugilistDB.plan
  local counts = ns.Recruiter.counts()
  local needs = ns.Comp.needs(plan, counts)
  local targets = ns.Comp.targets(plan)
  title:SetText(ns.Raids.get(plan.raid).name)
  local count = string.format("%d / %d", counts.total, plan.size)
  subtitle:SetText(
    needs.total == 0 and count .. "  ·  " .. L["The raid is full"]
      or count .. "  ·  " .. string.format(L["missing %s"], ns.Words.needs(needs))
  )
  for role, meter in pairs(meters) do
    meter.value:SetText(counts[role] .. "/" .. targets[role])
    meter.bar:setValue(targets[role] > 0 and counts[role] / targets[role] or 1, c()[role])
  end
  autopilot:setValue(ns.Recruiter.mode())
  paintAd()
end

ns.Events.subscribe("AD", function()
  if post and ns.MainWindow.isShown() then
    paintAd()
  end
end)

return Hero
