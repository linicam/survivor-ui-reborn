-- A host stand-in for the client's frame API with enough geometry to lay out
-- and inspect a window: anchors, sizes, visibility, text and colors. By
-- default text is measured approximately (Latin 0.55 em, CJK 1 em, 1.25 em
-- lines). Frames.UseFontMetrics switches to the shipped fonts' glyph advances
-- (tests/support/font_metrics.lua), word wrapping, line spacing and 1.2 em
-- lines, and Dump then carries each region's wrapped lines so the renderer
-- draws the same breaks. Either way the client's own fonts are not used, so a
-- rendered frame shows the layout logic, not the client's exact metrics.
-- Unknown methods are accepted and do nothing.
local unpack = unpack or table.unpack

-- fontBump raises every font set, for a page that takes no font bump of its own.
local Frames = { regions = {}, width = 1280, height = 720, fontBump = 0 }

local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
-- Approximates the client's line advance; the real value depends on the face.
local LINE_HEIGHT = 1.2

local function Plain(text)
	text = string.gsub(tostring(text or ""), "|c%x%x%x%x%x%x%x%x", "")
	return (string.gsub(text, "|r", ""))
end

local function CharWidth(char, size)
	local advance = Frames.metrics and Frames.metrics[char]
	if advance then return advance * size end
	return string.len(char) >= 3 and size or size * 0.55
end

local function LineWidth(text, size)
	local width = 0
	for char in string.gmatch(text, "[\1-\127\194-\244][\128-\191]*") do
		width = width + CharWidth(char, size)
	end
	return width
end

-- U+2E80 to U+9FFF and the fullwidth forms break on their own, as the client does.
local function Breaks(char)
	local lead = string.byte(char)
	return string.len(char) == 3 and (lead >= 226 and lead <= 233 and char >= "\226\186\128" or lead == 239)
end

