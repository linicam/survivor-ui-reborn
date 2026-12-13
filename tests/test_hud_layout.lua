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

local function Inside(inner, outer)
	return inner.left >= outer.left - 0.5 and inner.right <= outer.right + 0.5
		and inner.bottom >= outer.bottom - 0.5 and inner.top <= outer.top + 0.5
end

local function Box(scene, region)
	local left, bottom, right, top = scene.frames.Rect(region)
	return left and { left = left, bottom = bottom, right = right, top = top }
end

local function TooltipLines()
	local lines = {}
	for index = 1, GameTooltip:NumLines() do lines[index] = Plain(GameTooltip.rows[index]:GetText()) end
	return lines
end

local function Hover(region)
	this = region
	region.scripts.OnEnter()
	local lines = TooltipLines()
	if region.scripts.OnLeave then region.scripts.OnLeave() end
	return lines
end

-- The fixture build (tests/fixtures/hud_warlock_build.lua) through the
-- production pipeline: Build rows, the bar's buttons and both tooltips.
local function CheckBuild(name, scene, spec, texts)
	local build, zh = spec.build, scene.locale == "zhCN"
	local barRank, barSlot, classCount, racialIcons = {}, {}, 0, {}
	for index, spell in ipairs(build.spells) do barRank[spell.key], barSlot[spell.key] = spell.rank, index end
	local rows = {}
	for _, region in ipairs(scene.frames.regions) do
		if region.abilityKey and region:IsVisible() and Owner(region) == SurvivorUIBuild then rows[region.abilityKey] = region end
	end
	local buildBox, wornBox, rowBox = Box(scene, SurvivorUIBuild), Box(scene, SurvivorUIWorn), Box(scene, SurvivorUIRow)
	for _, ability in ipairs(build.abilities) do
		if ability.kind == "class" then classCount = classCount + 1 else racialIcons[ability.icon] = true end
		local row, rank = rows[ability.key], barRank[ability.key] or ability.rank
		Check(row ~= nil, name .. ": Build shows " .. ability.key)
		if row then
			Check(row.ability == ability.name, name .. ": Build names " .. ability.key .. " '" .. tostring(row.ability) .. "'")
			Check(Plain(row.rank:GetText()) == tostring(rank), name .. ": Build ranks " .. ability.key .. " "
				.. Plain(row.rank:GetText()) .. ", the bar's " .. rank)
			Check(row.icon:GetTexture() == ability.icon, name .. ": Build icon of " .. ability.key)
			local tip = Hover(row)
			local rankLine = SurvivorUI_TF("Rank {1}", rank)
			local ranked = false
			for _, line in ipairs(tip) do ranked = ranked or string.sub(line, 1, string.len(rankLine)) == rankLine end
			Check(tip[1] == ability.name and ranked, name .. ": Build tooltip of " .. ability.key .. " reads '"
				.. tostring(tip[1]) .. "' with '" .. rankLine .. "'")
			if barSlot[ability.key] then
				Check(row.actionSlot == barSlot[ability.key], name .. ": Build reads " .. ability.key .. " from button "
					.. tostring(row.actionSlot) .. ", the bar holds it on " .. barSlot[ability.key])
				local button = getglobal("ActionButton" .. barSlot[ability.key])
				local icon = getglobal(button:GetName() .. "Icon")
				local box = Box(scene, button)
				Check(button:IsVisible() and icon:IsVisible() and icon:GetTexture() == ability.icon and box and Inside(box, rowBox),
					name .. ": the bar shows " .. ability.key .. " on button " .. barSlot[ability.key])
				local barTip = Hover(button)
				Check(barTip[1] == ability.name and tonumber(string.match(barTip[2] or "", "(%d+)")) == rank,
					name .. ": the bar's tooltip of " .. ability.key .. " reads '" .. tostring(barTip[1]) .. "', '"
					.. tostring(barTip[2]) .. "'")
			end
			if zh then
				Check(not string.find(Plain(row.name:GetText()), "%a"), name .. ": Build row '" .. Plain(row.name:GetText()) .. "' localized")
			end
		end
	end
	local count = Plain(SurvivorUIBuild.count:GetText())
	Check(count == classCount .. " / 6", name .. ": class slots read '" .. count .. "', " .. classCount .. " class rows")
	for slot = 1, 12 do
		Check(not racialIcons[GetActionTexture(slot) or ""], name .. ": action slot " .. slot .. " holds no racial")
	end

	local stomp, extra = rows.war_stomp, SurvivorUIExtra12
	local counter = extra.survivorCounter
	local left = counter and counter:IsVisible() and tonumber(Plain(counter.text:GetText()))
	Check(extra:IsVisible() and extra.spell == 20549 and extra.icon:GetTexture() == build.abilities[8].icon,
		name .. ": War Stomp sits on the = button")
	Check(left and left > 0 and left < 15, name .. ": the = button counts War Stomp's cooldown (" .. tostring(left) .. ")")
	local rowLeft = stomp and tonumber(string.match(Plain(stomp.cd:GetText()), "([%d.]+)"))
	-- Build redraws every 0.25 s, the button's count every 0.1 s; both show tenths.
	Check(left and rowLeft and math.abs(left - rowLeft) <= 0.3, name .. ": Build's War Stomp cooldown "
		.. tostring(rowLeft) .. " matches the button's " .. tostring(left))
	Check(stomp and stomp.actionSlot == 12, name .. ": Build reads War Stomp from the = button")

	local passive
	for _, region in ipairs(scene.frames.regions) do
		if type(region.ability) == "table" and region.ability.key == "the_human_spirit" then passive = region end
	end
	local passiveBox = passive and Box(scene, passive)
	Check(passive and passive:IsVisible() and passive.icon:GetTexture() == build.abilities[7].icon and passiveBox
		and passiveBox.left >= 0 and passiveBox.bottom >= 0, name .. ": The Human Spirit's icon shows")
	local cell = SurvivorUIRow.slots and SurvivorUIRow.slots[7] and Box(scene, SurvivorUIRow.slots[7])
	Check(passiveBox and cell and math.abs(passiveBox.left - cell.left) < 0.5 and math.abs(passiveBox.top - cell.top) < 0.5,
		name .. ": with button 7 empty, the account passive fills the bar's seventh cell")
	if passive then
		Check(Hover(passive)[1] == build.abilities[7].name, name .. ": The Human Spirit's icon tooltip")
		for _, text in ipairs(texts) do
			-- Popups (Guide, Run History) sit above the HUD by design and may cover it.
			local strata = text.owner and text.owner.GetFrameStrata and text.owner:GetFrameStrata()
			local popup = strata == "DIALOG" or strata == "FULLSCREEN" or strata == "FULLSCREEN_DIALOG" or strata == "TOOLTIP"
			if text.owner ~= SurvivorUIRow and text.owner ~= GameTooltip and not popup then
				Check(not Overlap(passiveBox, text), name .. ": The Human Spirit's icon clears '" .. Plain(text.region.text) .. "'")
			end
		end
	end

	-- Every row on screen. The Jewelry panel's 5-unit bottom padding passes the
	-- stand-in's 720-unit screen by 0.8 in enUS +2 late Endless; a 1.12 client's
	-- UIParent is 768 / UI scale tall, not checked on Reborn.
	local screen = { left = 0, bottom = 0, right = scene.frames.width, top = scene.frames.height }
	for _, panel in ipairs({ SurvivorUIBuild, SurvivorUIWorn }) do
		for _, line in ipairs(panel.childFrames) do
			local box = line:IsVisible() and Box(scene, line)
			if box then Check(Inside(box, screen), name .. ": " .. panel:GetName() .. " rows stay on screen") end
		end
	end
	for _, box in ipairs({ buildBox, wornBox }) do
		for _, other in ipairs({ SurvivorUITracker, SurvivorUIBosses, SurvivorUIRow }) do
			local otherBox = other and other:IsVisible() and Box(scene, other)
			Check(not (otherBox and Overlap(box, otherBox)), name .. ": Build and Jewelry clear " .. tostring(other and other:GetName()))
		end
	end
	for _, text in ipairs(texts) do
		local owner = text.owner == SurvivorUIBuild and buildBox or text.owner == SurvivorUIWorn and wornBox
		if owner then
			local plain = Plain(text.region.text)
			Check(Inside(text, owner), name .. ": '" .. plain .. "' stays inside its panel")
			local width = text.region.width
			if width and width > 0 and not string.find(plain, "\n") then
				Check(text.region:GetStringWidth() <= width + 0.5, name .. ": '" .. plain .. "' fits its cell")
			end
			if zh then Check(not string.find(plain, "%a"), name .. ": '" .. plain .. "' localized") end
		end
	end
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
			-- A hover's tooltip, like the popups, stands above the HUD and may cover
			-- it while it shows, but never the list it belongs to.
			if spec.hover then
				local tip, list = Box(scene, GameTooltip), Box(scene, SurvivorUIBuild)
				Check(tip and list and not Overlap(tip, list), name .. ": the hovered row's tooltip clears the Build list")
			end
			if not spec.popups then
				for i = 1, table.getn(texts) do
					for j = i + 1, table.getn(texts) do
						local a, b = texts[i], texts[j]
						if a.owner ~= b.owner and a.owner ~= GameTooltip and b.owner ~= GameTooltip then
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
			if spec.build then CheckBuild(name, scene, spec, texts) end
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

