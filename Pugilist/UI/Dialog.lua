-- One small window for pasting, copying or writing a text.
local _, ns = ...

local Dialog = {}
ns.Dialog = Dialog

local WIDTH, HEIGHT = 480, 320
local L = ns.L
local window, title, help, input, accept, problem
local current

local function build()
  local header
  window, header = ns.Widgets.window("PugilistDialog", WIDTH, HEIGHT, "", "dialog")
  window:SetFrameStrata("DIALOG")
  title = header.title
  help = ns.Widgets.label(window, 13, ns.Theme.colors.mute)
  help:SetPoint("TOPLEFT", 18, -50)
  help:SetWidth(WIDTH - 36)
  help:SetWordWrap(true)
  help:SetSpacing(3)
  input = ns.Widgets.input(window, WIDTH - 36, { height = 150, multiline = true })
  input:SetPoint("TOPLEFT", 18, -100)
  if input.SetClipsChildren then
    input:SetClipsChildren(true)
  end
  problem = ns.Widgets.label(window, 12, ns.Theme.colors.bad)
  problem:SetPoint("BOTTOMLEFT", 18, 26)
  problem:SetWidth(WIDTH - 180)
  accept = ns.Widgets.button(window, "", "primary", function()
    local message = current.onAccept and current.onAccept(input:text())
    if message then
      problem:SetText(message)
    else
      window:Hide()
    end
  end)
  accept:SetPoint("BOTTOMRIGHT", -18, 18)
end

---Opens the dialog.
---@param options table { title, help, text, accept, onAccept(text) -> problem|nil }
function Dialog.open(options)
  if not window then
    build()
  end
  current = options
  title:SetText(options.title)
  help:SetText(options.help)
  problem:SetText("")
  accept:setText(options.accept or L["Close"])
  window:Show()
  input.box:ClearFocus()
  input:setText(options.text or "")
  input.box:SetFocus()
  if options.text then
    input.box:HighlightText()
  end
end

return Dialog