-- The text as lines of { text, color } runs, color an "rrggbb" or nil for the
-- region's own color, wrapped to the region's width.
local function Layout(region)
	local size, limit = region.fontSize or 12, region.width or 0
	local lines, line, used, color = {}, {}, 0, nil
	local function Push(text, width)
		local last = line[#line]
		if last and last[2] == color then last[1] = last[1] .. text else table.insert(line, { text, color }) end
		used = used + width
	end
	local function Break()
		local last = line[#line]
		if last then last[1] = string.gsub(last[1], " +$", "") end
		table.insert(lines, line)
		line, used = {}, 0
	end
	local function Word(word)
		local width = LineWidth(word, size)
		local trimmed = LineWidth(string.gsub(word, " +$", ""), size)
		if limit > 0 and used > 0 and used + trimmed > limit then Break() end
		if limit > 0 and trimmed > limit then
			for char in string.gmatch(word, "[\1-\127\194-\244][\128-\191]*") do
				local w = CharWidth(char, size)
				if used > 0 and used + w > limit and char ~= " " then Break() end
				Push(char, w)
			end
		else
			Push(word, width)
		end
	end
	local text, at, word = tostring(region.text or ""), 1, ""
	while at <= string.len(text) do
		local code = string.match(text, "^|c%x%x(%x%x%x%x%x%x)", at)
		if code or string.sub(text, at, at + 1) == "|r" then
			if word ~= "" then Word(word); word = "" end
			color = code
			at = at + (code and 10 or 2)
		else
			local char = string.match(text, "^[\1-\127\194-\244][\128-\191]*", at) or string.sub(text, at, at)
			at = at + string.len(char)
			if char == "\n" then
				if word ~= "" then Word(word); word = "" end
				Break()
			elseif Breaks(char) then
				if word ~= "" then Word(word); word = "" end
				Word(char)
			elseif char == " " then
				word = word .. char
			else
				if string.find(word, " $") then Word(word); word = "" end
				word = word .. char
			end
		end
	end
	if word ~= "" then Word(word) end
	Break()
	return lines
end

local function WrappedLines(region)
	if Frames.metrics then return #Layout(region) end
	local size = region.fontSize or 12
	local lines = 0
	for line in string.gmatch(Plain(region.text) .. "\n", "([^\n]*)\n") do
		local width = LineWidth(line, size)
		if region.width and region.width > 0 and width > region.width then
			lines = lines + math.ceil(width / region.width)
		else
			lines = lines + 1
		end
	end
	return lines
end

-- Loads the advances for a locale ("zhCN" or "default"); nil restores the approximation.
function Frames.UseFontMetrics(locale)
	Frames.metrics = locale and dofile("tests/support/font_metrics.lua")[locale == "zhCN" and "zhCN" or "default"] or nil
end

local methods = {}
local function Noop() end

function methods:Show()
	if self.shown then return end
	self.shown = true
	if self.scripts.OnShow then this = self; self.scripts.OnShow(self) end
end
function methods:Hide()
	if not self.shown then return end
	self.shown = false
	if self.scripts.OnHide then this = self; self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:IsVisible()
	local node = self
	while node do
		if not node.shown then return false end
		node = node.parent
	end
	return true
end
function methods:SetWidth(value) self.width = value end
function methods:SetHeight(value) self.height = value end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:GetWidth()
	if self.width then return self.width end
	if self.kind == "FontString" then return self:GetStringWidth() end
	local left, _, right = Frames.Rect(self)
	return left and right - left or 0
end
function methods:GetHeight()
	if self.kind == "FontString" and not self.height then
		if Plain(self.text) == "" then return 0 end
		if Frames.metrics then
			local lines = WrappedLines(self)
			return lines * (self.fontSize or 12) * LINE_HEIGHT + (lines - 1) * (self.spacing or 0)
		end
		return WrappedLines(self) * (self.fontSize or 12) * 1.25
	end
	if self.height then return self.height end
	local _, bottom, _, top = Frames.Rect(self)
	return bottom and top - bottom or 0
end
function methods:GetStringWidth()
	local widest = 0
	for line in string.gmatch(Plain(self.text) .. "\n", "([^\n]*)\n") do
		widest = math.max(widest, LineWidth(line, self.fontSize or 12))
	end
	return widest
end
function methods:GetStringHeight() return self:GetHeight() end
function methods:SetText(value) self.text = value end
function methods:SetSpacing(value) self.spacing = value end
function methods:GetSpacing() return self.spacing or 0 end
function methods:GetText() return self.text end
function methods:SetFont(path, size, flags) self.fontPath, self.fontSize, self.fontFlags = path, size and size + Frames.fontBump, flags; return true end
function methods:GetFont() return self.fontPath, self.fontSize, self.fontFlags end
function methods:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a or 1 } end
function methods:GetTextColor() local c = self.textColor or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function methods:SetJustifyH(value) self.justifyH = value end
function methods:GetJustifyH() return self.justifyH or "CENTER" end
function methods:SetTexture(path) self.texture = path end
function methods:GetTexture() return self.texture end
function methods:SetBlendMode(mode) self.blend = mode end
function methods:SetVertexColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
function methods:GetVertexColor() local c = self.color or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end
function methods:SetAlpha(value) self.alpha = value end
function methods:GetAlpha() return self.alpha or 1 end
function methods:ClearAllPoints() self.points = {} end
function methods:SetPoint(point, relative, relativePoint, x, y)
	if type(relative) == "number" then
		relative, relativePoint, x, y = nil, nil, relative, relativePoint
	elseif type(relativePoint) == "number" then
		relativePoint, x, y = nil, relativePoint, x
	end
	if type(relative) == "string" then relative = _G[relative] end
	table.insert(self.points, { point, relative or self.parent or Frames.UIParent, relativePoint or point, x or 0, y or 0 })
end
function methods:SetAllPoints(relative)
	relative = relative or self.parent
	self.points = {}
	self:SetPoint("TOPLEFT", relative, "TOPLEFT", 0, 0)
	self:SetPoint("BOTTOMRIGHT", relative, "BOTTOMRIGHT", 0, 0)
end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(index) local p = self.points[index or 1]; if p then return p[1], p[2], p[3], p[4], p[5] end end
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:GetScript(event) return self.scripts[event] end
function methods:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
function methods:UnregisterEvent(event) if self.events then self.events[event] = nil end end
function methods:UnregisterAllEvents() self.events = nil end
function methods:IsEventRegistered(event) return self.events and self.events[event] or nil end
function methods:HookScript(event, after)
	local before = self.scripts[event]
	self.scripts[event] = function(...) if before then before(...) end; after(...) end
end
function methods:GetParent() return self.parent end
function methods:GetObjectType() return self.kind end
function methods:GetRegions() return unpack(self.childRegions) end
function methods:GetChildren() return unpack(self.childFrames) end
function methods:GetName() return self.frameName end
function methods:SetID(id) self.id = id end
function methods:GetID() return self.id or 0 end
function methods:GetEffectiveScale() return 1 end
function methods:GetScale() return 1 end
function methods:GetFrameLevel() return self.frameLevel or 1 end
function methods:SetFrameStrata(value) self.strata = value end
function methods:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function methods:SetFrameLevel(value) self.frameLevel = value end
-- A scroll frame holds its child at its top left, moved up by the scroll; nothing is clipped.
function methods:SetScrollChild(child)
	self.scrollChild = child
	child:ClearAllPoints()
	child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, self.scrolled or 0)
