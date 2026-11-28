if SurvivorUI_Standby then return end

local shown = {}
local installed

-- Reborn dispatches the Escape binding through ToggleGameMenu. Consume
-- it before the native menu can close and resume a paused run.
function SurvivorUI_RegisterPopup(window)
	if not (SurvivorUI_RebornActive() and ToggleGameMenu and window.HookScript) then return end
	if not installed then
		installed = true
		local toggle = ToggleGameMenu
		ToggleGameMenu = function(...)
			local top = shown[table.getn(shown)]
			if top and top:IsShown() then
				top:Hide()
				return
			end
			return toggle(...)
		end
	end
	local function Remove()
		for index, frame in ipairs(shown) do
			if frame == window then table.remove(shown, index); return end
		end
	end
	window:HookScript("OnHide", Remove)
	window:HookScript("OnShow", function()
		Remove()
		local top = shown[table.getn(shown)]
		local menu = GameMenuFrame
		local strata = menu and menu:GetFrameStrata() == "TOOLTIP" and "TOOLTIP" or "FULLSCREEN_DIALOG"
		window:SetFrameStrata(strata)
		window:SetFrameLevel(math.max(menu and menu:GetFrameLevel() or 0, top and top:GetFrameLevel() or 0) + 20)
		if window.GetBackdropColor then
			local r, g, b = window:GetBackdropColor()
			if r then window:SetBackdropColor(r, g, b, 1) end
		end
		table.insert(shown, window)
	end)
end
