if SurvivorUI_Standby then return end

local shown, registered = {}, {}
local installed

local function Place(frame, strata, level)
	if frame:GetFrameStrata() ~= strata then frame:SetFrameStrata(strata) end
	if frame:GetFrameLevel() ~= level then frame:SetFrameLevel(level) end
end

local function Restack()
	local menu = GameMenuFrame
	local strata = menu and menu:GetFrameStrata() == "TOOLTIP" and "TOOLTIP" or "FULLSCREEN_DIALOG"
	local level = menu and menu:GetFrameLevel() or 0
	for _, window in ipairs(shown) do
		level = level + 20
		local shade = registered[window]
		if shade then Place(shade, strata, level - 1) end
		Place(window, strata, level)
	end
end

local function Remove(window)
	for index, frame in ipairs(shown) do
		if frame == window then table.remove(shown, index); return end
	end
end

-- Reborn dispatches Escape through ToggleGameMenu. Close one addon window
-- before the native handler can close the pause menu and resume the run.
function SurvivorUI_RegisterPopup(window, shade)
	if registered[window] ~= nil or not (SurvivorUI_RebornActive() and ToggleGameMenu and window.HookScript) then return end
	registered[window] = shade or false
	if not installed then
		installed = true
		local toggle = ToggleGameMenu
		ToggleGameMenu = function(...)
			local top = shown[table.getn(shown)]
			while top and not top:IsShown() do
				table.remove(shown)
				top = shown[table.getn(shown)]
			end
			if SurvivorUI_RebornActive() and top then
				top:Hide()
				return
			end
			return toggle(...)
		end
		if GameMenuFrame then
			GameMenuFrame:HookScript("OnShow", Restack)
			if hooksecurefunc then
				hooksecurefunc(GameMenuFrame, "SetFrameStrata", Restack)
				hooksecurefunc(GameMenuFrame, "SetFrameLevel", Restack)
			end
		end
	end
	local function Raise()
		if not window:IsShown() or shown[table.getn(shown)] == window then return end
		Remove(window)
		table.insert(shown, window)
		Restack()
		if window.GetBackdropColor then
			local r, g, b = window:GetBackdropColor()
			if r then window:SetBackdropColor(r, g, b, 1) end
		end
	end
	window:HookScript("OnHide", function() Remove(window); Restack() end)
	window:HookScript("OnShow", Raise)
	-- Show on an already visible window does not fire OnShow.
	if hooksecurefunc then hooksecurefunc(window, "Show", Raise) end
	Raise()
end
