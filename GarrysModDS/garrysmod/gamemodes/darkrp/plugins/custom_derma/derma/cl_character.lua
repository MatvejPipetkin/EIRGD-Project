--[[
	Helix character menu, ported to Mantle / RNDX.

	Mantle:  theme colors, Mantle.func.h / approachExp / easeOutCubic / sound, "Fated.NN" fonts
	RNDX:    Rect / Circle with :Rad :Outline :Blur :KBlur :Alpha :Shadow :Acrylic :Rotation :Angles :Clip

	Not every RNDX build has every modifier (e.g. :Acrylic is missing in some forks), so each optional
	modifier is feature-checked once and has a fallback. Missing ones are printed to the console on load.

	Public panel names/methods are unchanged (ixCharMenu, ixCharMenuMain, ixCharMenuPanel,
	ixCharMenuButton, ixCharMenuButtonList, ixCharMenuLogo), so ixCharMenuNew / ixCharMenuLoad keep working.
]]

if (!Mantle or !RNDX) then
	ErrorNoHalt("[Helix] cl_character.lua requires the Mantle library (RNDX/Mantle), workshop id 3126986993\n")
	return
end

local audioFadeInTime = 2
local animationTime = 0.5
local matrixZScale = Vector(1, 1, 0.0001)

-- the bigger the number, the "closer" the layer is to the viewer
local PARALLAX = {
	glow = 90,
	particles = 60,
	rings = 22,
	grid = 34,
	watermark = 26,
	frames = 120, -- receding frames (tunnel)
	beams = 40, -- light shafts
	shards = 90, -- floating glass shards
	waves = 16, -- bottom waves (each wave has its own depth)
	card = 6,
	logo = 16,
	buttons = 11,
	footer = 3
}

local PARTICLE_COUNT = 70
local BUTTON_GAP = 8

local upper = string.utf8upper or string.upper

-- true: light (white) background, false: the old dark one
local LIGHT = true

