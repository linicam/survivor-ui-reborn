-- Host regressions for the Shift button (DashButton.lua) on the frame stand-in:
-- it stands in for the game's AZSDashButton (Dash.lua 0.8.15), follows
-- AZS_DASH, holds its time while the game does, and gives the game's button
-- back when switched off.
-- Run from the repository root: lua tests/test_dash_button.lua
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod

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

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
