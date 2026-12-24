-- Event bus: game events through one frame, plus internal messages between modules. Registering
-- an event that does not exist on Forever is recorded instead of breaking the load.
local _, ns = ...

local Events = {}
ns.Events = Events

local frame = CreateFrame("Frame")
local gameHandlers = {}
local messageHandlers = {}
local missing = {}

local function dispatch(list, name, ...)
  if not list then
    return
  end
  for index = 1, #list do
    list[index](name, ...)
  end
end

frame:SetScript("OnEvent", function(_, event, ...)
  dispatch(gameHandlers[event], event, ...)
end)

---Calls `handler(event, ...)` for a game event. Extra arguments are units for a unit event
---(`Events.on("UNIT_SPELLCAST_START", fn, "player")`); the first registration of an event wins.
---@param event string
---@param handler function
function Events.on(event, handler, ...)
  local list = gameHandlers[event]
  if not list then
    list = {}
    gameHandlers[event] = list
    local ok
    if select("#", ...) > 0 then
      ok = pcall(frame.RegisterUnitEvent, frame, event, ...)
    else
      ok = pcall(frame.RegisterEvent, frame, event)
    end
    if not ok then
      missing[#missing + 1] = event
    end
  end
  list[#list + 1] = handler
end

---Calls `handler(message, ...)` whenever another module sends `message`.
---@param message string
---@param handler function
function Events.subscribe(message, handler)
  local list = messageHandlers[message]
  if not list then
    list = {}
    messageHandlers[message] = list
  end
  list[#list + 1] = handler
end

---Sends an internal message to its subscribers, synchronously.
---@param message string
function Events.send(message, ...)
  dispatch(messageHandlers[message], message, ...)
end

---Game events that could not be registered on this client.
---@return string[]
function Events.missing()
  return missing
end

return Events
