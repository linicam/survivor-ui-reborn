-- Host regressions for the Shift button (DashButton.lua) on the frame stand-in:
-- it stands in for the game's AZSDashButton (Dash.lua 0.8.15), follows
-- AZS_DASH, holds its time while the game does, and gives the game's button
-- back when switched off.
-- Beside it, the Set Effect and Trinket keys (the game's Keys.lua, 0.8.20):
-- shown from the game's key states in a run, in order, clicked as the keys.
-- Run from the repository root: lua tests/test_dash_button.lua
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
unpack = unpack or table.unpack

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		print("PASS " .. name)
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail and (": " .. tostring(detail)) or ""))
	end
end

local Frames = dofile("tests/support/frames.lua").Install()
local now = 100
function GetTime() return now end
function getglobal(key) return _G[key] end
function SurvivorUI_T(text) return text end
SurvivorUIDB = {}
function SurvivorUI_DB() return SurvivorUIDB end
SurvivorUI_FONT = "Fonts\\FRIZQT__.TTF"
local said = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) table.insert(said, text) end }
SurvivorUIRow = Frames.CreateFrame("Frame", "SurvivorUIRow", UIParent)

local listeners = {}
AZS = { On = function(name, fn) listeners[name] = fn end }
function AZS_Fields(message)
	local fields = {}
	for key, value in string.gmatch(message, "(%w+)=([^;]*)") do fields[key] = value end
	return fields
end
local dashed = 0
function AZS_Dash() dashed = dashed + 1 end

local native = Frames.CreateFrame("Button", "AZSDashButton", UIParent)
native.key = native:CreateFontString(nil, "OVERLAY")
native.key:SetText("Shift")
native.EnableMouse = function(self, on) self.mouse = on end
local tipOwner
native:SetScript("OnEnter", function(self) tipOwner = self end)
AZS_DASH = { n = 1, m = 2, cd = 4, at = now, rc = 6, lg = 0, off = 0, k = "steed", rd = 0, seen = true }

local regionsBefore = #Frames.regions
dofile("SurvivorUI/DashButton.lua")
local button = SurvivorUIDashButton
local readers = {}
for index = regionsBefore + 1, #Frames.regions do
	local region = Frames.regions[index]
	if region.scripts and region.scripts.OnUpdate then
		table.insert(readers, region.scripts.OnUpdate)
	end
end
local function Tick(seconds)
	now = now + seconds
	arg1 = seconds
	for _, read in ipairs(readers) do read() end
end

Tick(1)
check("on by default: ours shows while the game's does", button:IsShown())
check("the game's made clear and deaf to the mouse", native:GetAlpha() == 0 and native.mouse == false)
check("the time to the next charge, as the bar's numbers", button.time.text == "3.0", button.time.text)
check("the steed's icon", string.find(button.icon.texture or "", "Ability_Mount_RidingHorse", 1, true) ~= nil, button.icon.texture)
check("two charges, one full", button.pips[1]:IsShown() and button.pips[2]:IsShown() and not button.pips[3]:IsShown()
	and button.pips[1].backdropColor[1] == 1 and button.pips[2].backdropColor[1] < 0.5)
check("the game's key under them", button.key.text == "Shift", button.key.text)

listeners.AZSCARDS("kind=spell")
Tick(2)
check("a hand of cards up: the time holds", button.time.text == "3.0", button.time.text)
listeners.AZSCARDS("kind=none")
AZS_DASH.at = AZS_DASH.at + 2
Tick(0.5)
check("cards gone: it runs again from where it held", button.time.text == "2.5", button.time.text)
listeners.AZSRUN("ph=paused;t=60")
Tick(5)
check("paused: the time holds", button.time.text == "2.5", button.time.text)
listeners.AZSRUN("ph=playing;t=60")
AZS_DASH.at = AZS_DASH.at + 5
Tick(1)
check("the last 2 seconds in red", button.time.text == "1.5" and button.time.textColor and button.time.textColor[2] < 0.5,
	button.time.text)

AZS_DASH.n, AZS_DASH.cd, AZS_DASH.at = 2, 0, now
Tick(0.2)
check("all charges back: no time", button.time.text == "")

button.scripts.OnClick()
check("a click dashes as the game's button does", dashed == 1)
this = button
button.scripts.OnEnter()
check("the game's own tooltip, on ours", tipOwner == button)

native:Hide()
Tick(0.2)
check("the game's away (off, or the run over): ours too", not button:IsShown())
native:Show()

SurvivorUI_ToggleDashButton()
Tick(0.2)
check("switched off: ours goes, the game's comes back", not button:IsShown() and native:GetAlpha() == 1 and native.mouse == true)
check("switched off: the chat says so", said[1] == "Survivor UI: the Shift button is the game's again.", said[1])
SurvivorUI_ToggleDashButton()
Tick(0.2)
check("on again: the game's away again", button:IsShown() and native:GetAlpha() == 0)