-- true: accent = Mantle.color.theme (follows the player's Mantle theme)
-- false: accent = ix.config "color"
local USE_MANTLE_ACCENT = true

local FX = {
	-- shared
	rings = true,
	arcsRNDX = true, -- smooth RNDX arcs; false = line arcs
	watermark = "λ",
	grain = true,
	hud = true,
	card = true,
	cardAcrylic = true, -- only used if the RNDX build has :Acrylic, otherwise blur + tint is used
	-- dark only
	grid = true,
	scanlines = true,
	depthFrames = true, -- frames flying toward the viewer: the main "3D tunnel" effect
	cardShine = true, -- glare on the glass card that follows the cursor
	logoShadow = true, -- layered shadows under the logo that slide with the parallax
	idleSway = true, -- slight camera sway even when the mouse is still
	-- light only
	beams = true, -- soft light shafts from above
	shards = true, -- floating glass shards at different depths
	aurora = true, -- soft drifting color washes
	dots = true, -- dot grid with a traveling wave
	waves = true, -- flowing lines at the bottom
	cursorGlow = true, -- soft light following the mouse
	tintLogo = true -- tint Schema.logo dark so a white logo stays visible on white
}

local WARM = {r = 255, g = 150, b = 60}

----------------------------------------------------------------------
-- RNDX feature detection
----------------------------------------------------------------------

local capCache = {}

local function Has(name)
	local v = capCache[name]

	if (v == nil) then
		local ok, result = pcall(function()
			return RNDX.Rect(0, 0, 1, 1)[name] != nil
		end)

		v = ok and result or false
		capCache[name] = v
	end

	return v
end

do
	local missing = {}

	for _, name in ipairs({"Rad", "Color", "Outline", "Blur", "KBlur", "Alpha", "Shadow", "Acrylic", "Rotation", "Clip", "Angles"}) do
		if (!Has(name)) then
			missing[#missing + 1] = name
		end
	end

	if (#missing > 0) then
		MsgC(Color(255, 200, 80), "[Helix] RNDX build has no: " .. table.concat(missing, ", ") .. " - fallbacks are used\n")
	end
end

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------

local function GetAccent()
	if (USE_MANTLE_ACCENT) then
		return Mantle.color.theme
	end

	return ix.config.Get("color") or color_white
end

-- responsive size (relative to 1920x1080)
local function S(value)
	return math.floor(Mantle.func.h(value) + 0.5)
end

local function Approach(current, target, speed, dt)
	if (math.abs(target - current) < 0.001) then
		return target
	end

	if (Mantle.func.approachExp) then
		return Mantle.func.approachExp(current, target, speed, dt)
	end

	return current + (target - current) * (1 - math.exp(-speed * dt))
end

-- one shared color object, so we do not allocate Color() for every draw call
local sharedColor = Color(255, 255, 255, 255)
local floor = math.floor

local function Col(r, g, b, a)
	sharedColor.r, sharedColor.g, sharedColor.b, sharedColor.a = floor(r), floor(g), floor(b), floor(a or 255)
	return sharedColor
end

-- ink colors for text drawn straight on the menu background
local function InkColors()
	if (LIGHT) then
		return 22, 30, 50, 104, 116, 142
	end

	local t, m = Mantle.color.text, Mantle.color.text_muted

	return t.r, t.g, t.b, m.r, m.g, m.b
end

-- accent darkened a bit so thin lines stay visible on white
local function Deep(accent, k)
	k = k or 0.7
	return accent.r * k, accent.g * k, accent.b * k
end

-- Mantle creates "Fated.NN" fonts on first use; the invisible draw forces that
local warmedFonts = {}

local function UIFont(size, bold)
	local name = "Fated." .. math.max(floor(size + 0.5), 8) .. (bold and "b" or "")

	if (!warmedFonts[name]) then
		warmedFonts[name] = true
		draw.SimpleText(" ", name, -100, -100, color_white)
	end

	return name
end

local function ButtonFontSize()
	return S(24)
end

local function GetParallax()
	local menu = ix.gui.characterMenu

	if (IsValid(menu)) then
		return menu.parX or 0, menu.parY or 0, menu.intro or 1
	end

	return 0, 0, 1
end

surface.CreateFont("ixCharMenuWatermark", {
	font = "Roboto",
	size = 200,
	weight = 100,
	extended = true,
	antialias = true
})

----------------------------------------------------------------------
-- surface based helpers (RNDX has no lines or linear gradients)
----------------------------------------------------------------------

local function AlphaGradient(x, y, w, h, bVertical, r, g, b, a1, a2, steps)
	x, y = floor(x), floor(y)

	local length = floor(bVertical and h or w)
	steps = math.min(steps or 32, length)

	if (steps < 1) then return end

	local prev = 0

	for i = 1, steps do
		local pos = floor(length * i / steps + 0.5)
		local size = pos - prev

		if (size > 0) then
			surface.SetDrawColor(r, g, b, Lerp((i - 0.5) / steps, a1, a2))

			if (bVertical) then
				surface.DrawRect(x, y + prev, w, size)
			else
				surface.DrawRect(x + prev, y, size, h)
			end
		end

		prev = pos
	end
end

local function ColorGradientV(x, y, w, h, r1, g1, b1, r2, g2, b2, steps)
	y = floor(y)

	local length = floor(h)
	steps = math.min(steps or 48, length)

	if (steps < 1) then return end

	local prev = 0

	for i = 1, steps do
		local pos = floor(length * i / steps + 0.5)
		local size = pos - prev

		if (size > 0) then
			local t = (i - 0.5) / steps
			surface.SetDrawColor(Lerp(t, r1, r2), Lerp(t, g1, g2), Lerp(t, b1, b2), 255)
			surface.DrawRect(x, y + prev, w, size)
		end

		prev = pos
	end
end

-- fallback arc made of lines
local function DrawArcLines(cx, cy, radius, startDeg, sweepDeg, segments)
	local a0 = math.rad(startDeg)
	local step = math.rad(sweepDeg) / segments
	local x0, y0 = cx + math.cos(a0) * radius, cy + math.sin(a0) * radius

	for i = 1, segments do
		local a = a0 + step * i
		local x1, y1 = cx + math.cos(a) * radius, cy + math.sin(a) * radius

		surface.DrawLine(x0, y0, x1, y1)
		x0, y0 = x1, y1
	end
end

----------------------------------------------------------------------
-- RNDX helpers
----------------------------------------------------------------------

local GLOW_LAYERS = 8

-- soft glow: stacked translucent circles (antialiased by RNDX)
local function DrawGlow(cx, cy, radius, r, g, b, layerAlpha)
	if (layerAlpha < 1) then return end

	for layer = 1, GLOW_LAYERS do
		local u = 1 - (layer - 1) / GLOW_LAYERS

		RNDX.Circle(cx, cy, radius * math.sqrt(u))
			:Color(Col(r, g, b, layerAlpha))
		:Draw()
	end
end

-- arc of a circle outline; angles in degrees
local function DrawArc(cx, cy, radius, startDeg, sweepDeg, thickness, r, g, b, a)
	if (!FX.arcsRNDX or !Has("Angles") or !Has("Outline")) then
		surface.SetDrawColor(r, g, b, a)
		DrawArcLines(cx, cy, radius, startDeg, sweepDeg, math.max(floor(sweepDeg / 4), 3))
		return
	end

	local s = startDeg % 360
	local e = s + sweepDeg

	if (e <= 360) then
		RNDX.Circle(cx, cy, radius):Outline(thickness):Angles(s, e):Color(Col(r, g, b, a)):Draw()
	else
		RNDX.Circle(cx, cy, radius):Outline(thickness):Angles(s, 360):Color(Col(r, g, b, a)):Draw()
		RNDX.Circle(cx, cy, radius):Outline(thickness):Angles(0, e - 360):Color(Col(r, g, b, a)):Draw()
	end
end

-- frosted glass: Acrylic if the build has it, otherwise blur + tint
local acrylicDark = {
	blur = {enabled = true, iterations = 4, radius = 4},
	burn = {enabled = true, color = Color(120, 120, 120), amount = 0.35},
	tint = {enabled = true, color = Color(8, 12, 20), amount = 0.45},
	noise = {enabled = true, intensity = 0.02, scale = 8},
	fresnel = {enabled = true, color = Color(70, 140, 230), amount = 0.3, width = 1.4}
}

local acrylicLight = {
	blur = {enabled = true, iterations = 4, radius = 4},
	burn = {enabled = false, color = Color(255, 255, 255), amount = 0},
	tint = {enabled = true, color = Color(255, 255, 255), amount = 0.55},
	noise = {enabled = true, intensity = 0.015, scale = 8},
	fresnel = {enabled = true, color = Color(120, 160, 255), amount = 0.25, width = 1.4}
}

local function DrawGlass(x, y, w, h, rad, accent)
	if (FX.cardAcrylic and Has("Acrylic")) then
		local state = LIGHT and acrylicLight or acrylicDark
		state.fresnel.color = accent

		RNDX.Rect(x, y, w, h):Rad(rad):Acrylic(state):Draw()
		return
	end

	local blur = RNDX.Rect(x, y, w, h):Rad(rad)

	if (Has("KBlur")) then
		blur:KBlur(3, 2)
	elseif (Has("Blur")) then
		blur:Blur(3)
	end

	blur:Draw()

	if (LIGHT) then
		RNDX.Rect(x, y, w, h):Rad(rad):Color(Col(255, 255, 255, 150)):Draw()
	else
		RNDX.Rect(x, y, w, h):Rad(rad):Color(Col(6, 10, 18, 150)):Draw()
	end
end

-- diamond (divider); RNDX rotation if available, polygon otherwise
local function DrawDiamond(cx, cy, size, r, g, b, a)
	if (Has("Rotation")) then
		RNDX.Rect(floor(cx - size * 0.5), floor(cy - size * 0.5 + 0.5), size, size)
			:Rotation(45)
			:Color(Col(r, g, b, a))
		:Draw()
	else
		local h = size * 0.7

		draw.NoTexture()
		surface.SetDrawColor(r, g, b, a)
		surface.DrawPoly({
			{x = cx, y = cy - h},
			{x = cx + h, y = cy},
			{x = cx, y = cy + h},
			{x = cx - h, y = cy}
		})
	end
end

-- watermark transform
local xformMatrix, xformPos, xformScale = Matrix(), Vector(0, 0, 0), Vector(1, 1, 1)

local function DrawWatermark(w, h, cx, px, py, r, g, b, a)
	if (FX.watermark == "") then return end

	local scale = (h * 1.15) / 200
	local anchor = 300

	xformPos.x = cx + px * -PARALLAX.watermark - anchor * scale
	xformPos.y = h * 0.52 + py * -PARALLAX.watermark * 0.6 - anchor * scale
	xformScale.x, xformScale.y = scale, scale

	xformMatrix:Identity()
	xformMatrix:SetTranslation(xformPos)
	xformMatrix:SetScale(xformScale)

	cam.PushModelMatrix(xformMatrix)
		draw.SimpleText(FX.watermark, "ixCharMenuWatermark", anchor, anchor,
			Color(r, g, b, a), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	cam.PopModelMatrix()
end

-- tracked (letter-spaced) text
local trackCache = {}

local function DrawTracked(text, font, x, y, r, g, b, a, spacing, bCenterY)
	local key = font .. "|" .. text
	local entry = trackCache[key]

	surface.SetFont(font)

	if (!entry) then
		entry = {chars = {}, widths = {}, total = 0}

		for _, code in utf8.codes(text) do
			local ch = utf8.char(code)
			local cw = surface.GetTextSize(ch)

			entry.chars[#entry.chars + 1] = ch
			entry.widths[#entry.widths + 1] = cw
			entry.total = entry.total + cw
		end

		local _, th = surface.GetTextSize("A")
		entry.height = th
		trackCache[key] = entry
	end

	local count = #entry.chars
	local width = entry.total + spacing * math.max(count - 1, 0)
	local px = x - width * 0.5
	local py = bCenterY and (y - entry.height * 0.5) or y

	surface.SetTextColor(r, g, b, a)

	for i = 1, count do
		surface.SetTextPos(floor(px), floor(py))
		surface.DrawText(entry.chars[i])
		px = px + entry.widths[i] + spacing
	end

	return width
end

----------------------------------------------------------------------
-- shared background pieces
----------------------------------------------------------------------

-- two rings with ticks and rotating dashes; k scales all alphas
local function DrawRings(w, h, px, py, intro, t, r1, g1, b1, r2, g2, b2, k)
	local rx = w * 0.5 + px * -PARALLAX.rings
	local ry = h * 0.46 + py * -PARALLAX.rings * 0.7
	local radius = h * 0.31
	local rot = t * 6

	if (Has("Outline")) then
		RNDX.Circle(rx, ry, radius * 1.22):Outline(1):Color(Col(r1, g1, b1, 18 * k * intro)):Draw()
	else
		surface.SetDrawColor(r1, g1, b1, 18 * k * intro)
		DrawArcLines(rx, ry, radius * 1.22, 0, 360, 96)
	end

	surface.SetDrawColor(r1, g1, b1, 18 * k * intro)

	for i = 0, 71 do
		local a = math.rad(i * 5)
		local len = (i % 6 == 0) and 10 or 4
		local ra, rb = radius * 1.22, radius * 1.22 + len

		surface.DrawLine(rx + math.cos(a) * ra, ry + math.sin(a) * ra, rx + math.cos(a) * rb, ry + math.sin(a) * rb)
	end

	for i = 0, 11 do
		DrawArc(rx, ry, radius, rot + i * 30, 16, 2, r1, g1, b1, 36 * k * intro)
	end

	for i = 0, 2 do
		DrawArc(rx, ry, radius * 1.1, -rot * 0.6 + i * 120, 70, 1, r2, g2, b2, 22 * k * intro)
	end
end

local function DrawParticles(self, w, h, px, py, intro, t, r, g, b, k)
	for _, p in ipairs(self.particles) do
		local x = p.x * w + px * -PARALLAX.particles * p.depth
		local y = p.y * h + py * -PARALLAX.particles * p.depth * 0.7
		local flicker = 0.65 + math.sin(t * p.twinkle + p.phase) * 0.35

		surface.SetDrawColor(r, g, b, p.alpha * k * flicker * intro)
		surface.DrawRect(x, y, p.size, p.size)
	end
end

local function DrawGrain(self, intro, r, g, b, k)
	local gr = self.grain

	for i = 1, #gr, 3 do
		surface.SetDrawColor(r, g, b, gr[i + 2] * k * intro)
		surface.DrawRect(gr[i], gr[i + 1], 1, 1)
	end
end

-- receding rounded frames: every frame has its own depth, so the closer ones slide further with the mouse
local FRAME_COUNT = 9

local function DrawDepthFrames(w, h, px, py, intro, t, r, g, b, k)
	if (!FX.depthFrames or !Has("Outline")) then return end

	local cx, cy = w * 0.5, h * 0.46
	local flow = (t * 0.05) % 1

	for i = 0, FRAME_COUNT - 1 do
		local z = (i + flow) / FRAME_COUNT -- 0 = far, 1 = near
		local scale = 0.10 + z * z * 1.3
		local fw, fh = floor(w * scale), floor(h * scale * 0.94)
		local fade = math.sin(z * math.pi) ^ 1.3
		local depth = 0.1 + z * 1.1

		local x = cx + px * -PARALLAX.frames * depth - fw * 0.5
		local y = cy + py * -PARALLAX.frames * depth * 0.7 - fh * 0.5
		local rad = math.min(S(10) + floor(z * S(34)), floor(fh * 0.5))

		RNDX.Rect(floor(x), floor(y), fw, fh)
			:Rad(rad)
			:Outline(z > 0.6 and 2 or 1)
			:Color(Col(r, g, b, 13 * k * fade * intro))
		:Draw()
	end
end

-- soft light shafts falling from the top of the screen
local BEAMS = {
	{x = 0.10, w = 0.06, lean = 0.30, depth = 0.8, a = 9, speed = 0.25, phase = 0.0, hue = 20},
	{x = 0.30, w = 0.04, lean = 0.26, depth = 1.2, a = 8, speed = 0.19, phase = 1.7, hue = -30},
	{x = 0.52, w = 0.07, lean = 0.22, depth = 0.6, a = 7, speed = 0.15, phase = 3.1, hue = 60},
	{x = 0.74, w = 0.045, lean = 0.28, depth = 1.4, a = 9, speed = 0.22, phase = 4.4, hue = 10},
	{x = 0.92, w = 0.06, lean = 0.24, depth = 0.9, a = 8, speed = 0.17, phase = 5.5, hue = -50}
}

local function DrawBeams(w, h, px, py, intro, t, hue, sat)
	if (!FX.beams) then return end

	draw.NoTexture()

	for _, beam in ipairs(BEAMS) do
		local pulse = 0.55 + 0.45 * math.sin(t * beam.speed + beam.phase)
		local sway = math.sin(t * 0.12 + beam.phase) * 0.03
		local c = HSVToColor((hue + beam.hue) % 360, math.min(sat + 0.1, 1), 1)

		local x0 = w * (beam.x + sway) + px * -PARALLAX.beams * beam.depth
		local topW = w * beam.w * 0.3
		local botW = w * beam.w * 1.7
		local lean = h * beam.lean

		-- wide faint layer + narrow brighter core = soft edges
		for layer = 1, 2 do
			local m = layer == 1 and 1 or 0.4

			surface.SetDrawColor(c.r, c.g, c.b, beam.a * pulse * (layer == 1 and 1 or 1.2) * intro)
			surface.DrawPoly({
				{x = x0 - topW * m, y = -8},
				{x = x0 + topW * m, y = -8},
				{x = x0 + lean + botW * m, y = h},
				{x = x0 + lean - botW * m, y = h}
			})
		end
	end
end

-- floating glass shards: size, speed and parallax all depend on their depth
local function DrawShards(self, w, h, px, py, intro, t, hue, sat, r, g, b)
	if (!FX.shards or !Has("Rotation") or !self.shards) then return end

	for _, s in ipairs(self.shards) do
		local d = s.depth
		local size = floor(S(s.size) * (0.55 + d * 0.8))

		local x = s.x * w + math.sin(t * 0.25 + s.phase) * S(20) * d + px * -PARALLAX.shards * d
		local y = s.y * h + math.cos(t * 0.2 + s.phase) * S(16) * d + py * -PARALLAX.shards * d * 0.7
		local rot = s.rot + t * s.spin + px * 16 * d

		-- the nearest ones are "out of focus" and more transparent
		local a = (0.4 + d * 0.45) * (d > 1 and 0.65 or 1) * intro
		local c = HSVToColor((hue + s.hue) % 360, math.min(sat + 0.2, 1), 1)

		RNDX.Rect(floor(x - size * 0.5), floor(y - size * 0.5), size, size)
			:Rotation(rot)
			:Color(Col(c.r, c.g, c.b, 46 * a))
		:Draw()

		RNDX.Rect(floor(x - size * 0.5), floor(y - size * 0.5), size, size)
			:Rotation(rot)
			:Outline(1)
			:Color(Col(r, g, b, 80 * a))
		:Draw()
	end
end

local function DrawHUD(w, h, intro, t, accent)
	local s = h / 1080
	local m, len = floor(30 * s), floor(22 * s)

	if (LIGHT) then
		local dr, dg, db = Deep(accent, 0.7)
		surface.SetDrawColor(dr, dg, db, 170 * intro)
	else
		surface.SetDrawColor(accent.r, accent.g, accent.b, 120 * intro)
	end

	surface.DrawRect(m, m, len, 1)
	surface.DrawRect(m, m, 1, len)
	surface.DrawRect(w - m - len, m, len, 1)
	surface.DrawRect(w - m - 1, m, 1, len)
	surface.DrawRect(m, h - m - 1, len, 1)
	surface.DrawRect(m, h - m - len, 1, len)
	surface.DrawRect(w - m - len, h - m - 1, len, 1)
	surface.DrawRect(w - m - 1, h - m - len, 1, len)

	-- (the server name / map and the clock chips were removed on purpose)
end

----------------------------------------------------------------------
-- ixCharMenuPanel (base for the sub panels)
----------------------------------------------------------------------

DEFINE_BASECLASS("ixSubpanelParent")
local PANEL = {}

function PANEL:Init()
	self:SetSize(self:GetParent():GetSize())
	self:SetPos(0, 0)

	self.childPanels = {}
	self.subpanels = {}
	self.activeSubpanel = ""

	self.currentDimAmount = 0
	self.currentY = 0
	self.currentScale = 1
	self.currentAlpha = 255
	self.targetDimAmount = 255
	self.targetScale = 0.9
end

function PANEL:Dim(length, callback)
	length = length or animationTime
	self.currentDimAmount = 0

	self:CreateAnimation(length, {
		target = {
			currentDimAmount = self.targetDimAmount,
			currentScale = self.targetScale
		},
		easing = "outCubic",
		OnComplete = callback
	})

	self:OnDim()
end

function PANEL:Undim(length, callback)
	length = length or animationTime
	self.currentDimAmount = self.targetDimAmount

	self:CreateAnimation(length, {
		target = {
			currentDimAmount = 0,
			currentScale = 1
		},
		easing = "outCubic",
		OnComplete = callback
	})

	self:OnUndim()
end

function PANEL:OnDim()
end

function PANEL:OnUndim()
end

function PANEL:Paint(width, height)
	local amount = self.currentDimAmount
	local bShouldScale = self.currentScale != 1
	local matrix

	if (bShouldScale) then
		matrix = Matrix()
		matrix:Scale(matrixZScale * self.currentScale)
		matrix:Translate(Vector(
			ScrW() * 0.5 - (ScrW() * self.currentScale * 0.5),
			ScrH() * 0.5 - (ScrH() * self.currentScale * 0.5),
			1
		))

		cam.PushModelMatrix(matrix)
		self.currentMatrix = matrix
	end

	BaseClass.Paint(self, width, height)

	if (bShouldScale) then
		cam.PopModelMatrix()
		self.currentMatrix = nil
	end

	if (amount > 0) then
		-- the sub screens (create / load) expect a dark backdrop, so the light menu fades to deep navy
		surface.SetDrawColor(8, 12, 22, amount)
		surface.DrawRect(0, 0, width, height)
	end
end

vgui.Register("ixCharMenuPanel", PANEL, "ixSubpanelParent")

----------------------------------------------------------------------
-- ixCharMenuLogo
----------------------------------------------------------------------

PANEL = {}

function PANEL:Init()
	self.progress = 0
	self.dividerProgress = 0

	self.logo = Schema.logo and ix.util.GetMaterial(Schema.logo)
	self.bHasLogo = self.logo and !self.logo:IsError()

	local width = ScrW() * 0.34

	if (self.bHasLogo) then
		self.logoW = width
		self.logoH = width * self.logo:Height() / self.logo:Width()
		self.contentH = self.logoH
	else
		surface.SetFont("ixTitleFont")
		local _, titleH = surface.GetTextSize("A")
		self.titleH = titleH

		self.subtitle = L2("schemaDesc") or Schema.description
		self.subH = 0

		if (self.subtitle) then
			surface.SetFont("ixSubTitleFont")
			local _, subH = surface.GetTextSize("A")
			self.subH = subH
		end

		self.contentH = titleH + self.subH
	end

	self:SetSize(width, self.contentH + 36)

	self:CreateAnimation(1.3, {
		index = 1,
		delay = 0.3,
		target = {progress = 1},
		easing = "outQuint"
	})

	self:CreateAnimation(1.4, {
		index = 2,
		delay = 0.75,
		target = {dividerProgress = 1},
		easing = "outExpo"
	})
end

function PANEL:Paint(width, height)
	local px, py = GetParallax()
	local p = self.progress
	local accent = GetAccent()
	local mr, mg, mb, dr, dg, db = InkColors()

	local ox = px * -PARALLAX.logo
	local oy = py * -PARALLAX.logo * 0.6 + (1 - p) * 22
	local cx = width * 0.5 + ox

	-- shadow step; it slides opposite to the logo, which gives the depth
	local sx, sy = 1 + px * 3.5, 3 + py * 2.5
	local bShadow = LIGHT and FX.logoShadow

	if (self.bHasLogo) then
		surface.SetMaterial(self.logo)

		if (bShadow) then
			for i = 3, 1, -1 do
				surface.SetDrawColor(40, 60, 110, (4 - i) * 6 * p)
				surface.DrawTexturedRect(cx - self.logoW * 0.5 + sx * i, oy + sy * i, self.logoW, self.logoH)
			end
		end

		if (LIGHT and FX.tintLogo) then
			surface.SetDrawColor(mr, mg, mb, 255 * p)
		else
			surface.SetDrawColor(255, 255, 255, 255 * p)
		end

		surface.DrawTexturedRect(cx - self.logoW * 0.5, oy, self.logoW, self.logoH)
	else
		local title = L2("schemaName") or Schema.name or L"unknown"

		if (bShadow) then
			for i = 3, 1, -1 do
				draw.SimpleText(title, "ixTitleFont", cx + sx * i, oy + sy * i, Color(40, 60, 110, (4 - i) * 7 * p), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
			end
		end

		if (LIGHT) then
			draw.SimpleText(title, "ixTitleFont", cx, oy + 2, Color(255, 255, 255, 230 * p), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		else
			draw.SimpleText(title, "ixTitleFont", cx, oy + 3, Color(0, 0, 0, 150 * p), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
		end

		draw.SimpleText(title, "ixTitleFont", cx, oy, Color(mr, mg, mb, 255 * p), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

		if (self.subtitle) then
			DrawTracked(self.subtitle, "ixSubTitleFont", cx, oy + self.titleH, dr, dg, db, 190 * p, 1.5)
		end
	end

	local dp = self.dividerProgress
	local dividerY = floor(self.contentH + 22 + py * -PARALLAX.logo * 0.3)
	local half, gap = 80 * dp, 10 * dp
	local a = 230 * dp

	local ar, ag, ab = accent.r, accent.g, accent.b

	if (LIGHT) then
		ar, ag, ab = Deep(accent, 0.8)
	end

	AlphaGradient(cx - gap - half, dividerY, half, 1, false, ar, ag, ab, 0, a, 20)
	AlphaGradient(cx + gap, dividerY, half, 1, false, ar, ag, ab, a, 0, 20)

	DrawDiamond(cx, dividerY, 6, ar, ag, ab, a)
end

vgui.Register("ixCharMenuLogo", PANEL, "Panel")

----------------------------------------------------------------------
-- ixCharMenuCard: glass card behind the buttons
----------------------------------------------------------------------

PANEL = {}

function PANEL:Init()
	self.progress = 0

	self:SetMouseInputEnabled(false)
	self:NoClipping(true) -- let the shadow bleed outside of the card

	self:CreateAnimation(1.2, {
		index = 1,
		delay = 0.45,
		target = {progress = 1},
		easing = "outQuint"
	})
end

function PANEL:Paint(width, height)
	local p = self.progress
	local accent = GetAccent()
	local rad = S(22)
	local px, py = GetParallax()

	if (Has("Shadow")) then
		-- the shadow slides the other way, so the card looks like it hovers above the background
		local shadow = RNDX.Rect(floor(px * S(18)), floor(S(8) + py * S(12)), width, height):Rad(rad):Shadow(S(46), 0, 0, S(16))

		if (LIGHT) then
			shadow:Color(Col(40, 60, 110, 90))
		end

		shadow:Draw()
	end

	DrawGlass(0, 0, width, height, rad, accent)

	-- glare that follows the cursor
	if (FX.cardShine and Has("Clip")) then
		local hx, hy = width * (0.5 + px * 0.6), height * (0.5 + py * 0.6)
		local k = (LIGHT and 1 or 0.3) * p

		RNDX.Circle(hx, hy, width * 0.62):Color(Col(255, 255, 255, 16 * k)):Clip(self):Draw()
		RNDX.Circle(hx, hy, width * 0.40):Color(Col(255, 255, 255, 20 * k)):Clip(self):Draw()
		RNDX.Circle(hx, hy, width * 0.20):Color(Col(255, 255, 255, 26 * k)):Clip(self):Draw()
	end

	-- rim
	if (LIGHT) then
		RNDX.Rect(0, 0, width, height):Rad(rad):Outline(1):Color(Col(255, 255, 255, 240)):Draw()
		RNDX.Rect(1, 1, width - 2, height - 2):Rad(math.max(rad - 1, 0)):Outline(1)
			:Color(Col(accent.r, accent.g, accent.b, 45))
		:Draw()
	else
		RNDX.Rect(0, 0, width, height):Rad(rad):Outline(1):Color(Col(accent.r, accent.g, accent.b, 70)):Draw()
	end

	-- fade in, matches the intro of the menu
	if (p < 1) then
		local v = LIGHT and 255 or 0

		RNDX.Rect(0, 0, width, height):Rad(rad):Color(Col(v, v, v, 255 * (1 - p))):Draw()
	end
end

vgui.Register("ixCharMenuCard", PANEL, "Panel")

----------------------------------------------------------------------
-- ixCharMenuButton
----------------------------------------------------------------------

PANEL = {}

AccessorFunc(PANEL, "bNoTranslate", "NoTranslate", FORCE_BOOL)

function PANEL:Init()
	self:SetText("")
	self:SetCursor("hand")

	self.label = ""
	self.hoverProgress = 0
	self.pressProgress = 0
	self.listIntro = 0
	self.bHovered = false
	self.bPressed = false

	self.rippleProgress = 1
	self.rippleX = 0
	self.rippleY = 0
end

function PANEL:SetText(text, bNoTranslate)
	FindMetaTable("Panel").SetText(self, "")

	if (text == "") then
		self.label = ""
		return
	end

	self.label = text
	self.bNoTranslate = bNoTranslate and true or false
end

function PANEL:GetDisplayText()
	local text = self.label or ""

	if (!self.bNoTranslate) then
		text = L(text)
	end

	return upper(text)
end

function PANEL:SizeToContents()
	self:SetTall(ButtonFontSize() + S(26))
end

function PANEL:OnCursorEntered()
	if (self:GetDisabled()) then return end

	self.bHovered = true
	surface.PlaySound("helix/ui/rollover.wav")
end

function PANEL:OnCursorExited()
	self.bHovered = false
end

function PANEL:OnMousePressed(code)
	if (self:GetDisabled()) then return end

	if (code == MOUSE_LEFT) then
		Mantle.func.sound()

		self.bPressed = true
		self.rippleX, self.rippleY = self:CursorPos()
		self.rippleProgress = 0
	end

	DButton.OnMousePressed(self, code)
end

function PANEL:OnMouseReleased(code)
	self.bPressed = false

	DButton.OnMouseReleased(self, code)
end

function PANEL:Paint(width, height)
	local dt = FrameTime()
	local disabled = self:GetDisabled()

	self.hoverProgress = Approach(self.hoverProgress, (self.bHovered and !disabled) and 1 or 0, 14, dt)
	self.pressProgress = Approach(self.pressProgress, self.bPressed and 1 or 0, 24, dt)

	if (self.rippleProgress < 1) then
		self.rippleProgress = math.min(self.rippleProgress + dt / 0.6, 1)
	end

	local hover = self.hoverProgress
	local press = self.pressProgress
	local accent = GetAccent()
	local rad = S(12)

	local ar, ag, ab = accent.r, accent.g, accent.b

	if (LIGHT) then
		ar, ag, ab = Deep(accent, 0.85)
	end

	local text = self:GetDisplayText()
	local cx = width * 0.5
	local cy = floor(height * 0.5 - press)

	if (hover > 0.01 and !disabled) then
		-- soft fill + rim
		RNDX.Rect(0, 0, width, height)
			:Rad(rad)
			:Color(Col(ar, ag, ab, (LIGHT and 28 or 30) * hover))
		:Draw()

		RNDX.Rect(0, 0, width, height)
			:Rad(rad)
			:Outline(1)
			:Color(Col(ar, ag, ab, (LIGHT and 150 or 120) * hover))
		:Draw()
	end

	if (self.rippleProgress < 1 and !disabled and Has("Clip")) then
		local t = Mantle.func.easeOutCubic(self.rippleProgress)

		RNDX.Circle(self.rippleX, self.rippleY, width * 0.8 * t)
			:Color(Col(ar, ag, ab, 50 * (1 - self.rippleProgress)))
			:Clip(self)
		:Draw()
	end

	local mr, mg, mb, dr, dg, db = InkColors()
	local r, g, b, a

	if (disabled) then
		r, g, b, a = dr, dg, db, LIGHT and 120 or 100
	else
		r, g, b, a = Lerp(hover, dr, mr), Lerp(hover, dg, mg), Lerp(hover, db, mb), 255
	end

	local font = UIFont(ButtonFontSize(), true)
	local textW = DrawTracked(text, font, cx, cy, r, g, b, a, Lerp(hover, 2, 5), true)

	if (hover > 0.01 and !disabled) then
		-- two slim accent bars slide in next to the text
		local off = textW * 0.5 + S(22) + (1 - hover) * 20
		local bh = floor(height * 0.5)
		local top = cy - floor(bh * 0.5)
		local barColor

		if (LIGHT) then
			barColor = Col(ar, ag, ab, 255 * hover)
		else
			barColor = Col(Lerp(0.3, ar, 255), Lerp(0.3, ag, 255), Lerp(0.3, ab, 255), 255 * hover)
		end

		RNDX.Rect(floor(cx - off), top, 3, bh):Rad(1):Color(barColor):Draw()
		RNDX.Rect(floor(cx + off) - 2, top, 3, bh):Rad(1):Color(barColor):Draw()
	end
end

vgui.Register("ixCharMenuButton", PANEL, "DButton")

----------------------------------------------------------------------
-- ixCharMenuButtonList
----------------------------------------------------------------------

PANEL = {}

function PANEL:Init()
	self.buttons = {}
	self:SetSize(ScrW() * 0.26, 0)
end

function PANEL:Add(name)
	local panel = vgui.Create(name, self)
	local index = #self.buttons + 1

	self.buttons[index] = panel

	panel:CreateAnimation(0.9, {
		index = 20,
		delay = 0.55 + index * 0.09,
		target = {listIntro = 1},
		easing = "outQuint"
	})

	return panel
end

function PANEL:SizeToContents()
	local height = 0

	for _, button in ipairs(self.buttons) do
		button:SizeToContents()
		button:SetWide(self:GetWide())
		height = height + button:GetTall() + BUTTON_GAP
	end

	self:SetTall(math.max(height - BUTTON_GAP, 0))
	self:InvalidateLayout(true)
end

function PANEL:PerformLayout(width, height)
	local y = 0

	for _, button in ipairs(self.buttons) do
		button:SetWide(width)
		button.baseY = y
		y = y + button:GetTall() + BUTTON_GAP
	end
end

function PANEL:Think()
	local px, py = GetParallax()

	for _, button in ipairs(self.buttons) do
		if (IsValid(button)) then
			local p = button.listIntro or 1

			button:SetPos(
				px * -PARALLAX.buttons,
				(button.baseY or 0) + (1 - p) * 18 + py * -PARALLAX.buttons * 0.5
			)
			button:SetAlpha(255 * p)
		end
	end
end

vgui.Register("ixCharMenuButtonList", PANEL, "Panel")

----------------------------------------------------------------------
-- ixCharMenuMain
----------------------------------------------------------------------

PANEL = {}

AccessorFunc(PANEL, "bUsingCharacter", "UsingCharacter", FORCE_BOOL)

function PANEL:Init()
	local parent = self:GetParent()
	local bHasCharacter = #ix.characters > 0

	self.bUsingCharacter = LocalPlayer().GetCharacter and LocalPlayer():GetCharacter()
	self.footerProgress = 0

	self.infoLabel = self:Add("DLabel")
	self.infoLabel:SetFont("ixMenuMiniFont")
	self.infoLabel:SetText(L("helix") .. " " .. GAMEMODE.Version)
	self.infoLabel:SizeToContents()

	self:CreateAnimation(1.5, {
		index = 30,
		delay = 1.1,
		target = {footerProgress = 1},
		easing = "outQuint"
	})

	-- the card is created first so it is drawn behind the logo and the buttons
	if (FX.card) then
		self.card = self:Add("ixCharMenuCard")
	end

	self.logoPanel = self:Add("ixCharMenuLogo")

	self.mainButtonList = self:Add("ixCharMenuButtonList")

	local createButton = self.mainButtonList:Add("ixCharMenuButton")
	createButton:SetText("create")
	createButton.DoClick = function()
		local maximum = hook.Run("GetMaxPlayerCharacter", LocalPlayer()) or ix.config.Get("maxCharacters", 5)

		if (#ix.characters >= maximum) then
			self:GetParent():ShowNotice(3, L("maxCharacters"))
			return
		end

		self:Dim()
		parent.newCharacterPanel:SetActiveSubpanel("faction", 0)
		parent.newCharacterPanel:SlideUp()
	end

	self.loadButton = self.mainButtonList:Add("ixCharMenuButton")
	self.loadButton:SetText("load")
	self.loadButton.DoClick = function()
		self:Dim()
		parent.loadCharacterPanel:SlideUp()
	end

	if (!bHasCharacter) then
		self.loadButton:SetDisabled(true)
	end

	local extraURL = ix.config.Get("communityURL", "")
	local extraText = ix.config.Get("communityText", "@community")

	if (extraURL != "" and extraText != "") then
		if (extraText:sub(1, 1) == "@") then
			extraText = L(extraText:sub(2))
		end

		local extraButton = self.mainButtonList:Add("ixCharMenuButton")
		extraButton:SetText(extraText, true)
		extraButton.DoClick = function()
			gui.OpenURL(extraURL)
		end
	end

	self.returnButton = self.mainButtonList:Add("ixCharMenuButton")
	self:UpdateReturnButton()
	self.returnButton.DoClick = function()
		if (self.bUsingCharacter) then
			parent:Close()
		else
			RunConsoleCommand("disconnect")
		end
	end

	self.mainButtonList:SizeToContents()
end

function PANEL:UpdateReturnButton(bValue)
	if (bValue != nil) then
		self.bUsingCharacter = bValue
	end

	self.returnButton:SetText(self.bUsingCharacter and "return" or "leave")
	self.mainButtonList:SizeToContents()
	self:InvalidateLayout()
end

function PANEL:OnDim()
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:OnUndim()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)

	self.bUsingCharacter = LocalPlayer().GetCharacter and LocalPlayer():GetCharacter()
	self:UpdateReturnButton()
end

function PANEL:OnClose()
	for _, v in pairs(self:GetChildren()) do
		if (IsValid(v)) then
			v:SetVisible(false)
		end
	end
end

function PANEL:PerformLayout(width, height)
	local logo = self.logoPanel
	local list = self.mainButtonList

	local gap = height * 0.05
	local pad = S(26)
	local total = logo:GetTall() + gap + list:GetTall()

	local top = (height - total) * 0.5 - height * 0.02

	logo:SetPos((width - logo:GetWide()) * 0.5, top)

	local listX, listY = (width - list:GetWide()) * 0.5, top + logo:GetTall() + gap
	list:SetPos(listX, listY)

	if (IsValid(self.card)) then
		self.card.baseX, self.card.baseY = listX - pad, listY - pad
		self.card:SetPos(listX - pad, listY - pad)
		self.card:SetSize(list:GetWide() + pad * 2, list:GetTall() + pad * 2)
	end
end

function PANEL:Think()
	local px, py = GetParallax()
	local label = self.infoLabel

	-- the card is its own parallax layer between the background and the buttons
	if (IsValid(self.card) and self.card.baseX) then
		self.card:SetPos(
			self.card.baseX + px * -PARALLAX.card,
			self.card.baseY + py * -PARALLAX.card * 0.6
		)
	end

	if (IsValid(label)) then
		local _, _, _, dr, dg, db = InkColors()

		label:SetTextColor(Color(dr, dg, db, LIGHT and 170 or 110))
		label:SetAlpha(255 * self.footerProgress)
		label:SetPos(
			(self:GetWide() - label:GetWide()) * 0.5 + px * -PARALLAX.footer,
			self:GetTall() - label:GetTall() - 18
		)
	end
end

vgui.Register("ixCharMenuMain", PANEL, "ixCharMenuPanel")

----------------------------------------------------------------------
-- ixCharMenu
----------------------------------------------------------------------

-- soft color washes for the light background
local AURORA = {
	{x = 0.16, y = 0.24, r = 0.85, hue = 0, speed = 0.11, phase = 0.0, depth = 1.0, a = 11},
	{x = 0.84, y = 0.28, r = 0.75, hue = 55, speed = 0.09, phase = 2.1, depth = 1.3, a = 11},
	{x = 0.55, y = 0.88, r = 0.95, hue = -45, speed = 0.07, phase = 4.0, depth = 0.8, a = 10},
	{x = 0.08, y = 0.90, r = 0.60, hue = 150, speed = 0.13, phase = 1.3, depth = 1.5, a = 9},
	{x = 0.92, y = 0.88, r = 0.55, hue = 200, speed = 0.12, phase = 5.2, depth = 1.2, a = 9}
}

PANEL = {}

function PANEL:Init()
	if (IsValid(ix.gui.loading)) then
		ix.gui.loading:Remove()
	end

	if (IsValid(ix.gui.characterMenu)) then
		if (IsValid(ix.gui.characterMenu.channel)) then
			ix.gui.characterMenu.channel:Stop()
		end

		ix.gui.characterMenu:Remove()
	end

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.parX = 0
	self.parY = 0
	self.curX = ScrW() * 0.5
	self.curY = ScrH() * 0.5
	self.intro = 0
	self.currentAlpha = 255
	self.volume = 0

	self:BuildParticles()

	self.mainPanel = self:Add("ixCharMenuMain")

	self.newCharacterPanel = self:Add("ixCharMenuNew")
	self.newCharacterPanel:SlideDown(0)

	self.loadCharacterPanel = self:Add("ixCharMenuLoad")
	self.loadCharacterPanel:SlideDown(0)

	self.notice = self:Add("ixNoticeBar")

	self:CreateAnimation(2.2, {
		index = 5,
		target = {intro = 1},
		easing = "outQuart"
	})

	self:MakePopup()

	ix.gui.characterMenu = self

	if (!IsValid(ix.gui.intro)) then
		self:PlayMusic()
	end

	hook.Run("OnCharacterMenuCreated", self)
end

function PANEL:BuildParticles()
	self.particles = {}

	for i = 1, PARTICLE_COUNT do
		local depth = math.Rand(0.25, 1)

		self.particles[i] = {
			x = math.Rand(0, 1),
			y = math.Rand(0, 1),
			depth = depth,
			size = math.Rand(1, 2.4) * (0.6 + depth),
			speed = math.Rand(0.004, 0.016) * depth,
			drift = math.Rand(-0.003, 0.003),
			alpha = math.Rand(25, 90) * depth,
			twinkle = math.Rand(0.6, 2),
			phase = math.Rand(0, math.pi * 2)
		}
	end

	self.bokeh = {}

	for i = 1, 13 do
		self.bokeh[i] = {
			x = math.Rand(0, 1),
			y = math.Rand(0, 1.1),
			radius = math.Rand(16, 70),
			depth = math.Rand(0.3, 1),
			speed = math.Rand(0.006, 0.02),
			sway = math.Rand(0.01, 0.04),
			phase = math.Rand(0, math.pi * 2),
			alpha = math.random(3, 6)
		}
	end

	self.shards = {}

	for i = 1, 16 do
		local x = math.Rand(0.02, 0.98)

		-- keep the middle (the card) a bit cleaner
		if (math.abs(x - 0.5) < 0.17) then
			x = math.Clamp(x < 0.5 and x - 0.17 or x + 0.17, 0.02, 0.98)
		end

		self.shards[i] = {
			x = x,
			y = math.Rand(0.05, 0.95),
			size = math.Rand(14, 44),
			depth = math.Rand(0.25, 1.35),
			rot = math.Rand(0, 360),
			spin = math.Rand(-7, 7),
			phase = math.Rand(0, math.pi * 2),
			hue = math.Rand(-40, 70)
		}
	end

	self.grain = {}
	self.nextGrain = 0

	for i = 1, 260 * 3 do
		self.grain[i] = 0
	end
end

function PANEL:Think()
	local ft = FrameTime()
	local mx, my = gui.MousePos()

	local tx, ty = 0, 0
	local cx, cy = ScrW() * 0.5, ScrH() * 0.5

	if (mx != 0 or my != 0) then
		tx = math.Clamp((mx / ScrW() - 0.5) * 2, -1, 1)
		ty = math.Clamp((my / ScrH() - 0.5) * 2, -1, 1)
		cx, cy = mx, my
	end

	-- a slow Lissajous sway keeps the scene alive when the mouse is not moving
	if (FX.idleSway) then
		local now = CurTime()

		tx = tx + math.sin(now * 0.40) * 0.07
		ty = ty + math.cos(now * 0.31) * 0.05
	end

	self.parX = Approach(self.parX, tx, 5, ft)
	self.parY = Approach(self.parY, ty, 5, ft)
	self.curX = Approach(self.curX, cx, 3, ft)
	self.curY = Approach(self.curY, cy, 3, ft)

	for _, p in ipairs(self.particles) do
		p.y = p.y - p.speed * ft
		p.x = p.x + p.drift * ft

		if (p.y < -0.02) then
			p.y = 1.02
			p.x = math.Rand(0, 1)
		end

		if (p.x < -0.02) then p.x = 1.02 elseif (p.x > 1.02) then p.x = -0.02 end
	end

	for _, b in ipairs(self.bokeh) do
		b.y = b.y - b.speed * ft

		if (b.y < -0.15) then
			b.y = 1.15
			b.x = math.Rand(0, 1)
		end
	end

	if (FX.grain and CurTime() >= self.nextGrain) then
		self.nextGrain = CurTime() + 0.045

		local g, w, h = self.grain, ScrW(), ScrH()

		for i = 1, #g, 3 do
			g[i] = math.random(0, w - 1)
			g[i + 1] = math.random(0, h - 1)
			g[i + 2] = math.random(6, 16)
		end
	end
end

function PANEL:PlayMusic()
	local path = "sound/" .. ix.config.Get("music")
	local url = path:match("http[s]?://.+")
	local play = url and sound.PlayURL or sound.PlayFile
	path = url and url or path

	play(path, "noplay", function(channel, error, message)
		if (!IsValid(self) or !IsValid(channel)) then
			return
		end

		channel:SetVolume(self.volume or 0)
		channel:Play()

		self.channel = channel

		self:CreateAnimation(audioFadeInTime, {
			index = 10,
			target = {volume = 1},

			Think = function(animation, panel)
				if (IsValid(panel.channel)) then
					panel.channel:SetVolume(self.volume * 0.5)
				end
			end
		})
	end)
end

function PANEL:ShowNotice(type, text)
	self.notice:SetType(type)
	self.notice:SetText(text)
	self.notice:Show()
end

function PANEL:HideNotice()
	if (IsValid(self.notice) and !self.notice:GetHidden()) then
		self.notice:Slide("up", 0.5, true)
	end
end

function PANEL:OnCharacterDeleted(character)
	if (#ix.characters == 0) then
		self.mainPanel.loadButton:SetDisabled(true)
		self.mainPanel:Undim()
	else
		self.mainPanel.loadButton:SetDisabled(false)
	end

	self.loadCharacterPanel:OnCharacterDeleted(character)
end

function PANEL:OnCharacterLoadFailed(error)
	self.loadCharacterPanel:SetMouseInputEnabled(true)
	self.loadCharacterPanel:SlideUp()
	self:ShowNotice(3, error)
end

function PANEL:IsClosing()
	return self.bClosing
end

function PANEL:Close(bFromMenu)
	self.bClosing = true
	self.bFromMenu = bFromMenu

	local fadeOutTime = animationTime * 8

	self:CreateAnimation(fadeOutTime, {
		index = 1,
		target = {currentAlpha = 0},

		Think = function(animation, panel)
			panel:SetAlpha(panel.currentAlpha)
		end,

		OnComplete = function(animation, panel)
			panel:Remove()
		end
	})

	self:CreateAnimation(fadeOutTime - 0.1, {
		index = 10,
		target = {volume = 0},

		Think = function(animation, panel)
			if (IsValid(panel.channel)) then
				panel.channel:SetVolume(self.volume * 0.5)
			end
		end,

		OnComplete = function(animation, panel)
			if (IsValid(panel.channel)) then
				panel.channel:Stop()
				panel.channel = nil
			end
		end
	})

	if (bFromMenu) then
		for _, v in pairs(self:GetChildren()) do
			if (IsValid(v)) then
				v:SetVisible(false)
			end
		end
	else
		self.mainPanel.currentAlpha = 255

		self.mainPanel:CreateAnimation(animationTime * 2, {
			target = {currentAlpha = 0},
			easing = "outQuint",

			Think = function(animation, panel)
				panel:SetAlpha(panel.currentAlpha)
			end,

			OnComplete = function(animation, panel)
				panel:SetVisible(false)
			end
		})
	end

	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	gui.EnableScreenClicker(false)
end

----------------------------------------------------------------------
-- backgrounds
----------------------------------------------------------------------

-- light background: white base, drifting pastel washes, dot grid with a traveling wave, flowing lines
function PANEL:PaintLight(w, h)
	local intro = self.intro
	local accent = GetAccent()
	local ar, ag, ab = accent.r, accent.g, accent.b
	local dr, dg, db = Deep(accent, 0.7)
	local px, py = self.parX, self.parY
	local t = CurTime()

	local cx = w * 0.5
	local hue, accSat = ColorToHSV(accent)
	local sat = 0.12 + math.Clamp(accSat, 0, 1) * 0.55

	-- base: almost white, a hint of the accent
	ColorGradientV(0, 0, w, h,
		Lerp(0.04, 252, ar), Lerp(0.04, 253, ag), Lerp(0.06, 255, ab),
		Lerp(0.10, 237, ar), Lerp(0.10, 242, ag), Lerp(0.12, 250, ab), 64)

	-- drifting pastel washes
	if (FX.aurora) then
		for _, b in ipairs(AURORA) do
			local x = w * (b.x + math.sin(t * b.speed + b.phase) * 0.07) + px * -PARALLAX.glow * b.depth
			local y = h * (b.y + math.cos(t * b.speed * 1.3 + b.phase) * 0.06) + py * -PARALLAX.glow * b.depth * 0.7
			local c = HSVToColor((hue + b.hue + t * 1.5) % 360, sat, 1)

			DrawGlow(x, y, h * b.r, c.r, c.g, c.b, b.a * intro)
		end
	end

	-- light shafts
	DrawBeams(w, h, px, py, intro, t, hue, sat)

	-- white spotlight behind the card keeps the middle clean
	DrawGlow(cx + px * -PARALLAX.glow * 0.3, h * 0.5, h * 0.85, 255, 255, 255, 9 * intro)

	-- watermark
	DrawWatermark(w, h, cx, px, py, ar, ag, ab, 15 + math.sin(t * 0.6) * 3)

	-- receding frames
	DrawDepthFrames(w, h, px, py, intro, t, dr, dg, db, 2.0)

	-- dot grid; a wave of light travels outward from the center
	if (FX.dots) then
		local gap = S(46)
		local ox = (px * -PARALLAX.grid) % gap
		local oy = (py * -PARALLAX.grid * 0.6) % gap
		local hy = h * 0.5

		surface.SetDrawColor(dr, dg, db, 255)

		for x = ox - gap, w + gap, gap do
			local nx = (x - cx) / cx

			for y = oy - gap, h + gap, gap do
				local ny = (y - hy) / hy
				local d = math.sqrt(nx * nx + ny * ny)
				local fade = math.max(1 - d / 1.45, 0)

				if (fade > 0) then
					local pulse = 0.55 + 0.45 * math.sin(d * 7 - t * 1.3)

					-- the dots rise when the wave passes: a 3D ripple
					local lift = pulse * pulse * pulse * S(7) * fade
					local size = pulse > 0.9 and 3 or 2

					surface.SetDrawColor(dr, dg, db, 80 * fade * pulse * intro)
					surface.DrawRect(x, y - lift, size, size)
				end
			end
		end
	end

	-- flowing lines at the bottom
	if (FX.waves) then
		local baseY = h * 0.72 + py * -PARALLAX.grid * 0.3
		local step = 24

		for k = 0, 6 do
			local amp = h * (0.022 + k * 0.006)
			local layer = 0.5 + k * 0.28 -- every wave has its own depth
			local yo = baseY + k * h * 0.03 + py * -PARALLAX.waves * layer * 0.5
			local xo = px * -PARALLAX.waves * layer
			local c = HSVToColor((hue + k * 14 + t * 2) % 360, math.min(sat + 0.25, 1), 0.82)
			local x0, y0

			surface.SetDrawColor(c.r, c.g, c.b, (28 + k * 5) * intro)

			for x = -step * 6, w + step * 6, step do
				local y = yo
					+ math.sin(x * 0.0042 + t * 0.5 + k * 0.7) * amp
					+ math.sin(x * 0.0017 - t * 0.3 + k) * amp * 0.8

				if (x0) then
					surface.DrawLine(x0, y0, x + xo, y)

					-- the nearest waves are thicker
					if (k >= 3) then
						surface.DrawLine(x0, y0 + 1, x + xo, y + 1)
					end
				end

				x0, y0 = x + xo, y
			end
		end

		AlphaGradient(0, h * 0.68, w, h * 0.32, true, ar, ag, ab, 0, 20, 32)
	end

	-- rings
	if (FX.rings) then
		DrawRings(w, h, px, py, intro, t, dr, dg, db, dr, dg, db, 2.2)
	end

	-- glass shards
	DrawShards(self, w, h, px, py, intro, t, hue, sat, dr, dg, db)

	-- dust
	DrawParticles(self, w, h, px, py, intro, t, dr, dg, db, 1.15)

	-- glass bubbles: closer = bigger and slides further
	for _, b in ipairs(self.bokeh) do
		local d2 = b.depth * b.depth
		local rad = b.radius * (0.55 + b.depth * 0.7)
		local x = (b.x + math.sin(t * 0.3 + b.phase) * b.sway) * w + px * -PARALLAX.particles * d2 * 1.8
		local y = b.y * h + py * -PARALLAX.particles * d2 * 1.3
		local k = b.alpha / 4.5
		local tint = HSVToColor((hue + b.phase * 30) % 360, math.min(sat + 0.2, 1), 1)

		RNDX.Circle(x, y, rad):Color(Col(255, 255, 255, 70 * k * intro)):Draw()
		RNDX.Circle(x + rad * 0.12, y + rad * 0.12, rad * 0.8):Color(Col(tint.r, tint.g, tint.b, 26 * k * intro)):Draw()
		RNDX.Circle(x, y, rad):Outline(1):Color(Col(dr, dg, db, 55 * k * intro)):Draw()
		RNDX.Circle(x - rad * 0.28, y - rad * 0.28, rad * 0.22):Color(Col(255, 255, 255, 140 * k * intro)):Draw()
	end

	-- soft light that follows the mouse
	if (FX.cursorGlow) then
		local c = HSVToColor((hue + 30) % 360, math.min(sat + 0.15, 1), 1)

		DrawGlow(self.curX, self.curY, h * 0.38, c.r, c.g, c.b, 5 * intro)
	end

	-- grain
	if (FX.grain) then
		DrawGrain(self, intro, 40, 50, 80, 0.9)
	end

	-- cool soft vignette
	AlphaGradient(0, 0, w * 0.30, h, false, 170, 184, 212, 70, 0, 48)
	AlphaGradient(w * 0.70, 0, w * 0.30, h, false, 170, 184, 212, 0, 70, 48)
	AlphaGradient(0, 0, w, h * 0.22, true, 170, 184, 212, 55, 0, 40)
	AlphaGradient(0, h * 0.75, w, h * 0.25, true, 170, 184, 212, 0, 75, 40)

	if (FX.hud) then
		DrawHUD(w, h, intro, t, accent)
	end

	-- intro: a line sweeps up and the white fades in
	local sweep = math.Clamp(intro / 0.6, 0, 1)

	if (sweep < 1) then
		local y = h * (1 - (1 - sweep) ^ 3)
		local fade = 1 - sweep

		AlphaGradient(0, y - h * 0.12, w, h * 0.12, true, ar, ag, ab, 0, 60 * fade, 24)
		surface.SetDrawColor(ar, ag, ab, 255 * fade)
		surface.DrawRect(0, y, w, 2)
	end

	if (intro < 1) then
		surface.SetDrawColor(255, 255, 255, 255 * (1 - intro) ^ 3)
		surface.DrawRect(0, 0, w, h)
	end
end

-- the original dark background
function PANEL:PaintDark(w, h)
	local intro = self.intro
	local accent = GetAccent()
	local ar, ag, ab = accent.r, accent.g, accent.b
	local px, py = self.parX, self.parY
	local t = CurTime()

	local cx = w * 0.5
	local horizon = floor(h * 0.62)

	ColorGradientV(0, 0, w, horizon,
		Lerp(0.04, 2, ar), Lerp(0.04, 4, ag), Lerp(0.05, 8, ab),
		Lerp(0.10, 10, ar), Lerp(0.10, 20, ag), Lerp(0.12, 32, ab), 64)

	ColorGradientV(0, horizon, w, h - horizon,
		Lerp(0.07, 7, ar), Lerp(0.07, 14, ag), Lerp(0.09, 22, ab),
		1, 2, 4, 64)

	local drift = math.sin(t * 0.15)
	local gr, gg, gb = Lerp(0.45, ar, 255), Lerp(0.45, ag, 255), Lerp(0.45, ab, 255)

	DrawGlow(cx + px * -PARALLAX.glow, horizon - h * 0.10 + py * -PARALLAX.glow * 0.7,
		h * 0.95, gr, gg, gb, 5)

	DrawGlow(w * 0.16 + drift * 60 + px * -PARALLAX.glow * 1.4, h * 0.82 + py * -PARALLAX.glow,
		h * 0.60, 255, 190, 130, 3)

	DrawGlow(w * 0.86 - drift * 50 + px * -PARALLAX.glow * 1.2, h * 0.20 + py * -PARALLAX.glow * 0.8,
		h * 0.50, gr, gg, gb, 3)

	DrawWatermark(w, h, cx, px, py, ar, ag, ab, 11 + math.sin(t * 0.6) * 2)

	AlphaGradient(0, horizon - h * 0.22, w, h * 0.22, true, ar, ag, ab, 0, 16, 40)
	AlphaGradient(0, horizon, w, h * 0.10, true, ar, ag, ab, 14, 0, 24)
	AlphaGradient(0, horizon, cx, 1, false, ar, ag, ab, 0, 100, 40)
	AlphaGradient(cx, horizon, w - cx, 1, false, ar, ag, ab, 100, 0, 40)

	if (FX.grid) then
		local vpx = cx + px * -PARALLAX.grid
		local floorH = h - horizon
		local lines = 28
		local spread = w * 1.2

		for i = -lines, lines do
			local bx = vpx + i / lines * spread
			local x0, y0 = vpx, horizon

			for s = 1, 5 do
				local f = s / 5
				local x1, y1 = Lerp(f, vpx, bx), Lerp(f, horizon, h)

				surface.SetDrawColor(ar, ag, ab, 4 + 34 * f * f)
				surface.DrawLine(x0, y0, x1, y1)
				x0, y0 = x1, y1
			end
		end

		local rows = 16
		local scroll = (t * 0.25) % 1

		for i = 0, rows - 1 do
			local z = (i + scroll) / rows
			local y = horizon + floorH * z * z * z

			surface.SetDrawColor(ar, ag, ab, 5 + 38 * z * z)
			surface.DrawRect(0, y, w, 1)
		end
	end

	if (FX.rings) then
		DrawRings(w, h, px, py, intro, t, ar, ag, ab, 255, 255, 255, 1)
	end

	DrawDepthFrames(w, h, px, py, intro, t, ar, ag, ab, 1.6)

	DrawParticles(self, w, h, px, py, intro, t, 255, 255, 255, 1)

	for _, b in ipairs(self.bokeh) do
		local x = (b.x + math.sin(t * 0.3 + b.phase) * b.sway) * w + px * -PARALLAX.particles * b.depth * 1.3
		local y = b.y * h + py * -PARALLAX.particles * b.depth

		RNDX.Circle(x, y, b.radius):Color(Col(180, 210, 255, b.alpha * intro)):Draw()
		RNDX.Circle(x, y, b.radius):Outline(1):Color(Col(200, 225, 255, b.alpha * 2.5 * intro)):Draw()
	end

	if (FX.scanlines) then
		surface.SetDrawColor(0, 0, 0, 16)

		for y = 0, h, 4 do
			surface.DrawRect(0, y, w, 1)
		end

		local band = h * 0.2
		local by = ((t * 0.09) % 1.4 - 0.2) * h

		AlphaGradient(0, by - band, w, band, true, ar, ag, ab, 0, 6, 16)
		AlphaGradient(0, by, w, band, true, ar, ag, ab, 6, 0, 16)
	end

	if (FX.grain) then
		DrawGrain(self, intro, 255, 255, 255, 1)
	end

	AlphaGradient(0, 0, w * 0.32, h, false, 0, 0, 0, 210, 0, 64)
	AlphaGradient(w * 0.68, 0, w * 0.32, h, false, 0, 0, 0, 0, 210, 64)
	AlphaGradient(0, 0, w, h * 0.28, true, 0, 0, 0, 200, 0, 64)
	AlphaGradient(0, h * 0.72, w, h * 0.28, true, 0, 0, 0, 0, 225, 64)

	if (FX.hud) then
		DrawHUD(w, h, intro, t, accent)
	end

	local sweep = math.Clamp(intro / 0.6, 0, 1)

	if (sweep < 1) then
		local y = h * (1 - (1 - sweep) ^ 3)
		local fade = 1 - sweep

		AlphaGradient(0, y - h * 0.12, w, h * 0.12, true, ar, ag, ab, 0, 70 * fade, 24)
		surface.SetDrawColor(ar, ag, ab, 255 * fade)
		surface.DrawRect(0, y, w, 2)
	end

	if (intro < 1) then
		surface.SetDrawColor(0, 0, 0, 255 * (1 - intro) ^ 3)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:Paint(w, h)
	if (LIGHT) then
		self:PaintLight(w, h)
	else
		self:PaintDark(w, h)
	end
end

function PANEL:PaintOver(width, height)
	if (self.bClosing and self.bFromMenu) then
		if (LIGHT) then
			surface.SetDrawColor(255, 255, 255, 255)
		else
			surface.SetDrawColor(color_black)
		end

		surface.DrawRect(0, 0, width, height)
	end
end

function PANEL:OnRemove()
	if (IsValid(self.channel)) then
		self.channel:Stop()
		self.channel = nil
	end
end

vgui.Register("ixCharMenu", PANEL, "EditablePanel")

if (IsValid(ix.gui.characterMenu)) then
	ix.gui.characterMenu:Remove()

	ix.gui.characterMenu = vgui.Create("ixCharMenu")
end