-- Reborn's client's chat and micro buttons (a 3.3.5a port, 2026-12-12): the
-- chat's buttons kept away for good, every micro button out of sight until
-- the corner is hovered, the typing box without its stock art.
for _, look in ipairs({ "panel", "text" }) do
	local _, byName = dofile("tests/hud_scenes.lua")("enUS")
	local spec = byName.campaign
	spec.db = { chatLook = look ~= "panel" and look or nil }
	show("enUS", 0, spec)
	for _, name in ipairs({ "ChatFrame1ButtonFrame", "FriendsMicroButton", "ChatFrameMenuButton" }) do
		local frame = _G[name]
		frame:Show()
		Check(not frame:IsShown(), "chat: " .. name .. " stays hidden when the stock code shows it")
	end
	for _, name in ipairs({ "Character", "Talent", "Achievement", "PVP", "LFD", "Help" }) do
		Check(_G[name .. "MicroButton"]:GetAlpha() == 0, "micro buttons: " .. name .. " out of sight")
	end
	for _, piece in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
		Check(_G["ChatFrame1EditBox" .. piece]:GetTexture() == "", look .. ": the typing box's " .. piece .. " art is gone")
	end
	Check(ChatFrame1EditBox.survivorBack ~= nil, look .. ": the typing box gets the flat field")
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