-- The effect keys. The game's Keys.lua as it answers: has, ready, on, cd, cdmax, left.
local keyState = { set = { false, false, false, 0, 0, 0 }, trinket = { false, false, false, 0, 0, 0 } }
local pressed = {}
local bound = { AZS_SET = "Q", AZS_TRINKET = "E" }
function GetBindingKey(action) return bound[action] end
BINDING_NAME_AZS_SET = "Trigger Set Effect"
local tip = {}
GameTooltip = { SetOwner = function() end, SetText = function(_, text) tip.text = text end,
	AddLine = function(_, text) tip.line = text end, Show = function() end, Hide = function() end }
AZS_RUN = { ph = "playing" }
local setKey, trinketKey = SurvivorUISetKey, SurvivorUITrinketKey
local function Anchor(frame)
	local _, relative = frame:GetPoint(1)
	return relative
end

Tick(0.2)
check("an older game with no key states: no effect keys", not setKey:IsShown() and not trinketKey:IsShown())
function AZS_SetKeyState() return unpack(keyState.set) end
function AZS_TrinketKeyState() return unpack(keyState.trinket) end
function AZS_SetKey() pressed.set = (pressed.set or 0) + 1 end
function AZS_TrinketKey() pressed.trinket = (pressed.trinket or 0) + 1 end
Tick(0.2)
check("nothing wants a press: none", not setKey:IsShown() and not trinketKey:IsShown())

keyState.set = { true, true, false, 0, 0, 0 }
Tick(0.2)
check("a set effect to press: its key shows, right of the Shift button", setKey:IsShown() and Anchor(setKey) == button,
	tostring(setKey:IsShown()))
check("its icon the game's touch button's, bright while ready",
	string.find(setKey.icon.texture or "", "Spell_Shadow_NetherCloak", 1, true) ~= nil and setKey.icon.color[1] == 1)
check("its key under it, as bound", setKey.key.text == "Q", setKey.key.text)
check("ready, no cooldown: no time", setKey.time.text == "" and not setKey.shade:IsShown())

keyState.trinket = { true, false, false, 12, 30, 0 }
Tick(0.2)
check("a trinket to use: its key right of the Set Effect key", trinketKey:IsShown() and Anchor(trinketKey) == setKey)
check("cooling down: dim, darkened, the seconds left", trinketKey.icon.color[1] < 0.5 and trinketKey.shade:IsShown()
	and trinketKey.time.text == 12, tostring(trinketKey.time.text))
check("the shade its share of the cooldown", math.abs(trinketKey.shade.height - 34 * 12 / 30) < 0.01, trinketKey.shade.height)

keyState.set = { true, false, true, 20, 30, 5 }
Tick(0.2)
check("Darkness on: its time left in gold, not the cooldown", setKey.time.text == "5.0" and setKey.time.textColor[3] == 0
	and not setKey.shade:IsShown(), tostring(setKey.time.text))
check("Darkness on: bright, with a gold edge", setKey.icon.color[1] == 1 and setKey.borderColor[1] == 1 and setKey.borderColor[3] == 0)

keyState.set = { false, false, false, 0, 0, 0 }
Tick(0.2)
check("only the trinket: right of the Shift button", not setKey:IsShown() and trinketKey:IsShown() and Anchor(trinketKey) == button)

keyState.set = { true, true, false, 0, 0, 0 }
Tick(0.2)
this = setKey
setKey.scripts.OnClick()
check("a click presses the key as the game's does", pressed.set == 1 and pressed.trinket == nil)
setKey.scripts.OnEnter()
check("its tooltip: the game's name for the key and the key", tip.text == "Trigger Set Effect" and tip.line == "Q", tip.text)
setKey.scripts.OnLeave()
this = trinketKey
trinketKey.scripts.OnEnter()
check("a key the game names not: ours", tip.text == "Trinket", tip.text)
trinketKey.scripts.OnLeave()

AZS_RUN.ph = "menu"
Tick(0.2)
check("out of a run: none, whatever the last line said", not setKey:IsShown() and not trinketKey:IsShown())
AZS_RUN.ph = "playing"

SurvivorUI_ToggleEffectKeys()
Tick(0.2)
check("switched off: none", not setKey:IsShown() and not trinketKey:IsShown())
check("switched off: the chat says so", said[#said] == "Survivor UI: the Set Effect and Trinket keys are hidden.", said[#said])
SurvivorUI_ToggleEffectKeys()
Tick(0.2)
check("on again: they show", setKey:IsShown() and trinketKey:IsShown())

keyState.set, keyState.trinket = { false, false, false, 0, 0, 0 }, { false, false, false, 0, 0, 0 }
function SurvivorUI_Placing(name) return name == "Shift button" end
Tick(0.2)
check("the Shift button being placed: a sample of each beside it", setKey:IsShown() and trinketKey:IsShown()
	and Anchor(setKey) == button and Anchor(trinketKey) == setKey)
SurvivorUI_Placing = nil
Tick(0.2)
check("placed: back to the game's states", not setKey:IsShown() and not trinketKey:IsShown())

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
