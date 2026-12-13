-- In-run HUD scenes for tests/hud_scene.lua: native state in the shapes of
-- the recorded AZSRUN, AZSZONE, AZSSCHED, AZSUNITS, AZSLAIRS and AZSRIFT lines
-- (Sessions 033 to 037), with synthetic values, and a Warlock build whose
-- AZSABILITIES, AZSSPELLS, AZSSPELLTIP and AZSGEAR lines are sanitized from
-- Session 037 (tests/fixtures/hud_warlock_build.lua). `db` adds saved settings
-- for that scene only; `before` is a scene shown first in the same session (a
-- Campaign before Endless), after its own `before`; `hover` is the key of a
-- Build row whose tooltip the scene shows.
return function(locale)
	local zh = locale == "zhCN"
	local function T(en, cn) return zh and cn or en end
	local function Copy(source, changes)
		local out = {}
		for key, value in pairs(source) do out[key] = value end
		for key, value in pairs(changes or {}) do out[key] = value end
		return out
	end
	local zone = { zname = T("Borean Tundra", "北风苔原"), zsub = T("Warsong Hold", "战歌要塞"), rname = T("Human", "人类"),
		cname = T("Warlock", "术士"), class = "warlock", hero = "Testhero", heroic = 2, diff = 3, len = 1200, bt = 5,
		run = "azs:r0a1b2c3d" }
	local Build = dofile("tests/fixtures/hud_warlock_build.lua")
	local campaignBuild, lateBuild, endlessBuild = Build(locale, "campaign"), Build(locale, "late"), Build(locale, "endless")
	local bosses = {
		T("High Warlord Naj'entus", "高阶督军纳因图斯"), T("Patchwerk", "帕奇维克"), T("Lord Kazzak", "卡扎克"),
		T("Grand Widow Faerlina", "黑女巫法琳娜"), T("Kel'Thuzad", "克尔苏加德"),
	}
	local function Schedule(dead, up)
		local rows = {}
		for index, name in ipairs(bosses) do
			local state = index <= dead and "dead" or index == up and "up" or "due"
			table.insert(rows, { index = index, at = 240 * index, name = name, final = index == 5 and 1 or 0, state = state })
		end
		return rows
	end
	local run = { bk = 2, bo = 0, bs = 2, bt = 5, ca = 3, cache = 119, chest = 119, ck = 3, dealt = 10764979, ek = 15, el = 2,
		ela = 0, en = 11, endl = 0, endless = 0, enm = 120, fin = 1200, ga = 0, ge = 757, gk = 4, gold = 799, gt = 757, gu = 4,
		hp = 794, hpm = 794, hunt = "6,15", kills = 618, lairs = 4, left = 835, lives = 1, lvl = 21, nb = -1, nbc = 3,
		nbin = -1, nbm = "rift", nbn = bosses[3], nbs = "known", pf = 4.96, ph = "playing", rift = 62, rr = 0, rrc = 100,
		sh = 0, sl = 4, taken = 2880, target = 1320, won = 0, xp = 183, xpn = 225, px = 1000, py = 2000 }
	-- World yards (x north, y west), as AZSLAIRS sends them: 119 and 65 yards off.
	local lairs = {
		{ index = 1, id = 0, left = 34, name = "", state = "empty", x = 1080, y = 2120 },
		{ index = 2, id = 4101, left = 0, name = T("Frostbrood Guardian", "霜翼守护者"), state = "awake", x = 940, y = 1900 },
		{ index = 3, id = 0, left = 0, name = T("Ironbound Guardian", "铁缚守护者"), state = "asleep", x = 1100, y = 1940 },
		{ index = 4, id = 0, left = 0, name = "", state = "slain", x = 960, y = 2050 },
	}
	local elites = {
		{ kind = "elite", id = 3001, name = T("Scourge Abomination", "天灾憎恶"), hp = 81234, hpm = 120000 },
		{ kind = "elite", id = 3002, name = T("Frostwyrm Whelp", "冰霜幼龙"), hp = 40210, hpm = 96000 },
		{ kind = "elite", id = 3003, name = T("Vrykul Berserker", "维库狂战士"), hp = 120000, hpm = 120000 },
	}
	local guardian = { kind = "guardian", id = 4101, name = lairs[2].name, hp = 3150000, hpm = 4800000 }
	local stats = { luck = 1.09, dmg = 251, crit = 40, critd = 221 }

	local scenes = {}
	local function Scene(scene) table.insert(scenes, scene) end
	Scene({ name = "campaign", label = T("Campaign with elites", "战役与精英"), phase = "playing", time = 365,
		run = run, zone = zone, schedule = Schedule(2), lairs = lairs, stats = stats, build = campaignBuild,
		units = { elites[1], elites[2], elites[3] }, rift = { got = 4, need = 4, st = "sealed", m = "" } })
	Scene({ name = "bosses", label = T("Boss, Rift boss and guardian with Boss Bars on", "首领、裂隙首领与守护者（开启首领血条）"),
		phase = "playing", time = 742, db = { bossBars = true },
		run = Copy(run, { nbs = "up", nbm = "time", nb = -1, bs = 3, kills = 1408, lvl = 27, left = 458 }),
		zone = zone, schedule = Schedule(2, 3), lairs = lairs, stats = stats, build = lateBuild,
		units = { { kind = "boss", id = 2001, name = bosses[3], hp = 18400000, hpm = 26000000 },
			{ kind = "rift", id = 2563, name = T("Gluth", "格拉斯"), hp = 9263120, hpm = 13263120 }, guardian, elites[1] },
		rift = { got = 4, need = 4, st = "boss", m = "" } })
	Scene(Copy(scenes[table.getn(scenes)], { name = "build-hover", hover = "demonic_knowledge",
		label = T("Late-game Warlock build, class passive hovered", "后期术士构筑，悬停职业被动") }))
	local victorySchedule = Schedule(3, 4)
	victorySchedule[5].state = "dead"
	Scene({ name = "victory", label = T("Campaign victory, one boss unresolved", "战役胜利，一名首领未结算"), phase = "victory", time = 1200,
		run = Copy(run, { won = 1, ph = "victory", bs = 4, bk = 4, nbs = "none", nbm = "", nb = -1, left = 0, lvl = 34, kills = 2671 }),
		zone = zone, schedule = victorySchedule, lairs = lairs, stats = stats, build = lateBuild,
		units = { { kind = "boss", id = 2004, name = bosses[4], hp = 4100000, hpm = 31000000 } },
		rift = { got = 4, need = 4, st = "done", m = "" } })
	local victory = scenes[table.getn(scenes)]
	Scene({ name = "endless-start", label = T("Campaign to Endless", "战役转入无尽"), phase = "playing", time = 1206, before = victory,
		run = Copy(run, { endl = 1, endless = 1, won = 1, bs = 4, bk = 4, nbs = "unknown", nbm = "time", nb = 54, nbat = 1260,
			nbn = "", left = 0, lvl = 34, kills = 2702, ek = 0, en = 0, gk = 6 }),
		zone = zone, schedule = victorySchedule, lairs = lairs, stats = stats, build = lateBuild, units = { elites[2] },
		rift = { got = 0, need = 4, st = "wait", m = "" },
		-- Session 038's curse texts: the server's Russian acquisition, its hex, and an instant horde.
		banners = { { id = 192, kind = "curse", boss = false, name = "",
			text = "Проклятие тяготеет над тобой: ты получаешь на 40% больше урона (20 с)!", time = 50 },
			{ id = 165, kind = "curse", boss = false, name = "", text = "诅咒降临：怪潮蜂拥而至！", time = 51 } },
		hexes = { { key = "frailty", ["until"] = 1224, secs = 20, pct = 40 } } })
	Scene({ name = "endless-late", label = T("Long Endless run", "长时间无尽"), phase = "playing", time = 4012,
		before = scenes[table.getn(scenes)],
		run = Copy(run, { endl = 1, endless = 1, won = 1, bs = 4, bk = 27, ek = 23, en = 23, nbs = "unknown", nbm = "time", nb = 47,
			nbat = 4058, nbn = "", left = 0, lvl = 112, kills = 48211, gk = 57, dealt = 987654321098, gold = 1843920, ge = 2210400, taken = 4421093,
			hp = 21840, hpm = 25500 }),
		zone = zone, schedule = victorySchedule, lairs = lairs, stats = { luck = 3.8, dmg = 8423, crit = 100, critd = 912 },
		build = endlessBuild,
		units = { { kind = "boss", id = 2101, name = T("Endless Kel'Thuzad", "无尽克尔苏加德"), hp = 98765432109, hpm = 123456789012 },
			elites[1], elites[2] },
		rift = { got = 1, need = 4, st = "wait", m = "" } })
	Scene({ name = "paused", label = T("Paused with addon windows", "暂停并打开插件窗口"), phase = "paused", time = 742,
		popups = true, run = Copy(run, { ph = "paused" }), zone = zone, schedule = Schedule(2), lairs = lairs, stats = stats,
		build = lateBuild,
		units = { elites[1] }, rift = { got = 2, need = 4, st = "wait", m = "" } })
	Scene({ name = "party", label = T("Co-op party with shields", "合作队伍与护盾"), phase = "playing", time = 400,
		run = Copy(run, { sh = 240 }), zone = zone, schedule = Schedule(1), lairs = lairs, stats = stats, build = campaignBuild,
		units = {}, rift = { got = 1, need = 4, st = "wait", m = "" },
		party = {
			{ name = T("Lightwarden", "圣光守望"), class = "PRIEST", className = T("Priest", "牧师"), hp = 610, hpm = 900, shield = 260 },
			{ name = T("Ironhide", "铁皮"), class = "WARRIOR", className = T("Warrior", "战士"), hp = 1180, hpm = 1200, shield = 300 },
			{ name = T("Frostwind", "霜风"), class = "MAGE", className = T("Mage", "法师"), hp = 420, hpm = 700, shield = 0 },
		} })
	-- The Stats panel on, the hero with Multi-Strike (the game's 0.8.17). Placed
	-- lower than its first place, where at +2 text it meets the XP bar's odds
	-- column (a clash of the two defaults, apart from this scene's subject).
	Scene({ name = "stats", label = T("Stats panel with Multi-Strike", "属性面板与多重打击"), phase = "playing", time = 400,
		db = { statsPanel = true, statsLeft = 256, statsTop = 560 }, characterPane = true,
		run = run, zone = zone, schedule = Schedule(1), lairs = lairs, build = campaignBuild, units = {},
		rift = { got = 1, need = 4, st = "wait", m = "" },
		stats = { crit = 0.4, cm = 2.21, dmg = 2.51, cd = 0.62, echo = 0.35, gecho = 0.1, multi = 1.4, gmulti = 0.4,
			hp = 794, reg = 4.2, lch = 0.012, arm = 0.31, heal = 3, thn = 0, liv = 1, area = 1.45, cnt = 2, pick = 9,
			spd = 1.2, xp = 1.3, gold = 1.25, luck = 1.09, bp = 0.1, dots = 1, doth = 0, big = 0, exe = 0, cc = 0,
			dotd = 0, shd = 0, auto = 0, pet = 0 } })

	local byName = {}
	for _, scene in ipairs(scenes) do byName[scene.name] = scene end
	return scenes, byName
end
