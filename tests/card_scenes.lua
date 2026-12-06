-- Classic card scenes for tests/card_scene.lua: AZS_CARDS-shaped hands with
-- the forecasts SurvivorUI_RebornDamage.Preview would return, worn gear for
-- the Shift comparison, and the interaction to show. Values are synthetic,
-- modelled on the wire shapes in the Session 033 to 037 captures; the zhCN
-- names and effect wording follow the native 0.8.3 content.
return function(locale)
	local zh = locale == "zhCN"
	local function T(en, cn) return zh and cn or en end
	local damage, cooldown = T("Damage", "伤害"), T("Cooldown reduction", "冷却缩减")
	local scenes = {}
	local function Scene(scene) table.insert(scenes, scene) end

	Scene({
		name = "spell-upgrades", label = T("Spell upgrades", "技能强化"), closeups = { 1, 3 },
		hand = { kind = "spell", bn = 3, cards = {
			{ key = "searing_pain", name = T("Searing Pain", "灼热之痛"), spell = 1, rarity = 3, rank = 6, new = 0,
				lines = "d34:86:120c23:10:31", icon = "Spell_Fire_SoulBurn" },
			{ key = "drain_life", name = T("Drain Life", "吸取生命"), spell = 2, rarity = 2, rank = 4, new = 0,
				lines = "d34:120:154", icon = "Spell_Shadow_LifeDrain02" },
			{ key = "demonic_knowledge", name = T("Demonic Knowledge", "恶魔知识"), spell = 3, rarity = 1, rank = 8, new = 0,
				lines = "d25:227:252c10:13:22t1:2:3", icon = "Spell_Shadow_ImprovedVampiricEmbrace" },
		} },
		forecasts = {
			{ unit = "projectile", before = 608, after = 719, extras = { { unit = "cooldown", code = "c", before = 1.4, after = 1.1 } } },
			{ unit = "channel", before = 3078, after = 3554 },
			{ unit = "demon", code = "d", before = 227, after = 252, extras = { { unit = "interval_reduction", code = "c",
				before = 13, after = 22, gain = 7, rate = 8.75, cap = { state = "overflow", value = 20, scope = "skill", effectiveBefore = 13,
				effectiveAfter = 20 } } } },
		},
	})
	Scene({
		name = "new-spells", label = T("New spells", "新技能"), closeups = { 2 },
		hand = { kind = "spell", bn = 2, sl = 3, slm = 6, cards = {
			{ key = "corruption", name = T("Corruption", "腐蚀术"), spell = 4, rarity = 0, rank = 1, new = 1,
				lines = "d18:0:18", icon = "Spell_Shadow_AbominationExplosion" },
			{ key = "rain_of_fire", name = T("Rain of Fire", "火焰之雨"), spell = 5, rarity = 4, rank = 1, new = 1,
				lines = "d65:0:65t2:0:2a20:0:20", icon = "Spell_Shadow_RainOfFire" },
			{ key = "hellfire", name = T("Hellfire", "地狱烈焰"), spell = 6, rarity = 2, rank = 1, new = 1,
				lines = "u34:0:34", icon = "Spell_Fire_Incinerate" },
		}, tips = {
			T("Corrupts the target, dealing shadow damage over 12 sec. Strikes 1 enemy.", "腐蚀目标，在12秒内造成暗影伤害。击中1个敌人。"),
			T("Calls down a rain of fire on the area around you, dealing fire damage to every enemy inside it every second for 6 sec.",
				"召唤火焰之雨降落在你周围的区域，在6秒内每秒对其中的所有敌人造成火焰伤害。"),
			T("Burns all nearby enemies every second while it lasts, and you with them.", "在持续时间内每秒灼烧附近的所有敌人，同时也灼烧你自己。"),
		} },
	})
	Scene({
		name = "hit-forecasts", label = T("Per-hit and acquisition forecasts", "单次命中与获取预测"), closeups = { 1, 2 },
		hand = { kind = "spell", bn = 0, sl = 4, slm = 6, cards = {
			{ key = "shadow_bolt", name = T("Shadow Bolt", "暗影箭"), spell = 686, rarity = 2, rank = 5, new = 0,
				lines = "d34:86:120", icon = "Spell_Shadow_ShadowBolt" },
			{ key = "soul_fire", name = T("Soul Fire", "灵魂之火"), spell = 6353, rarity = 3, rank = 1, new = 1,
				lines = "d46:0:46", icon = "Spell_Fire_Fireball02" },
			{ key = "demonic_knowledge", name = T("Demonic Knowledge", "恶魔知识"), spell = 3, rarity = 2, rank = 1, new = 1,
				lines = "d46:0:46", icon = "Spell_Shadow_ImprovedVampiricEmbrace" },
		}, tips = {
			nil,
			T("Hurls a ball of soul fire at the nearest enemy.", "向最近的敌人投掷一颗灵魂火球。"),
			T("Your demons deal more damage and attack faster.", "你的恶魔造成更多伤害，攻击更快。"),
		} },
		forecasts = {
			{ unit = "hit", before = 1032, after = 1221 },
			{ unit = "hit", after = 2140 },
			{ unit = "demon", before = 0, after = 46 },
		},
	})
	Scene({
		name = "jewelry-upgrades", label = T("Ring, trinket and amulet", "戒指、饰品与护符"), closeups = { 1, 2, 3 },
		gear = {
			{ slot = "ring", name = T("Band of Accuria", "埃库利亚指环"), rarity = 3, text = T("Damage +184.3%", "伤害+184.3%") },
			{ slot = "trinket", name = T("Mark of the Chosen", "天选者印记"), rarity = 2, text = T("Luck +41.4%", "幸运+41.4%") },
			{ slot = "amulet", name = T("Amulet of the Moon", "暗月护符"), rarity = 1, amount = 2,
				text = T("Cooldown -12% · Movement speed +8%", "冷却时间-12% · 移动速度+8%") },
		},
		hand = { kind = "jewel", bn = 3, cards = {
			{ mode = "grow", slot = "ring", rarity = 3, name = T("Band of Accuria", "埃库利亚指环"), icon = "INV_Jewelry_Ring_15",
				effect = T("Damage +10.3%", "伤害+10.3%"), detail = damage .. "=184.3%=194.6%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "new", slot = "trinket", rarity = 1, name = T("Talisman of Ephemeral Power", "短暂能量护符"), icon = "INV_Misc_StoneTablet_11",
				effect = T("Cooldown -14.7%", "冷却时间-14.7%"), detail = cooldown .. "=42.3%=57%=+",
				note = T("Takes a trinket slot · 1 2", "占用一个饰品栏位 · 1 2") },
			{ mode = "amulet", slot = "amulet", rarity = 1, name = T("Prestor's Talisman of Connivance", "普瑞斯托的诡计护符"),
				icon = "INV_Jewelry_Necklace_17", effect = T("Damage +16%, Critical chance +4%", "伤害+16%, 暴击几率+4%"),
				detail = damage .. "=73.9%=89.9%=+^" .. cooldown .. "=54.3%=42.3%=-^" .. T("Movement speed", "移动速度") .. "=8%=0%=-",
				note = T("Replaces Amulet of the Moon for good", "永久替换：暗月护符") },
		} },
		forecasts = { { unit = "direct", gain = 2.93, stat = "dmg", statBefore = 251, statAfter = 261.3 } },
		sheet = { dmg = 251, crit = 30, critd = 80, cdr = 40, xp = 18 },
	})
	Scene({
		name = "jewelry-special", label = T("Special effects and replacement", "特殊效果与替换"), closeups = { 1, 2, 3 },
		gear = {
			{ slot = "amulet", name = T("Amulet of the Moon", "暗月护符"), rarity = 1, amount = 2,
				text = T("Cooldown -12% · Movement speed +8%", "冷却时间-12% · 移动速度+8%") },
		},
		hand = { kind = "jewel", bn = 1, cards = {
			{ mode = "new", slot = "trinket", rarity = 1, name = T("Bloodlust Brooch", "嗜血胸针"), icon = "INV_Misc_Bone_08",
				effect = T("Every 120 sec, damage +163.8% for 20 sec, triggers automatically", "每120秒使你在20秒内伤害+163.8%, 自动触发"),
				note = T("Takes a trinket slot · 0 2", "占用一个饰品栏位 · 0 2") },
			{ mode = "amulet", slot = "amulet", rarity = 4, name = T("Eternal Talisman: Metamorphosis", "永恒护符: 恶魔变形"),
				icon = "Spell_Shadow_DemonForm",
				effect = T("Remakes: Metamorphosis, Duration +100%, Strength +60%, Cooldown -35%", "重塑：恶魔变形, 持续时间+100%, 强度+60%, 冷却时间-35%"),
				note = T("Replaces Amulet of the Moon for good", "永久替换：暗月护符") },
			{ mode = "empower", slot = "amulet", rarity = 1, name = T("Amulet of the Moon", "暗月护符"), icon = "INV_Jewelry_Amulet_03",
				effect = T("Cooldown -18%, Movement speed +12%", "冷却时间-18%, 移动速度+12%"),
				detail = cooldown .. "=12%=18%=+^" .. T("Movement speed", "移动速度") .. "=8%=12%=+",
				note = T("Empowers your amulet", "强化你的护符") },
		} },
		sheet = { dmg = 251, cdr = 40 },
	})
	Scene({
		name = "jewelry-critical", label = T("Critical, capped and missing forecasts", "暴击、上限与无预测"), closeups = { 1, 2, 3 },
		gear = {
			{ slot = "ring", name = T("Quick Strike Ring", "迅击之戒"), rarity = 0, text = T("Critical chance +18.9%", "暴击几率+18.9%") },
			{ slot = "trinket", name = T("Hand of Justice", "正义之手"), rarity = 1, text = T("Critical damage +35.5%", "暴击伤害+35.5%") },
			{ slot = "ring", name = T("Band of Accuria", "埃库利亚指环"), rarity = 3, text = T("Damage +25.5%", "伤害+25.5%") },
		},
		hand = { kind = "jewel", bn = 0, cards = {
			{ mode = "grow", slot = "ring", rarity = 0, name = T("Quick Strike Ring", "迅击之戒"), icon = "INV_Jewelry_Ring_07",
				effect = T("Critical chance +4%", "暴击几率+4%"), detail = T("Critical chance", "暴击几率") .. "=18.9%=22.9%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "grow", slot = "trinket", rarity = 2, name = T("Hand of Justice", "正义之手"), icon = "INV_Jewelry_Talisman_01",
				effect = T("Critical damage +35.5%", "暴击伤害+35.5%"), detail = T("Critical damage", "暴击伤害") .. "=100%=100%==",
				note = T("Improves your worn trinket", "强化你佩戴的饰品") },
			{ mode = "grow", slot = "ring", rarity = 1, name = T("Band of Accuria", "埃库利亚指环"), icon = "INV_Jewelry_Ring_15",
				effect = T("Damage +22%", "伤害+22%"), detail = damage .. "=25.5%=47.5%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
		} },
		forecasts = { { unit = "expected", gain = 1.84, stat = "crit", statBefore = 40, statAfter = 44 } },
		sheet = { dmg = 120, crit = 40, critd = 100 },
	})
	Scene({
		name = "cap-states", label = T("Critical chance cap states", "暴击几率上限状态"), closeups = { 1, 2 },
		gear = {
			{ slot = "ring", name = T("Quick Strike Ring", "迅击之戒"), rarity = 0, text = T("Critical chance +18.9%", "暴击几率+18.9%") },
			{ slot = "trinket", name = T("Hand of Justice", "正义之手"), rarity = 1, text = T("Critical chance +6%", "暴击几率+6%") },
		},
		hand = { kind = "jewel", bn = 0, cards = {
			{ mode = "grow", slot = "ring", rarity = 0, name = T("Quick Strike Ring", "迅击之戒"), icon = "INV_Jewelry_Ring_07",
				effect = T("Critical chance +4%", "暴击几率+4%"), detail = T("Critical chance", "暴击几率") .. "=18.9%=22.9%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "grow", slot = "trinket", rarity = 1, name = T("Hand of Justice", "正义之手"), icon = "INV_Jewelry_Talisman_01",
				effect = T("Critical chance +3%", "暴击几率+3%"), detail = T("Critical chance", "暴击几率") .. "=6%=9%=+",
				note = T("Improves your worn trinket", "强化你佩戴的饰品") },
		} },
		forecasts = {
			{ unit = "expected", gain = 0, verifiedZero = true, stat = "crit", statBefore = 100, statAfter = 100,
				cap = { state = "item_growth_no_gain", value = 100, scope = "character" } },
			{ unit = "expected", gain = 1.27, stat = "crit", statBefore = 97, statAfter = 100,
				cap = { state = "reaches_cap", value = 100, scope = "character" } },
		},
		sheet = { crit = 100, critd = 80 },
	})
	-- Payload shapes of the forecast provider's regressions (RebornDamage.lua).
	Scene({
		name = "scheduling", label = T("Cooldown, cast rate and growth", "冷却、施放频率与成长"), closeups = { 1 },
		gear = {
			{ slot = "ring", name = T("Quick Strike Ring", "迅击之戒"), rarity = 0, text = T("Cooldown -18.9%", "冷却时间-18.9%") },
			{ slot = "trinket", name = T("Insignia of the Horde", "部落徽记"), rarity = 0, text = T("Experience +18%", "经验值+18%") },
		},
		hand = { kind = "spell", bn = 0, cards = {
			{ key = "metamorphosis", name = T("Metamorphosis", "恶魔变形"), spell = 47241, rarity = 2, rank = 4, new = 0,
				lines = "d34:60:94c13:10:22", icon = "Spell_Shadow_DemonForm" },
		} },
		forecasts = {
			{ unit = "cooldown", code = "c", before = 24.9, after = 21.6,
				extras = { { unit = "frequency", gain = 15.28 }, { unit = "coverage", before = 0.482, after = 0.556 } } },
		},
	})
	Scene({
		name = "growth-jewelry", label = T("Cooldown and experience jewelry", "冷却与经验首饰"), closeups = { 1, 2 },
		gear = {
			{ slot = "ring", name = T("Quick Strike Ring", "迅击之戒"), rarity = 0, text = T("Cooldown -18.9%", "冷却时间-18.9%") },
			{ slot = "trinket", name = T("Insignia of the Horde", "部落徽记"), rarity = 0, text = T("Experience +18%", "经验值+18%") },
		},
		hand = { kind = "jewel", bn = 0, cards = {
			{ mode = "grow", slot = "ring", rarity = 0, name = T("Quick Strike Ring", "迅击之戒"), icon = "INV_Jewelry_Ring_07",
				effect = T("Cooldown -8.3%", "冷却时间-8.3%"), detail = cooldown .. "=18.9%=27.2%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "grow", slot = "trinket", rarity = 0, name = T("Insignia of the Horde", "部落徽记"), icon = "INV_Jewelry_Talisman_04",
				effect = T("Experience +8.4%", "经验值+8.4%"), detail = T("Experience", "经验值") .. "=18%=26.4%=+",
				note = T("Improves your worn trinket", "强化你佩戴的饰品") },
		} },
		forecasts = {
			{ unit = "frequency", stat = "cdr", statBefore = 40, statAfter = 48.3, gain = 16.05, label = cooldown,
				cap = { state = "effective", value = 80, scope = "character", effectiveBefore = 40, effectiveAfter = 48.3 } },
			{ unit = "xp", stat = "xp", statBefore = 18, statAfter = 26.4, gain = 7.12, label = T("Experience", "经验值") },
		},
		sheet = { cdr = 40, xp = 18 },
	})
	Scene({
		name = "multi-affix", label = T("Multi-affix and long names", "多词条与长名称"), closeups = { 1, 2 },
		hand = { kind = "jewel", bn = 2, cards = {
			{ mode = "new", slot = "ring", rarity = 1, name = T("Archimonde's Ring of Reckoning, the Final Accounting", "阿基米蒂罗斯的清算之戒"),
				icon = "INV_Jewelry_Ring_36",
				effect = T("Damage reduction +5.8%, Max health +23.2%, Movement speed +8%, Luck +10%",
					"伤害减免+5.8%, 最大生命值+23.2%, 移动速度+8%, 幸运+10%"),
				note = T("Takes a ring slot · 1 2", "占用一个戒指栏位 · 1 2") },
			{ mode = "new", slot = "trinket", rarity = 4, name = T("Star of Mystaria", "米斯特拉之星"), icon = "INV_Jewelry_Talisman_10",
				effect = T("Max health +47.5%, Damage reduction +7.6%", "最大生命值+47.5%, 伤害减免+7.6%"),
				note = T("Takes a trinket slot · 0 2", "占用一个饰品栏位 · 0 2") },
			{ mode = "new", slot = "ring", rarity = 3, name = T("Signet of Malediction", "诅咒之印"), icon = "INV_Jewelry_Ring_44",
				effect = T("Your damage over time spells tick 36% faster", "你的持续伤害法术生效速度加快36%"),
				note = T("Takes a ring slot · 0 2", "占用一个戒指栏位 · 0 2") },
		} },
	})
	Scene({
		name = "cooldown-cards", label = T("Cooldown cards and the floor", "冷却卡与冷却下限"), closeups = { 1, 2 },
		sheet = { dmg = 120, cdr = 40 },
		hand = { kind = "spell", bn = 0, cards = {
			{ key = "searing_pain", name = T("Searing Pain", "灼热之痛"), spell = 1, rarity = 4, rank = 12, new = 0,
				lines = "c23:31:47", icon = "Spell_Fire_SoulBurn" },
			{ key = "searing_pain", name = T("Searing Pain", "灼热之痛"), spell = 1, rarity = 4, rank = 14, new = 0,
				lines = "c23:60:69", icon = "Spell_Fire_SoulBurn" },
			{ key = "metamorphosis", name = T("Metamorphosis", "恶魔变形"), spell = 47241, rarity = 2, rank = 4, new = 0,
				lines = "c13:10:22", icon = "Spell_Shadow_DemonForm" },
		} },
	})
	-- Session 047-051 descriptions (Reborn 0.8.13, mage): each interval and coverage without and
	-- with Icy Veins, which holds Pyroblast at its 1.4 s floor; a ground spell's seconds and yards
	-- and the damage its longer duration adds; a shield's share.
	local veins = { key = "icy_veins", coverage = 1 }
	local function During(values)
		for name, value in pairs(veins) do values[name] = values[name] == nil and value or values[name] end
		return values
	end
	Scene({
		name = "spell-effects", label = T("Haste, area, duration and absorb", "加速、范围、持续时间与吸收"), closeups = { 1, 2, 3, 4 },
		sheet = { dmg = 120, cdr = 30 },
		hand = { kind = "spell", bn = 0, cards = {
			{ key = "pyroblast", name = T("Pyroblast", "炎爆术"), spell = 11366, rarity = 2, rank = 11, new = 0,
				lines = "c13:51:57", icon = "Spell_Fire_Fireball02" },
			{ key = "blizzard", name = T("Blizzard", "暴风雪"), spell = 10, rarity = 4, rank = 6, new = 0,
				lines = "u60:40:100a50:35:85", icon = "Spell_Frost_IceStorm" },
			{ key = "ice_barrier", name = T("Ice Barrier", "寒冰护体"), spell = 11426, rarity = 4, rank = 2, new = 0,
				lines = "b28:12:40c13:0:13", icon = "Spell_Ice_Lament" },
			{ key = "arcane_power", name = T("Arcane Power", "奥术强化"), spell = 12042, rarity = 2, rank = 2, new = 0,
				lines = "u30:0:30", icon = "Spell_Nature_Lightning" },
		} },
		forecasts = {
			{ unit = "cooldown", code = "c", before = 2.3, after = 2, hasted = During({ before = 1.4, after = 1.4 }) },
			{ unit = "duration", code = "u", before = 9.8, after = 14, extras = { { unit = "radius", code = "a", before = 12, after = 17 } } },
			{ unit = "absorb", code = "b", before = 50, after = 63, extras = { { unit = "cooldown", code = "c", before = 11, after = 9.6,
				hasted = During({ before = 6.6, after = 5.7 }) } } },
			{ unit = "duration", code = "u", before = 12, after = 15.6, extras = {
				{ unit = "cooldown", code = "u", before = 18.2, after = 18.2, hasted = During({ before = 10.9, after = 10.9 }) },
				{ unit = "coverage", code = "u", before = 12 / 18.2, after = 15.6 / 18.2, hasted = { key = "icy_veins", before = 1, after = 1 } } } },
		},
		cooldownGains = { pyroblast = { 13.97, false, { key = "icy_veins", gain = 0, floored = true, coverage = 1 } }, ice_barrier = {} },
		durationGains = { blizzard = 42.86 },
	})
	Scene({
		name = "haste-even", label = T("Haste above the floor", "加速未到下限"), closeups = { 1 },
		sheet = { dmg = 120, cdr = 30 },
		hand = { kind = "spell", bn = 0, cards = {
			{ key = "pyroblast", name = T("Pyroblast", "炎爆术"), spell = 11366, rarity = 1, rank = 10, new = 0,
				lines = "c10:34:41", icon = "Spell_Fire_Fireball02" },
		} },
		forecasts = {
			{ unit = "cooldown", code = "c", before = 3.67, after = 3.3, hasted = During({ before = 2.2, after = 2 }) },
		},
		cooldownGains = { pyroblast = { 11.11, false, { key = "icy_veins", gain = 11.11, floored = false, coverage = 1 } } },
	})
	Scene({
		name = "large-values", label = T("Large Endless values", "无尽模式大数值"), closeups = { 1, 2 },
		hand = { kind = "spell", bn = 0, cards = {
			{ key = "demonic_knowledge", name = T("Demonic Knowledge", "恶魔知识"), spell = 3, rarity = 4, rank = 31, new = 0,
				lines = "d65:1234567:1234632c23:62:71", icon = "Spell_Shadow_ImprovedVampiricEmbrace" },
			{ key = "searing_pain", name = T("Searing Pain", "灼热之痛"), spell = 1, rarity = 4, rank = 24, new = 0,
				lines = "d65:98765:98830", icon = "Spell_Fire_SoulBurn" },
			{ key = "drain_life", name = T("Drain Life", "吸取生命"), spell = 2, rarity = 3, rank = 19, new = 0,
				lines = "d46:45210:45256", icon = "Spell_Shadow_LifeDrain02" },
		} },
		forecasts = {
			{ unit = "demon", before = 1234567, after = 1234632 },
			{ unit = "projectile", before = 1876543210, after = 1877776967 },
		},
	})
	-- Wire shapes from Sessions 033 and 037: an empower that starts with the
	-- amulet's rank, a growth whose total includes the amulet, a remade spell
	-- with no amulet worn, and a rounded cooldown line with the card value hint.
	Scene({
		name = "recorded-wire", label = T("Recorded wire shapes", "录制数据形状"), closeups = { 1, 2, 3, 4 },
		gear = {
			{ slot = "trinket", name = T("Mark of the Chosen", "天选者印记"), rarity = 2, text = T("Luck +67.1%", "幸运+67.1%") },
			{ slot = "ring", name = T("Quick Strike Ring", "迅击之戒"), rarity = 0, text = T("Cooldown -27.2%", "冷却时间-27.2%") },
		},
		hand = { kind = "jewel", bn = 1, cards = {
			{ mode = "empower", slot = "amulet", rarity = 0, name = T("Pristine Enchanted South Seas Kelp", "原始的附魔南海海藻"),
				icon = "INV_Misc_Herb_Seaweed", effect = T("Luck +48%, Gold +40%", "幸运+48%, 金币+40%"),
				detail = T("Rank", "等级") .. "=1=2=+^" .. T("Gold", "金币") .. "=25%=40%=+^" .. T("Luck", "幸运") .. "=78.1%=96.1%=+",
				note = T("Empowers your worn amulet", "强化你佩戴的护符") },
			{ mode = "grow", slot = "trinket", rarity = 2, name = T("Mark of the Chosen", "天选者印记"), icon = "INV_Jewelry_Talisman_08",
				effect = T("Luck +2.2%", "幸运+2.2%"), detail = T("Luck", "幸运") .. "=115.1%=117.3%=+",
				note = T("Improves your worn trinket", "强化你佩戴的饰品") },
			{ mode = "amulet", slot = "amulet", rarity = 4, name = T("Stormcaller's Talisman: Searing Pain", "风暴召唤者护符: 灼热之痛"),
				icon = "INV_Jewelry_Necklace_AhnQiraj_02",
				effect = T("Remakes: Searing Pain, Targets +4, Damage +20%, 30% chance to strike again",
					"重塑：灼热之痛, 目标+4, 伤害+20%, 30%几率再次攻击"),
				note = T("You can only wear one amulet", "你一次只能佩戴一个护符") },
			{ mode = "new", slot = "trinket", rarity = 1, name = T("Talisman of Ephemeral Power", "短暂能量护符"), icon = "INV_Misc_StoneTablet_11",
				effect = T("Cooldown -16.4%", "冷却时间-16.4%"), detail = cooldown .. "=42.3%=58.6%=+",
				note = T("Takes a trinket slot · 1 2", "占用一个饰品栏位 · 1 2") },
		} },
		hints = { [4] = T("Cooldown reduction preview +16.3 pp · 11.4 pp to cap", "冷却缩减预览 +16.3 个百分点 · 距上限 11.4 个百分点") },
	})
	-- Session 035 replacements of the worn kelp, and an amulet offered with none worn.
	local kelp = { slot = "amulet", name = T("Pristine Enchanted South Seas Kelp", "原始的附魔南海海藻"), rarity = 0, amount = 6,
		text = T("Luck +69.3% · Gold +57.9%", "幸运+69.3% · 金币+57.9%") }
	local replaces = T("Replaces Pristine Enchanted South Seas Kelp for good", "永久替换：原始的附魔南海海藻")
	Scene({
		name = "recorded-replacement", label = T("Recorded replacements", "录制的替换"), closeups = { 1, 2, 3 },
		gear = { kelp },
		hand = { kind = "jewel", bn = 1, cards = {
			{ mode = "amulet", slot = "amulet", rarity = 1, name = T("Prestor's Talisman of Connivance", "普瑞斯托的诡计护符"),
				icon = "INV_Jewelry_Necklace_17", effect = T("Damage +16%, Critical chance +4%", "伤害+16%, 暴击几率+4%"),
				detail = damage .. "=296.2%=312.2%=+^" .. T("Critical chance", "暴击几率") .. "=47.1%=51.1%=+^"
					.. T("Gold", "金币") .. "=57.9%=0%=-^" .. T("Luck", "幸运") .. "=138.7%=69.3%=-", note = replaces },
			{ mode = "amulet", slot = "amulet", rarity = 2, name = T("Medallion of Steadfast Might", "坚定之力勋章"),
				icon = "INV_Jewelry_Amulet_07",
				effect = T("Damage reduction +10%, Max health +15%, Melee attackers take 100% of their attack's damage",
					"伤害减免+10%, 最大生命值+15%, 近战攻击者受到其攻击100%的伤害"),
				detail = T("Gold", "金币") .. "=50.5%=0%=-^" .. T("Luck", "幸运") .. "=129.9%=69.3%=-", note = replaces },
			{ mode = "new", slot = "trinket", rarity = 0, name = T("Talisman of Ephemeral Power", "短暂能量护符"), icon = "INV_Misc_StoneTablet_11",
				effect = T("Cooldown -7.4%", "冷却时间-7.4%"), detail = cooldown .. "=35%=42.3%=+",
				note = T("Takes a trinket slot · 1 2", "占用一个饰品栏位 · 1 2") },
		} },
	})
	Scene({
		name = "recorded-acquisition", label = T("Amulet with none worn", "未佩戴护符时的护符"), closeups = { 1 },
		hand = { kind = "jewel", bn = 0, cards = {
			{ mode = "amulet", slot = "amulet", rarity = 2, name = T("Eye of Hakkar", "哈卡之眼"), icon = "INV_Jewelry_Necklace_19",
				effect = T("Critical chance +4.8%, Critical strikes burn for 80% extra damage over 4 sec",
					"暴击几率+4.8%, 暴击在4秒内额外造成80%的燃烧伤害"),
				note = T("You can only wear one amulet", "你一次只能佩戴一个护符") },
		} },
		sheet = { crit = 40 },
	})
	-- Session 038 seq 1600 and 1346 (images 7 to 10 of the 2026-11-30 feedback): a damage ring,
	-- a cooldown ring with the hero already at the 80% cap, and an amulet replacement losing Luck.
	Scene({
		name = "recorded-caps", label = T("Recorded cap waste and losses", "录制的上限浪费与损失"), closeups = { 1, 2, 3 },
		gear = { kelp },
		hand = { kind = "jewel", bn = 0, cards = {
			{ mode = "grow", slot = "ring", rarity = 2, name = T("Band of Accuria", "埃库利亚指环"), icon = "INV_Jewelry_Ring_15",
				effect = T("Damage +20.7%", "伤害+20.7%"), detail = damage .. "=196.5%=217.2%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "grow", slot = "ring", rarity = 0, name = T("Quick Strike Ring", "迅击之戒"), icon = "INV_Jewelry_Ring_07",
				effect = T("Cooldown -8.3%", "冷却时间-8.3%"), detail = cooldown .. "=32.4%=40.7%=+",
				note = T("Improves your worn ring", "强化你佩戴的戒指") },
			{ mode = "amulet", slot = "amulet", rarity = 3, name = T("Vek'nilash's Talisman", "维克尼拉斯的护符"),
				icon = "INV_Jewelry_Necklace_AhnQiraj_01", effect = T("All spell targets +1, Damage +5%", "所有法术目标+1, 伤害+5%"),
				detail = damage .. "=86.1%=91.1%=+^" .. T("Gold", "金币") .. "=50.5%=0%=-^" .. T("Luck", "幸运") .. "=128.6%=68%=-",
				note = replaces },
		} },
		forecasts = {
			{ unit = "direct", gain = 5.69, stat = "dmg", statBefore = 264, statAfter = 284.7 },
			{ unit = "frequency", gain = 0, verifiedZero = true, stat = "cdr", statBefore = 80, statAfter = 80,
				label = cooldown, cap = { state = "item_growth_no_gain", value = 80, scope = "character", effectiveBefore = 80, effectiveAfter = 80 } },
		},
		luck = { [3] = { label = T("Luck", "幸运"), luckBefore = 169, luckAfter = 108.4, legendaryBefore = 17.9, legendaryAfter = 10.81 } },
		sheet = { dmg = 264, crit = 20, critd = 80, cdr = 80, xp = 57 },
	})
	Scene({
		name = "shift-compare", label = T("Shift comparison with hover", "按住 Shift 比较并悬停"), base = "jewelry-upgrades",
		shift = true, hover = 2, closeups = {},
	})
	Scene({
		name = "capped-loss", label = T("Losing cooldown at the cap", "上限处失去冷却"), base = "jewelry-upgrades", closeups = {},
		sheet = { dmg = 251, crit = 30, critd = 80, cdr = 80, xp = 18 },
	})
	Scene({
		name = "forecast-hover", label = T("Forecast hover", "预测悬停"), base = "jewelry-upgrades", hover = 1, closeups = {},
	})

	local byName = {}
	for _, scene in ipairs(scenes) do byName[scene.name] = scene end
	for _, scene in ipairs(scenes) do
		local base = scene.base and byName[scene.base]
		if base then
			scene.hand, scene.gear, scene.forecasts = base.hand, base.gear, base.forecasts
			scene.sheet = scene.sheet or base.sheet
		end
	end
	return scenes, byName
end