end
function methods:SetVerticalScroll(offset)
	self.scrolled = offset
	if self.scrollChild then self:SetScrollChild(self.scrollChild) end
end
function methods:GetVerticalScroll() return self.scrolled or 0 end
function methods:SetBackdrop(backdrop) self.backdrop = backdrop end
function methods:SetBackdropColor(r, g, b, a) self.backdropColor = { r, g, b, a or 1 } end
function methods:SetBackdropBorderColor(r, g, b, a) self.borderColor = { r, g, b, a or 1 } end
function methods:SetStatusBarColor(r, g, b, a) self.color = { r, g, b, a or 1 } end
function methods:SetMinMaxValues(low, high) self.range = { low, high } end
function methods:SetValue(value) self.value = value end
function methods:GetBottom() local _, bottom = Frames.Rect(self); return bottom end
function methods:GetTop() local _, _, _, top = Frames.Rect(self); return top end
function methods:GetLeft() return (Frames.Rect(self)) end
function methods:GetRight() local _, _, right = Frames.Rect(self); return right end

local function NewRegion(kind, parent, name, layer)
	local region = setmetatable({ kind = kind, parent = parent, frameName = name, layer = LAYERS[layer or "ARTWORK"] or 3,
		shown = true, points = {}, scripts = {}, order = #Frames.regions + 1, childRegions = {}, childFrames = {} }, {
		__index = function(_, key)
			if methods[key] then return methods[key] end
			if type(key) == "string" and string.find(key, "^%u") then return Noop end
		end,
	})
	table.insert(Frames.regions, region)
	if parent then
		table.insert((kind == "FontString" or kind == "Texture") and parent.childRegions or parent.childFrames, region)
	end
	if name then _G[name] = region end
	return region
end

function methods:CreateFontString(name, layer) return NewRegion("FontString", self, name, layer) end
-- Highlight textures show only under the pointer, which the stand-in has not got.
function methods:GetHighlightTexture()
	if not self.highlight then
		self.highlight = NewRegion("Texture", self, nil, "HIGHLIGHT")
		self.highlight.shown = false
	end
	return self.highlight
end
function methods:CreateTexture(name, layer) return NewRegion("Texture", self, name, layer) end

function Frames.CreateFrame(kind, name, parent)
	local frame = NewRegion(kind or "Frame", parent, name, "BACKGROUND")
	frame.frameLevel = parent and parent.frameLevel and parent.frameLevel + 1 or 1
	return frame
end

local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
-- Draw order as the client sorts it: strata, frame level, then layer within a frame.
local function DrawKey(region)
	local frame = (region.kind == "FontString" or region.kind == "Texture") and region.parent or region
	return STRATA[frame and frame:GetFrameStrata() or "MEDIUM"] or 3, frame and frame.frameLevel or 1
end

Frames.UIParent = NewRegion("Frame", nil, "UIParent")
Frames.UIParent.root = true

-- Left, bottom, right, top in UIParent units (y up), or nil when unanchored.
function Frames.Rect(region, depth)
	if region.root then return 0, 0, Frames.width, Frames.height end
	depth = (depth or 0) + 1
	if depth > 40 or #region.points == 0 then return nil end
	local left, right, top, bottom, centerX, centerY
	for _, p in ipairs(region.points) do
		local rl, rb, rr, rt = Frames.Rect(p[2], depth)
		if not rl then return nil end
		local ax = string.find(p[3], "LEFT") and rl or string.find(p[3], "RIGHT") and rr or (rl + rr) / 2
		local ay = string.find(p[3], "TOP") and rt or string.find(p[3], "BOTTOM") and rb or (rb + rt) / 2
		ax, ay = ax + p[4], ay + p[5]
		if string.find(p[1], "LEFT") then left = ax elseif string.find(p[1], "RIGHT") then right = ax else centerX = ax end
		if string.find(p[1], "TOP") then top = ay elseif string.find(p[1], "BOTTOM") then bottom = ay else centerY = ay end
	end
	local width = (left and right) and right - left or region.width or (region.kind == "FontString" and region:GetStringWidth()) or 0
	local height = (top and bottom) and top - bottom or region.height or (region.kind == "FontString" and region:GetHeight()) or 0
	if not left then left = right and right - width or (centerX or 0) - width / 2 end
	if not right then right = left + width end
	if not bottom then bottom = top and top - height or (centerY or 0) - height / 2 end
	if not top then top = bottom + height end
	return left, bottom, right, top
