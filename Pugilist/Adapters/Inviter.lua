-- Invitations: turning the party into a raid when it fills up, and holding the rest meanwhile.
local _, ns = ...

local Inviter = {}
ns.Inviter = Inviter

local PARTY = 5
local waiting = {}
-- Invitations sent while still a party; they take one of its five places until answered.
local sent = 0

local function inviteNow(name)
  C_PartyInfo.InviteUnit(name)
end

local function convert()
  if C_PartyInfo.ConvertToRaid then
    C_PartyInfo.ConvertToRaid()
  end
end

---Invites somebody now, or as soon as the party has become a raid.
---@param name string
function Inviter.invite(name)
  if ns.Simulator.active then
    ns.Simulator.invited(name)
    return
  end
  if IsInRaid() or PugilistDB.plan.size <= PARTY then
    inviteNow(name)
    return
  end
  local members = IsInGroup() and GetNumGroupMembers() or 1
  if IsInGroup() and UnitIsGroupLeader("player") then
    waiting[#waiting + 1] = name
    convert()
  elseif members + sent < PARTY then
    sent = sent + 1
    inviteNow(name)
  else
    waiting[#waiting + 1] = name
  end
end

ns.Events.subscribe("ROSTER", function()
  if ns.Simulator.active or not PugilistDB then
    return
  end
  if IsInRaid() then
    sent = 0
    local names = waiting
    waiting = {}
    for _, name in ipairs(names) do
      inviteNow(name)
    end
  elseif IsInGroup() then
    if #waiting > 0 and UnitIsGroupLeader("player") then
      convert()
    end
  else
    sent = 0
  end
end)

return Inviter
