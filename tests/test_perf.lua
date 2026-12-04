-- The performance monitor's script wrapper against the arguments a combat log
-- event carries (Sessions 038 and 039: the amount is the twelfth).
table.getn = table.getn or function(t) return #t end
local function Frame()
	local frame = { scripts = {} }
	function frame:SetScript(name, fn) self.scripts[name] = fn end
	function frame:GetScript(name) return self.scripts[name] end
	function frame:RegisterEvent() end
	function frame:Hide() end
	function frame:Show() end
	return frame
end
CreateFrame = function() return Frame() end
debugprofilestop = function() return 0 end
gcinfo = function() return 0 end
GetTime = function() return 0 end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
dofile("SurvivorUI/Perf.lua")
local P = SurvivorUI_Perf

local received
local frame = Frame()
frame:SetScript("OnEvent", function(...) received = { n = select("#", ...), ... } end)
P.Reset()
P.on = true
P.Watch(frame)
local wrapped = frame:GetScript("OnEvent")
local failures = 0
local function Check(ok, message)
	if not ok then failures = failures + 1 print("FAIL: " .. message) end
end
Check(wrapped ~= nil and P.wrappers[wrapped], "the monitor wraps the script")
wrapped(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "hero", "Hero", 0x511, "mob", "Kobold", 0xa48,
	686, "Shadow Bolt", 32, 162, 0, 32, nil, nil, nil, true, false, false)
Check(received.n == 22, "every argument reaches the script (" .. tostring(received.n) .. ")")
Check(received[14] == 162 and received[12] == "Shadow Bolt", "the spell name and amount arrive")
P.on = false
received = nil
wrapped(frame, "COMBAT_LOG_EVENT_UNFILTERED", 1, "SPELL_DAMAGE", "hero", "Hero", 0x511, "mob", "Kobold", 0xa48,
	686, "Shadow Bolt", 32, 162)
Check(received.n == 14 and received[14] == 162, "an idle wrapper passes them through too")
print(failures == 0 and "PASS: the performance monitor forwards every script argument" or (failures .. " failed"))
if failures > 0 then os.exit(1) end
