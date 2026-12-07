-- Loads the production Classic card skin (CardsNotice.lua) over the native
-- 0.8.3 card stand-in on the host frame stand-in, and shows the scenes from
-- tests/card_scenes.lua. Used by tests/test_card_layout.lua and
-- tests/render_cards.lua. Run from the repository root.
-- Simulated: native Cards.lua (tests/support/native_cards.lua), GameTooltip,
-- glyph metrics (shipped Noto fonts), SurvivorUI_RebornCardCapLines (passes
-- text through), the forecast provider's Preview (scene values) and the
-- native character sheet and caps (scene values; Reborn 0.8.4 caps by default), a
-- scene's stated cooldown and duration gains (SurvivorUI_RebornDamage), spell key names
-- and the native ability snapshot's names (SurvivorUI_RebornProgression).
table.getn = table.getn or function(t) return #t end
unpack = unpack or table.unpack
math.mod = math.mod or math.fmod

return function(options)
	local locale, bump = options.locale or "enUS", options.bump or 0
	local Frames = dofile("tests/support/frames.lua").Install()
	Frames.UseFontMetrics(locale)
	if locale == "zhCN" then dofile("SurvivorUI/Locale_zh.lua") end
	local words = locale == "zhCN" and SurvivorUI_WORDS and SurvivorUI_WORDS.zh or {}
	SurvivorUI_T = function(text) return words[text] or text end
	SurvivorUI_TF = function(text, ...)
		local out, values = SurvivorUI_T(text), { ... }
		for index = 1, 4 do
			out = string.gsub(out, "{" .. index .. "}", function() return tostring(values[index]) end)
		end
		return out
	end
	SurvivorUI_Language = function() return locale == "zhCN" and "zh" or "en" end
	SurvivorUI_FONT = "SurvivorUI font"
	SurvivorUI_FONT_BUMP = bump
	SurvivorUIDB = {}
	SurvivorUI_RebornActive = function() return true end
	SurvivorUI_RebornCardCapLines = function(_, text) return text end
	getglobal = function(name) return _G[name] end
	hooksecurefunc = function(target, method, hook)
		if type(target) == "string" then target, method, hook = _G, target, method end
		local original = target[method]
		target[method] = function(...)
			local results = { original(...) }
			hook(...)
			return unpack(results)
		end
	end
	local mouse
	MouseIsOver = function(frame) return frame == mouse end

	local native = dofile("tests/support/native_cards.lua")(Frames, locale)
	GameTooltip = dofile("tests/support/tooltip.lua")()
	local forecasts, hints, luck = {}, {}, {}
	SurvivorUI_RebornLuckOffer = function(hand, offer)
		for slot, card in ipairs(hand.cards) do
			if card == offer then return luck[slot] end
		end
	end
	SurvivorUI_RebornAnalysis = {
		WantsCardHints = function() return next(hints) ~= nil end,
		CardText = function(slot) return hints[slot] end,
	}
	dofile("SurvivorUI/RebornAnalysisModel.lua")
	SurvivorUI_RebornRegisterReset = function() end
	dofile("SurvivorUI/RebornSpellReference.lua")
	dofile("SurvivorUI/RebornDamage.lua")
	SurvivorUI_RebornDamage.Preview = function(hand, offer)
		for slot, card in ipairs(hand.cards) do
			if card == offer then return forecasts[slot] end
		end
	end
	local cooldownGain, gains, lasting = SurvivorUI_RebornDamage.CooldownGain, nil, nil
	SurvivorUI_RebornDamage.CooldownGain = function(card, ...)
		local stated = gains and type(card) == "table" and gains[card.key]
		if stated then return stated[1], stated[2], stated[3] end
		return cooldownGain(card, ...)
	end
	SurvivorUI_RebornDamage.DurationGain = function(card) return lasting and lasting[card.key] end
	-- BuildList.lua names keys in English and Locale.lua has no native name for Icy Veins;
	-- the native ability snapshot (RebornProgression.lua) carries the client's.
	SurvivorUI_SpellKeyName = function(key) return ({ icy_veins = "Icy Veins" })[key] or key end
	SurvivorUI_RebornProgression = { Skill = function(key)
		return key == "icy_veins" and { name = locale == "zhCN" and "冰冷血脉" or "Icy Veins" } or nil
	end }
	dofile("SurvivorUI/CardsNotice.lua")

	local scenes, byName = dofile("tests/card_scenes.lua")(locale)
	local scene = { frames = Frames, native = native, scenes = scenes, byName = byName, locale = locale, bump = bump }

	function scene.Show(name, classic)
		local spec = assert(byName[name], name)
		SurvivorUIDB.rebornClassicCards = classic ~= false
		mouse = nil
		GameTooltip:Hide()
		GameTooltip.owner = nil
		AZS_GEAR = spec.gear or {}
		AZS_RUNSTATS, AZS_CAPS = spec.sheet or {}, spec.caps or { crit = 100, cdr = 80 }
		forecasts, hints, luck = spec.forecasts or {}, spec.hints or {}, spec.luck or {}
		gains, lasting = spec.cooldownGains, spec.durationGains
		native.Fill(spec.hand)
		if spec.shift then native.ShowCompare(true) end
		-- The native hand focuses its first card and then the one under the mouse, easing the rim and,
		-- since 0.8.11, the focus light to full (shown again on every frame it has the focus).
		for slot, button in ipairs(native.buttons) do
			button.rimFocus = slot == (spec.hover or 1) and 1 or 0
			button.rim[1]:SetAlpha(0.85 + 0.15 * button.rimFocus)
			if button.rimFocus > 0 then button.aura:Show() else button.aura:Hide() end
		end
		if spec.hover then
			local button = native.buttons[spec.hover]
			mouse = button
			button.scripts.OnEnter(button)
		end
		return spec
	end

	-- The visible regions of a card (or the hand) with the tooltip, relative to its top-left.
	function scene.Group(label, root, withTooltip)
		local left, bottom, right, top = Frames.Rect(root)
		local regions = Frames.Dump(root)
		if withTooltip and GameTooltip:IsShown() then
			local l, b, r, t = Frames.Rect(GameTooltip)
			local rl, _, _, rt = Frames.Rect(root)
			for _, item in ipairs(Frames.Dump(GameTooltip)) do
				item.x, item.y = item.x + l - rl, item.y + rt - t
				table.insert(regions, item)
			end
			left, bottom, right, top = math.min(left, l), math.min(bottom, b), math.max(right, r), math.max(top, t)
			local dx, dy = rl - left, top - rt
			for _, item in ipairs(regions) do item.x, item.y = item.x + dx, item.y + dy end
		end
		for _, button in ipairs(native.buttons) do
			if button:IsShown() and button.banish:IsShown() then
				local _, b = Frames.Rect(button.banish)
				bottom = math.min(bottom, b)
			end
		end
		return { label = label, w = right - left, h = top - bottom, regions = regions }
	end

	return scene
end
