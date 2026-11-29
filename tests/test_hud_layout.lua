-- Integrated in-run HUD assertions: the whole production addon loaded on the
-- host stand-ins (tests/hud_scene.lua) with the scenes of tests/hud_scenes.lua,
-- in enUS and zhCN at normal and +2 text. Needs Lua 5.1 (the addon's implicit
-- `arg` varargs); other versions skip. See tests/hud_scene.lua for what is simulated.
if _VERSION ~= "Lua 5.1" then
	print("SKIP: tests/test_hud_layout.lua needs Lua 5.1 (" .. _VERSION .. ")")
	return
end
local failures, checks = 0, 0
local function Check(ok, message)
	checks = checks + 1
	if not ok then
		failures = failures + 1
		print("FAIL: " .. message)
	end
end
local function Plain(text)
	return (string.gsub(string.gsub(tostring(text or ""), "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
end
local show = dofile("tests/show_hud.lua")

-- The child of UIParent a region belongs to: the module that owns it.
local function Owner(region)
	local node = region
	while node.parent and node.parent ~= UIParent do node = node.parent end
	return node
end

local function Overlap(a, b)
	local w = math.min(a.right, b.right) - math.max(a.left, b.left)
	local h = math.min(a.top, b.top) - math.max(a.bottom, b.bottom)
	return w > 1 and h > 1
end

local function VisibleTexts(scene)
	local out = {}
	for _, region in ipairs(scene.frames.regions) do
		if region.kind == "FontString" and region:IsVisible() and Plain(region.text) ~= "" then
			local inside = false
			local node = region
			while node do
				if node == UIParent then inside = true end
				node = node.parent
			end
			local left, bottom, right, top = scene.frames.Rect(region)
			if inside and left then
				table.insert(out, { region = region, owner = Owner(region), left = left, bottom = bottom, right = right, top = top })
			end
		end
	end
	return out
end

for _, locale in ipairs({ "enUS", "zhCN" }) do
	for _, bump in ipairs({ 0, 2 }) do
		for _, spec in ipairs(dofile("tests/hud_scenes.lua")(locale)) do
			local name = locale .. " +" .. bump .. " " .. spec.name
			local scene = show(locale, bump, spec)
			for file, err in pairs(scene.errors) do Check(false, name .. ": " .. file .. " raised " .. err) end
			local W, H = scene.frames.width, scene.frames.height
			local texts = VisibleTexts(scene)
			for _, text in ipairs(texts) do
				Check(text.left >= -0.5 and text.bottom >= -0.5 and text.right <= W + 0.5 and text.top <= H + 0.5,
					name .. ": '" .. Plain(text.region.text) .. "' stays on screen")
			end
			if not spec.popups then
				for i = 1, table.getn(texts) do
					for j = i + 1, table.getn(texts) do
						local a, b = texts[i], texts[j]
						if a.owner ~= b.owner then
							Check(not Overlap(a, b), name .. ": '" .. Plain(a.region.text) .. "' (" .. tostring(a.owner:GetName())
								.. ") overlaps '" .. Plain(b.region.text) .. "' (" .. tostring(b.owner:GetName()) .. ")")
						end
					end
				end
			end
			if locale == "zhCN" then
				local words = SurvivorUI_WORDS.zh
				for _, text in ipairs(texts) do
					local plain = Plain(text.region.text)
					Check(not words[plain], name .. ": '" .. plain .. "' left in English")
				end
			end
			Check(SurvivorUITracker:IsVisible(), name .. ": Tracker shows")
			if spec.name == "bosses" then
				local rift = locale == "zhCN" and "格拉斯（裂隙）" or "Gluth (Rift)"
				local found
				for _, text in ipairs(texts) do
					if text.owner == SurvivorUITracker and Plain(text.region.text) == rift then found = true end
				end
				Check(found, name .. ": Rift boss line reads '" .. rift .. "'")
			end
			if spec.db and spec.db.bossBars then
				local bars = 0
				for _, text in ipairs(texts) do
					if text.owner == SurvivorUIBosses then bars = bars + 1 end
				end
				Check(bars > 0, name .. ": enabled Boss Bars draw")
			end
			if spec.popups then
				local guide, history = getglobal("SurvivorUIGuide"), getglobal("SurvivorUILastRuns")
				Check(guide and guide:IsShown() and GameMenuFrame:IsShown(), name .. ": Guide over the pause menu")
				ToggleGameMenu()
				Check(guide and not guide:IsShown() and GameMenuFrame:IsShown(), name .. ": Escape closes the top addon window first")
				ToggleGameMenu()
				Check(not (history and history:IsShown()) and GameMenuFrame:IsShown(), name .. ": then the next addon window")
				ToggleGameMenu()
				Check(not GameMenuFrame:IsShown(), name .. ": then the pause menu")
			end
		end
	end
end

-- The Endless countdown follows native nbat, holds while paused, falls back to nb and gives way to the boss.
for _, look in ipairs({ "lines", "dial" }) do
	local scenes, byName = dofile("tests/hud_scenes.lua")("enUS")
	local spec = byName["endless-start"]
	spec.db = { trackerLook = look ~= "lines" and look or nil }
	local scene = show("enUS", 0, spec)
	local function TrackerText(fragment)
		for _, text in ipairs(VisibleTexts(scene)) do
			if text.owner == SurvivorUITracker and string.find(Plain(text.region.text), fragment, 1, true) then return true end
		end
	end
	local function Clock(seconds)
		seconds = math.floor(seconds)
		return string.format("%d:%02d", math.floor(seconds / 60), math.mod(seconds, 60))
	end
	local due = AZS_RUN.nbat
	Check(TrackerText(Clock(due - scene.RunTime())), look .. ": countdown follows nbat (" .. Clock(due - scene.RunTime()) .. ")")
	for _ = 1, 50 do scene.Tick(0.1) end
	Check(TrackerText(Clock(due - scene.RunTime())), look .. ": countdown advances with the run clock")
	local held = Clock(due - scene.RunTime())
	scene.Set({ phase = "paused" })
	AZS_RUN.ph = "paused"
	for _ = 1, 50 do scene.Tick(0.1) end
	Check(TrackerText(held), look .. ": pause holds the countdown at " .. held)
	scene.Set({ phase = "playing" })
	AZS_RUN.ph, AZS_RUN.nbat, AZS_RUN.nb = "playing", nil, 40
	scene.Tick(0.1)
	Check(TrackerText("0:40"), look .. ": without nbat the countdown reads nb")
	AZS_RUN.nbs, AZS_RUN.nb = "up", -1
	table.insert(AZS_UNITS, { kind = "boss", id = 2201, name = "Endless boss", hp = 5000000, hpm = 5000000 })
	scene.Tick(0.1)
	Check(not TrackerText("0:40"), look .. ": boss arrival ends the countdown")
	if look == "lines" then
		Check(SurvivorUITracker.bossProgress:IsVisible() and Plain(SurvivorUITracker.bossProgress:GetText()) == "Boss up",
			"lines: boss arrival says so over the timeline")
	end
end

print(string.format("%d passed, %d failed", checks - failures, failures))
if failures > 0 then os.exit(1) end
