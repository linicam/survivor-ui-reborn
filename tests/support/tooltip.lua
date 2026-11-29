-- A host stand-in for GameTooltip on the frame stand-in: owner, anchor, a title
-- and wrapped lines in a dark box beside its owner, for rendering hover states.
-- The client's tooltip art, clamping and line metrics are not simulated.
-- Requires tests/support/frames.lua to be installed first.
local WIDTH, PAD = 260, 8

return function()
	local tip = CreateFrame("Frame", "GameTooltip", UIParent)
	tip:SetFrameStrata("TOOLTIP")
	tip:SetBackdrop({ edgeSize = 1 })
	tip:SetBackdropColor(0.03, 0.03, 0.05, 0.96)
	tip:SetBackdropBorderColor(0.5, 0.5, 0.55, 1)
	tip.dumpName = "tooltip"
	tip.rows = {}
	tip:Hide()
	local function Row(index)
		local row = tip.rows[index]
		if not row then
			row = tip:CreateFontString(nil, "OVERLAY")
			tip.rows[index] = row
		end
		row:SetFont("Tooltip font", index == 1 and 14 or 12, "OUTLINE")
		return row
	end
	function tip:SetOwner(owner, anchor) self.owner, self.anchor, self.count = owner, anchor, 0 end
	function tip:IsOwned(owner) return self.owner == owner and self:IsShown() end
	function tip:ClearLines() self.count = 0 end
	function tip:AddLine(text, r, g, b, wrap)
		self.count = self.count + 1
		local row = Row(self.count)
		row:SetText(text)
		row:SetTextColor(r or 1, g or 0.82, b or 0, 1)
		row:SetWidth(wrap and WIDTH - 2 * PAD or 0)
	end
	function tip:SetText(text, r, g, b)
		self.count = 0
		self:AddLine(text, r or 1, g or 1, b or 1)
	end
	function tip:Show()
		local width = 0
		for index = 1, self.count do
			local row = self.rows[index]
			width = math.max(width, row.width and row.width > 0 and row.width or row:GetStringWidth())
		end
		local y = PAD
		for index, row in ipairs(self.rows) do
			if index <= self.count then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -y)
				if not (row.width and row.width > 0) then row:SetWidth(width) end
				row:SetJustifyH("LEFT")
				row:Show()
				y = y + row:GetStringHeight() + 3
			else
				row:Hide()
			end
		end
		self:SetWidth(width + 2 * PAD)
		self:SetHeight(y + PAD - 3)
		self:ClearAllPoints()
		if self.anchor == "ANCHOR_RIGHT" and self.owner then
			self:SetPoint("BOTTOMLEFT", self.owner, "TOPRIGHT", 0, 0)
		else
			self:SetPoint("BOTTOM", self.owner or UIParent, "TOP", 0, 4)
		end
		self.shown = true
	end
	return tip
end