-- Reborn's AZS_UNITS holds only its bosses: the guardians come from its lairs
-- (AzerothSurvivorsAPI's GuardianUnits, stubbed as it reads AZS_LAIRS) and the
-- elites nearby from Survivor Plates' plates.
do
	local _, byName = dofile("tests/hud_scenes.lua")("enUS")
	local base = byName.bosses
	local boss = { kind = "boss", id = 2001, name = "Patchwerk", hp = 18400000, hpm = 26000000 }
	local awake = { index = 1, id = 4101, name = "Frostbrood Guardian", state = "awake", hp = 3150000, hpm = 4800000 }
	local spec = { phase = "playing", time = 742, db = { bossBars = true, bossBarsElites = true }, run = base.run,
		zone = base.zone, schedule = base.schedule, stats = base.stats, rift = base.rift, units = { boss },
		lairs = { awake, { index = 2, id = 4102, name = "Ironbound Guardian", state = "asleep", hp = 900, hpm = 900 },
			{ index = 3, id = 0, name = "", state = "empty" } } }
	local plates = {
		{ kind = "elite", id = "3001", name = "Scourge Abomination", hp = 81234, hpm = 120000, share = 0.677, order = 1 },
		{ kind = "elite", name = "Frostwyrm Whelp", share = 0.42, order = 2 },
	}
	local scene = show("enUS", 0, spec)
	-- The scene loads a fresh client, so the stand-ins go in after it.
	AZS_API = { GuardianUnits = function()
		local out = {}
		for _, lair in ipairs(AZS_LAIRS) do
			if lair.state ~= "empty" and tonumber(lair.id) then
				table.insert(out, { kind = "guardian", id = lair.id, name = lair.name, hp = lair.hp, hpm = lair.hpm,
					state = lair.state == "awake" and 1 or 0 })
			end
		end
		return out
	end }
	SurvivorPlates_Elites = function() return plates end
	scene.Tick(0.1)
	local function Bars()
		local rows = {}
		for _, text in ipairs(VisibleTexts(scene)) do
			if text.owner == SurvivorUIBosses then table.insert(rows, text) end
		end
		table.sort(rows, function(a, b)
			if math.abs(a.top - b.top) > 1 then return a.top > b.top end
			return a.left < b.left
		end)
		local out = {}
		for _, row in ipairs(rows) do table.insert(out, Plain(row.region.text)) end
		return table.concat(out, " | ")
	end
	local function Position(text, name)
		local at = string.find(text, name, 1, true)
		return at or 0
	end
	local function Count(text, name)
		local _, count = string.gsub(text, name, "")
		return count
	end
	local shown = Bars()
	Check(Position(shown, "Patchwerk") > 0 and Position(shown, "Patchwerk") < Position(shown, "Frostbrood Guardian")
		and Position(shown, "Frostbrood Guardian") < Position(shown, "Scourge Abomination")
		and Position(shown, "Scourge Abomination") < Position(shown, "Frostwyrm Whelp"),
		"Reborn boss bars: the boss, the awake lair guardian, then the elites on plates (" .. shown .. ")")
	Check(not string.find(shown, "Ironbound Guardian", 1, true), "Reborn boss bars: a guardian asleep in its lair has no bar")
	Check(string.find(shown, "42%", 1, true) ~= nil, "Reborn boss bars: a plate's share alone reads as a percentage")
	Check(SurvivorUI_BossBarsWantElites() == true, "Reborn boss bars: Survivor Plates keeps the client's plates for the elites")
	AZS_UNITS = { boss, { kind = "guardian", id = 4101, name = awake.name, hp = awake.hp, hpm = awake.hpm, state = 1 } }
	scene.Tick(0.1)
	Check(Count(Bars(), "Frostbrood Guardian") == 1, "Reborn boss bars: a guardian the game also lists has one bar")
	plates[1].id = "4101"
	plates[1].name = awake.name
	scene.Tick(0.1)
	Check(Count(Bars(), "Frostbrood Guardian") == 1, "Reborn boss bars: a plate of a listed unit adds no second bar")
	SurvivorUIDB.bossBarsElites = false
	scene.Tick(0.1)
	shown = Bars()
	Check(not string.find(shown, "Frostwyrm Whelp", 1, true) and SurvivorUI_BossBarsWantElites() == false,
		"Reborn boss bars: elites off lists none and leaves the plates to their own settings")
	SurvivorUIDB.bossBarsElites = true
	local reborn = AZS_RequestAbilities
	AZS_RequestAbilities, AZS_UNITS = nil, { boss }
	scene.Tick(0.1)
	shown = Bars()
	Check(string.find(shown, "Patchwerk", 1, true) and not string.find(shown, "Frostbrood", 1, true)
		and not string.find(shown, "Frostwyrm Whelp", 1, true),
		"original game: the boss bars list the game's units alone")
	AZS_RequestAbilities, AZS_API, SurvivorPlates_Elites = reborn, nil, nil
end

print(string.format("%d passed, %d failed", checks - failures, failures))
if failures > 0 then os.exit(1) end
