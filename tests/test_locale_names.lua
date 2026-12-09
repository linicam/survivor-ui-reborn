-- Host regressions for the game's names in the player's language (Locale.lua):
-- the original game's table (LocaleData.lua) and Reborn's own (RebornNames.lua,
-- from its content tables), both ways.
-- Run from the repository root: lua tests/test_locale_names.lua
table.getn = table.getn or function(t) return #t end
math.mod = math.mod or math.fmod
string.gfind = string.gfind or string.gmatch

local passed, failed = 0, 0
local function eq(name, got, want)
	if got == want then
		passed = passed + 1
		print("PASS " .. name)
	else
		failed = failed + 1
		print("FAIL " .. name .. ": got=" .. tostring(got) .. " want=" .. tostring(want))
	end
end

local now = 100
function GetTime() return now end
local scripts = {}
function CreateFrame()
	return { SetScript = function(_, kind, fn) if kind == "OnUpdate" then table.insert(scripts, fn) end end, RegisterEvent = function() end }
end
AZS_ZONE = { rname = "人类" }
local code = "zh"
function AZS_GetMeterCapabilities() return { languageCode = code } end
dofile("SurvivorUI/LocaleData.lua")
dofile("SurvivorUI/RebornNames.lua")
dofile("SurvivorUI/Locale.lua")
dofile("SurvivorUI/Locale_zh.lua")

-- The meter names an amulet's proc in English in the zhCN client (2026-12-08).
eq("an original jewel the meter sends in English: Chinese", SurvivorUI_Native("The Eye of Hakkar"), "哈卡之眼")
eq("a Reborn jewel: Chinese", SurvivorUI_Native("Elementium Signet"), "源质图章戒指")
eq("a Reborn spell: Chinese", SurvivorUI_Native("Starfall"), "星辰坠落")
eq("a Reborn talent: Chinese", SurvivorUI_Native("Improved Moonfire"), "强化月火术")
eq("a Reborn set bonus: Chinese", SurvivorUI_Native("Hunger of the Void"), "虚空之饥")
eq("a name already Chinese stays", SurvivorUI_Native("邪能余烬"), "邪能余烬")
eq("a name no table knows stays", SurvivorUI_Native("Sovereign Mythic Cover"), "Sovereign Mythic Cover")

do
	-- The game UI's LibSpinBar-1.0 prototype: a real, unnamed frame whose
	-- GetParent throws (AzerothSurvivorsUI, 0.8.15).
	local spinBar = { GetName = function() end, GetParent = function() error("attempt to index field '?' (a nil value)") end }
	local retold = 0
	local ours = { GetName = function() return "SurvivorUIProbe" end, GetRegions = function() retold = retold + 1 end }
	local list = { spinBar, ours }
	function EnumerateFrames(after)
		if not after then return list[1] end
		for index = 1, table.getn(list) do if list[index] == after then return list[index + 1] end end
	end
	AZS_ZONE_UPDATED = (AZS_ZONE_UPDATED or 0) + 1
	local walked = true
	for index = 1, table.getn(scripts) do
		local ok, message = pcall(scripts[index])
		if not ok then walked = false; print(message) end
	end
	eq("a frame whose GetParent throws stops neither the language pass nor the frames after it", walked and retold > 0, true)
	EnumerateFrames = nil
end
eq("a Reborn Chinese name back to English", SurvivorUI_English("源质图章戒指"), "Elementium Signet")
eq("an original Chinese name back to English", SurvivorUI_English("哈卡之眼"), "The Eye of Hakkar")

code, now = "en", now + 5
eq("English: the English name", SurvivorUI_Native("Elementium Signet"), "Elementium Signet")

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