end

-- Every visible, anchored region inside `root`, in draw order, with its
-- rectangle relative to the root's top-left corner (y down).
function Frames.Dump(root)
	local rl, _, _, rt = Frames.Rect(root)
	local out = {}
	for _, region in ipairs(Frames.regions) do
		local node, inside = region, false
		while node do
			if node == root then inside = true end
			node = node.parent
		end
		local left, bottom, right, top = Frames.Rect(region)
		local alpha, chain = 1, region
		while chain do
			alpha = alpha * (chain.alpha or 1)
			chain = chain.parent
		end
		if inside and left and alpha > 0.02 and region:IsVisible() and (region.kind ~= "FontString" or Plain(region.text) ~= "") then
			local strata, level = DrawKey(region)
			if region.kind == "StatusBar" and region.range and region.value and region.range[2] > region.range[1] then
				right = left + (right - left) * math.max(0, math.min(1, (region.value - region.range[1]) / (region.range[2] - region.range[1])))
			end
			table.insert(out, { kind = region.kind, layer = region.layer, order = region.order, strata = strata, level = level,
				x = left - rl, y = rt - top, w = right - left, h = top - bottom,
				text = region.kind == "FontString" and region.text ~= nil and tostring(region.text) or nil, size = region.fontSize, justify = region.justifyH, wrap = region.width ~= nil,
				anchor = region.kind == "FontString" and not region.width and #region.points == 1 and region.points[1][1] or nil,
				color = region.kind == "FontString" and region.textColor or region.color, texture = type(region.texture) == "string" and region.texture or nil,
				lines = Frames.metrics and region.kind == "FontString" and Layout(region) or nil,
				lineHeight = Frames.metrics and region.kind == "FontString" and (region.fontSize or 12) * LINE_HEIGHT
					+ (region.spacing or 0) or nil,
				backdrop = region.backdrop and region.backdropColor, border = region.backdrop and region.borderColor,
				name = region.dumpName, alpha = alpha < 1 and alpha or nil, blend = region.blend == "ADD" and "ADD" or nil })
		end
	end
	table.sort(out, function(a, b)
		if a.strata ~= b.strata then return a.strata < b.strata end
		if a.level ~= b.level then return a.level < b.level end
		if a.layer ~= b.layer then return a.layer < b.layer end
		return a.order < b.order
	end)
	return out
end

-- A labelled dump of `root` for scripts/render_frames.py, widened to take in
-- the shown regions of `extra` laid out beside it.
function Frames.Group(label, root, extra)
	local left, bottom, right, top = Frames.Rect(root)
	for _, other in ipairs(extra or {}) do
		if other:IsShown() then
			local l, b, r, t = Frames.Rect(other)
			left, bottom, right, top = math.min(left, l), math.min(bottom, b), math.max(right, r), math.max(top, t)
		end
	end
	local regions = Frames.Dump(root)
	local rl, _, _, rt = Frames.Rect(root)
	for _, item in ipairs(regions) do item.x, item.y = item.x + rl - left, item.y + top - rt end
	return { label = label, w = right - left, h = top - bottom, regions = regions }
end

local function Encode(value)
	local kind = type(value)
	if kind == "table" then
		if value[1] ~= nil or next(value) == nil then
			local parts = {}
			for _, item in ipairs(value) do table.insert(parts, Encode(item)) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for key in pairs(value) do table.insert(keys, key) end
		table.sort(keys)
		local parts = {}
		for _, key in ipairs(keys) do table.insert(parts, string.format("%q:%s", key, Encode(value[key]))) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif kind == "string" then
		return '"' .. string.gsub(value, '[%c"\\]', function(c) return string.format("\\u%04x", string.byte(c)) end) .. '"'
	elseif kind == "number" then
		return string.format("%.3f", value)
	elseif kind == "boolean" then
		return tostring(value)
	end
	return "null"
end
Frames.Encode = Encode

function Frames.Install()
	_G.CreateFrame = Frames.CreateFrame
	_G.UIParent = Frames.UIParent
	return Frames
end

return Frames
