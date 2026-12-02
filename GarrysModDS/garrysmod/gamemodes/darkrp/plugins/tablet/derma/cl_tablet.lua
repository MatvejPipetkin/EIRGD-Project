local UI = ix.tablet.ui
local C, S = UI.C, UI.S
local Box, Outline, Circle, Ring, Poly = UI.Box, UI.Outline, UI.Circle, UI.Ring, UI.Poly
local Label, Card, PageHeader, Avatar = UI.Label, UI.Card, UI.PageHeader, UI.Avatar
local StyleEntry, StyleScroll = UI.StyleEntry, UI.StyleScroll
local Wrap, Trunc, Lower, Ago, DateStr = UI.Wrap, UI.Trunc, UI.Lower, UI.Ago, UI.DateStr
local Chevrons, Pill = UI.Chevrons, UI.Pill

local PR_COL = {C.dim, C.warn, C.danger}
local PR_NAME = {"Обычный", "Важный", "Срочный"}
local PR_TAG = {"", "ВАЖНО", "СРОЧНО"}

local LOG_KIND = {
	rank = {"ЗВАНИЕ", C.accent},
	reprimand = {"ВЫГОВОР", C.danger},
	commend = {"ПООЩРЕНИЕ", C.ok},
	order = {"ПРИКАЗ", C.warn},
	account = {"ДОСТУП", C.info},
	marker = {"КАРТА", C.dim},
	alert = {"ГОТОВНОСТЬ", C.warn},
	beacon = {"СБОР", C.info},
	suspend = {"ДОПУСК", C.danger},
	spec = {"СПЕЦ.", C.info}
}

local DAYS = {"воскресенье", "понедельник", "вторник", "среда", "четверг", "пятница", "суббота"}
local MONTHS = {"января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"}

local function DateLong()
	local t = os.date("*t")

	return string.format("%s, %d %s %d", DAYS[t.wday], t.day, MONTHS[t.month], t.year)
end

-- Сглаженная линия: два прохода (широкий полупрозрачный + тонкий плотный),
-- чтобы убрать "лесенку" на диагоналях. Вершины идут по часовой (требование DrawPoly).
local function SoftLine(x1, y1, x2, y2, thick, col)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)

	if (len < 0.01) then return end

	dx, dy = dx / len, dy / len

	draw.NoTexture()

	for pass = 1, 2 do
		local hw = (pass == 1 and thick + 1.2 or thick) * 0.5
		local nx, ny = -dy * hw, dx * hw

		surface.SetDrawColor(col.r, col.g, col.b, pass == 1 and col.a * 0.3 or col.a)
		surface.DrawPoly({
			{x = x1 - nx, y = y1 - ny},
			{x = x2 - nx, y = y2 - ny},
			{x = x2 + nx, y = y2 + ny},
			{x = x1 + nx, y = y1 + ny}
		})
	end
end

-- Контур замкнутого многоугольника из сглаженных линий + круглые стыки.
local function SoftOutline(pts, thick, col)
	for i = 1, #pts do
		local a, b = pts[i], pts[i % #pts + 1]

		SoftLine(a.x, a.y, b.x, b.y, thick, col)
		Circle(a.x, a.y, thick * 0.5, col, 16)
	end
end

-- ----- Значки званий -----
-- Рисуются кодом (картинки не нужны). Описание значка каждого звания лежит в
-- ix.tablet.factions[<фракция>].icons (см. sh_plugin.lua). Значок вписан в квадрат size x size.

-- Закрашенный треугольник. DrawPoly требует обход по часовой, поэтому порядок вершин правим сами.
local function Tri(x1, y1, x2, y2, x3, y3, col)
	if ((x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1) < 0) then
		x2, y2, x3, y3 = x3, y3, x2, y2
	end

	draw.NoTexture()
	surface.SetDrawColor(col)
	surface.DrawPoly({{x = x1, y = y1}, {x = x2, y = y2}, {x = x3, y = y3}})
end

-- Закрашенный выпуклый четырёхугольник.
local function Quad(x1, y1, x2, y2, x3, y3, x4, y4, col)
	Tri(x1, y1, x2, y2, x3, y3, col)
	Tri(x1, y1, x3, y3, x4, y4, col)
end

-- Закрашенная звезда (острие смотрит вверх): веер треугольников от центра.
local function Star(cx, cy, ro, ri, points, col)
	local n = points * 2

	for k = 0, n - 1 do
		local a1 = -math.pi / 2 + k * math.pi * 2 / n
		local a2 = -math.pi / 2 + (k + 1) * math.pi * 2 / n
		local r1 = (k % 2 == 0) and ro or ri
		local r2 = ((k + 1) % 2 == 0) and ro or ri

		Tri(cx, cy, cx + math.cos(a1) * r1, cy + math.sin(a1) * r1, cx + math.cos(a2) * r2, cy + math.sin(a2) * r2, col)
	end
end

-- Кольцо (контур окружности из сглаженных линий).
local function RingLine(cx, cy, r, thick, col)
	local pts = {}

	for k = 0, 23 do
		local a = k * math.pi * 2 / 24

		pts[#pts + 1] = {x = cx + math.cos(a) * r, y = cy + math.sin(a) * r}
	end

	SoftOutline(pts, thick, col)
end

-- Позиции звёзд на погоне (доля высоты) и их радиус (доля size) по числу звёзд.
local STAR_V = {
	[1] = {0.5},
	[2] = {0.34, 0.66},
	[3] = {0.24, 0.5, 0.76},
	[4] = {0.18, 0.39, 0.61, 0.82}
}

local STAR_R = {0.2, 0.16, 0.125, 0.095}

local ICON_DRAW = {}

-- Рядовой: точка.
ICON_DRAW.dot = function(x, y, s, spec, col)
	Circle(x + s / 2, y + s / 2, s * 0.14, col, 24)
end

-- Лычки: n горизонтальных полосок.
ICON_DRAW.bar = function(x, y, s, spec, col)
	local n = spec.n or 1
	local th = math.max(2, s * 0.12)
	local gap = s * 0.2
	local total = th + (n - 1) * gap
	local w = s * 0.62
	local top = y + (s - total) / 2

	for i = 0, n - 1 do
		Box(math.floor(x + (s - w) / 2), math.floor(top + i * gap), math.floor(w), math.ceil(th), col)
	end
end

-- Сержантские шевроны (острие вверх), опционально с планкой снизу (старшина).
ICON_DRAW.chev = function(x, y, s, spec, col)
	local n = spec.n or 1
	local th = math.max(1.6, s * 0.085)
	local ch, sp = s * 0.2, s * 0.25
	local w = s * 0.78
	local barH = spec.bar and (s * 0.1 + th) or 0
	local total = (n - 1) * sp + ch + barH
	local top = y + (s - total) / 2
	local cx = x + s / 2

	for i = 0, n - 1 do
		local ty = top + i * sp

		SoftLine(cx - w / 2, ty + ch, cx, ty, th, col)
		SoftLine(cx, ty, cx + w / 2, ty + ch, th, col)
		Circle(cx, ty, th * 0.5, col, 12)
	end

	if (spec.bar) then
		local by = top + (n - 1) * sp + ch + s * 0.1

		SoftLine(cx - w / 2, by, cx + w / 2, by, th, col)
	end
end

-- Погон: stars звёзд. gaps задаёт вид погона:
-- 1 - простой (младшие офицеры), 2 - с двумя продольными линиями (старшие офицеры),
-- 0 - залитый погон с крупными звёздами (высший офицерский состав).
ICON_DRAW.pogon = function(x, y, s, spec, col)
	local stars = math.Clamp(spec.stars or 1, 1, 4)
	local gaps = spec.gaps or 0
	local bw, bh = s * 0.62, s * 0.96
	local bx, by = x + (s - bw) / 2, y + (s - bh) / 2
	local cx = x + s / 2
	local th = math.max(1.2, s * 0.06)

	Box(bx, by, bw, bh, ColorAlpha(col, gaps == 0 and 90 or 34))
	SoftOutline({
		{x = bx, y = by}, {x = bx + bw, y = by},
		{x = bx + bw, y = by + bh}, {x = bx, y = by + bh}
	}, th, col)

	if (gaps == 2) then
		for _, u in ipairs({0.3, 0.7}) do
			local lx = bx + bw * u

			SoftLine(lx, by + th, lx, by + bh - th, math.max(1, th * 0.8), col)
		end
	end

	-- Погон прапорщика: поперечная планка внизу и 1-2 небольшие звезды над ней.
	if (spec.stripe) then
		local sy = by + bh * 0.66
		local r = s * 0.13

		SoftLine(bx + th, sy, bx + bw - th, sy, th * 1.8, col)

		if (stars == 1) then
			Star(cx, by + bh * 0.33, r * 1.15, r * 1.15 * 0.45, 5, col)
		else
			Star(cx - s * 0.13, by + bh * 0.33, r, r * 0.45, 5, col)
			Star(cx + s * 0.13, by + bh * 0.33, r, r * 0.45, 5, col)
		end

		return
	end

	-- Звёзды.
	if (gaps == 0) then
		-- Генеральские погоны: 1-4 крупные звёзды вдоль залитого погона.
		local layout = {
			[1] = {pos = {0.5}, r = 0.27},
			[2] = {pos = {0.28, 0.72}, r = 0.19},
			[3] = {pos = {0.2, 0.5, 0.8}, r = 0.14},
			[4] = {pos = {0.15, 0.38, 0.62, 0.85}, r = 0.105}
		}
		local lay = layout[stars] or layout[1]

		for _, v in ipairs(lay.pos) do
			Star(cx, by + bh * v, s * lay.r, s * lay.r * 0.45, 5, col)
		end
	else
		for _, v in ipairs(STAR_V[stars]) do
			Star(cx, by + bh * v, s * STAR_R[stars], s * STAR_R[stars] * 0.45, 5, col)
		end
	end
end

-- Маршал: большая пятиконечная звезда (ring = true - в кольце).
ICON_DRAW.star5 = function(x, y, s, spec, col)
	local cx, cy = x + s / 2, y + s / 2

	if (spec.ring) then
		RingLine(cx, cy, s * 0.43, math.max(1.4, s * 0.07), col)
		Star(cx, cy + s * 0.02, s * 0.32, s * 0.32 * 0.45, 5, col)
	else
		Star(cx, cy + s * 0.02, s * 0.46, s * 0.46 * 0.45, 5, col)
	end
end

-- ОПГ: кольцо.
ICON_DRAW.ring = function(x, y, s, spec, col)
	RingLine(x + s / 2, y + s / 2, s * 0.32, math.max(1.5, s * 0.1), col)
end

-- ОПГ: скрещённые ножи.
ICON_DRAW.cross = function(x, y, s, spec, col)
	local th = math.max(2, s * 0.13)

	SoftLine(x + s * 0.2, y + s * 0.2, x + s * 0.8, y + s * 0.8, th, col)
	SoftLine(x + s * 0.8, y + s * 0.2, x + s * 0.2, y + s * 0.8, th, col)
	Circle(x + s / 2, y + s / 2, th * 0.55, col, 12)
end

-- ОПГ: стрела / торпеда (остриём вверх).
ICON_DRAW.arrow = function(x, y, s, spec, col)
	Tri(x + s * 0.5, y + s * 0.06, x + s * 0.86, y + s * 0.52, x + s * 0.14, y + s * 0.52, col)
	Box(math.floor(x + s * 0.38), math.floor(y + s * 0.52), math.ceil(s * 0.24), math.ceil(s * 0.4), col)
end

-- ОПГ: ромб (inner = true - с вложенным закрашенным ромбом).
ICON_DRAW.diamond = function(x, y, s, spec, col)
	local th = math.max(1.6, s * 0.09)
	local cx, cy = x + s / 2, y + s / 2

	SoftOutline({
		{x = cx, y = y + s * 0.06}, {x = x + s * 0.94, y = cy},
		{x = cx, y = y + s * 0.94}, {x = x + s * 0.06, y = cy}
	}, th, col)

	if (spec.inner) then
		local r = s * 0.2

		Quad(cx, cy - r, cx + r, cy, cx, cy + r, cx - r, cy, col)
	end
end

-- ОПГ: восьмиконечная звезда (ring = true - в кольце).
ICON_DRAW.star8 = function(x, y, s, spec, col)
	local cx, cy = x + s / 2, y + s / 2

	if (spec.ring) then
		RingLine(cx, cy, s * 0.43, math.max(1.4, s * 0.07), col)
		Star(cx, cy, s * 0.3, s * 0.12, 8, col)
	else
		Star(cx, cy, s * 0.46, s * 0.19, 8, col)
	end
end

-- ОПГ: корона.
ICON_DRAW.crown = function(x, y, s, spec, col)
	Box(math.floor(x + s * 0.12), math.floor(y + s * 0.5), math.ceil(s * 0.76), math.ceil(s * 0.3), col)
	Tri(x + s * 0.12, y + s * 0.5, x + s * 0.12, y + s * 0.22, x + s * 0.35, y + s * 0.5, col)
	Tri(x + s * 0.35, y + s * 0.5, x + s * 0.5, y + s * 0.16, x + s * 0.65, y + s * 0.5, col)
	Tri(x + s * 0.65, y + s * 0.5, x + s * 0.88, y + s * 0.22, x + s * 0.88, y + s * 0.5, col)

	Circle(x + s * 0.12, y + s * 0.2, s * 0.06, col, 12)
	Circle(x + s * 0.5, y + s * 0.13, s * 0.06, col, 12)
	Circle(x + s * 0.88, y + s * 0.2, s * 0.06, col, 12)
end

-- Значок звания rank (номер) фракции игрока в квадрате size x size с левым верхним углом (x, y).
local function RankIcon(x, y, size, rank, col)
	local char = LocalPlayer():GetCharacter()
	local faction = char and ix.faction.indices[char:GetFaction()]
	local def = faction and ix.tablet.factions[faction.uniqueID]
	local spec = def and def.icons and def.icons[rank]
	local fn = spec and ICON_DRAW[spec.type]

	if (!fn) then
		-- Значок не задан: запасной вариант - обычные шевроны.
		Chevrons(x, y, math.min(rank, 4), col, size)

		return
	end

	fn(x, y, size, spec, col)
end

UI.RankIcon = RankIcon

-- ----- Значки специализаций -----
-- Рисуются кодом, как и значки званий. Какой значок у специализации, задаёт specIcons в
-- ix.tablet.factions[<фракция>] (порядок тот же, что у specs). Каждая функция рисует значок
-- по центру (cx, cy) в квадрате s x s.
local SPEC_DRAW = {}

-- Дуга окружности от угла a1 до a2 (радианы) из сглаженных отрезков.
local function Arc(cx, cy, r, a1, a2, thick, col)
	local px, py

	for k = 0, 8 do
		local a = a1 + (a2 - a1) * k / 8
		local x, y = cx + math.cos(a) * r, cy + math.sin(a) * r

		if (px) then SoftLine(px, py, x, y, thick, col) end

		px, py = x, y
	end
end

-- Медик: медицинский крест.
SPEC_DRAW.cross = function(cx, cy, s, col)
	local l, t = s * 0.34, s * 0.11

	Quad(cx - l, cy - t, cx + l, cy - t, cx + l, cy + t, cx - l, cy + t, col)
	Quad(cx - t, cy - l, cx + t, cy - l, cx + t, cy + l, cx - t, cy + l, col)
end

-- Инженер: шестерёнка (кольцо с восемью зубцами).
SPEC_DRAW.gear = function(cx, cy, s, col)
	RingLine(cx, cy, s * 0.22, math.max(1.6, s * 0.1), col)

	for k = 0, 7 do
		local a = k * math.pi / 4
		local ca, sa = math.cos(a), math.sin(a)
		local r1, r2, hw = s * 0.24, s * 0.4, s * 0.075
		local nx, ny = -sa * hw, ca * hw

		Quad(
			cx + ca * r1 - nx, cy + sa * r1 - ny, cx + ca * r2 - nx, cy + sa * r2 - ny,
			cx + ca * r2 + nx, cy + sa * r2 + ny, cx + ca * r1 + nx, cy + sa * r1 + ny, col
		)
	end

	Circle(cx, cy, s * 0.07, col, 12)
end

-- Связист: точка-источник и три дуги «радиоволн».
SPEC_DRAW.signal = function(cx, cy, s, col)
	local th = math.max(1.5, s * 0.08)
	local oy = cy + s * 0.22

	Circle(cx, oy, s * 0.07, col, 12)

	for _, r in ipairs({0.18, 0.31, 0.44}) do
		Arc(cx, oy, s * r, -math.pi * 0.75, -math.pi * 0.25, th, col)
	end
end

-- Сапёр: знак опасности (треугольник с восклицательным знаком).
SPEC_DRAW.hazard = function(cx, cy, s, col)
	local th = math.max(1.5, s * 0.09)

	SoftOutline({
		{x = cx, y = cy - s * 0.38},
		{x = cx + s * 0.42, y = cy + s * 0.32},
		{x = cx - s * 0.42, y = cy + s * 0.32}
	}, th, col)

	SoftLine(cx, cy - s * 0.1, cx, cy + s * 0.08, th, col)
	Circle(cx, cy + s * 0.2, th * 0.6, col, 12)
end

-- Снайпер: прицельная сетка.
SPEC_DRAW.scope = function(cx, cy, s, col)
	local th = math.max(1.4, s * 0.075)
	local a, b = s * 0.1, s * 0.46

	RingLine(cx, cy, s * 0.24, th, col)
	SoftLine(cx - b, cy, cx - a, cy, th, col)
	SoftLine(cx + a, cy, cx + b, cy, th, col)
	SoftLine(cx, cy - b, cx, cy - a, th, col)
	SoftLine(cx, cy + a, cx, cy + b, th, col)
	Circle(cx, cy, th * 0.7, col, 10)
end

-- Штурмовик: щит.
SPEC_DRAW.shield = function(cx, cy, s, col)
	local th = math.max(1.5, s * 0.085)
	local pts = {
		{x = cx - s * 0.32, y = cy - s * 0.34},
		{x = cx + s * 0.32, y = cy - s * 0.34},
		{x = cx + s * 0.32, y = cy + s * 0.04},
		{x = cx, y = cy + s * 0.42},
		{x = cx - s * 0.32, y = cy + s * 0.04}
	}

	Poly(ColorAlpha(col, 70), pts)
	SoftOutline(pts, th, col)
	SoftLine(cx, cy - s * 0.34, cx, cy + s * 0.42, th * 0.8, col)
end

-- Разведчик: глаз.
SPEC_DRAW.eye = function(cx, cy, s, col)
	local up, down = {}, {}

	for k = 0, 8 do
		local t = k / 4 - 1
		local ex, ey = cx + t * s * 0.46, s * 0.24 * (1 - t * t)

		up[#up + 1] = {x = ex, y = cy - ey}
		down[#down + 1] = {x = ex, y = cy + ey}
	end

	-- Замкнутый контур: верхнее веко слева направо, нижнее — справа налево.
	local pts = {}

	for k = 1, #up do pts[#pts + 1] = up[k] end
	for k = #down - 1, 2, -1 do pts[#pts + 1] = down[k] end

	SoftOutline(pts, math.max(1.5, s * 0.08), col)
	Circle(cx, cy, s * 0.13, col, 20)
end

-- Тип значка и цвет специализации name (по specs / specIcons из данных планшета).
local function SpecLook(name)
	local st = ix.tablet.state
	local index = st and st.specs and table.KeyFromValue(st.specs, name)
	local def = index and st.specIcons and st.specIcons[index]
	local col = def and def.color

	if (istable(col)) then
		def.rgb = def.rgb or Color(col[1], col[2], col[3])
		col = def.rgb
	else
		col = C[col] or C.info
	end

	return def and def.type, col
end

-- Значок специализации name в квадрате size x size с левым верхним углом (x, y).
local function SpecIcon(x, y, size, name)
	local kind, col = SpecLook(name)
	local fn = kind and SPEC_DRAW[kind]

	if (fn) then
		fn(x + size / 2, y + size / 2, size, col)
	else
		-- Значок не задан: первая буква названия.
		draw.SimpleText(utf8.char(utf8.codepoint(name, 1)), "ixTabletS", x + size / 2, y + size / 2, col, 1, 1)
	end
end

-- Круглая отметка со значком специализации (кружок с цветным кольцом).
local function SpecBadge(x, y, size, name)
	local _, col = SpecLook(name)
	local r = size / 2

	Circle(x + r, y + r, r, ColorAlpha(C.bg, 235), 32)
	Ring(x + r, y + r, r - 0.75, ColorAlpha(col, 210), 1.5)
	SpecIcon(x + size * 0.14, y + size * 0.14, size * 0.72, name)
end

-- Вешает отметку специализации в правый нижний угол аватарки.
local function AvatarBadge(av, spec)
	if (!spec) then return end

	local over = av.PaintOver

	av.PaintOver = function(s, w, h)
		if (over) then over(s, w, h) end

		SpecBadge(w - S(28), h - S(28), S(26), spec)
	end
end

local function Greeting()
	local h = tonumber(os.date("%H"))

	if (h < 6) then return "Доброй ночи" end
	if (h < 12) then return "Доброе утро" end
	if (h < 18) then return "Добрый день" end

	return "Добрый вечер"
end

local function SortOrders(list)
	local t = table.Copy(list)

	table.sort(t, function(a, b)
		local ap, bp = a.pinned and true or false, b.pinned and true or false

		if (ap != bp) then return ap end

		return a.time > b.time
	end)

	return t
end

-- Списки выговоров / поощрений.
local function AddEntries(scroll, list, col, emptyText, onDelete)
	if (#list == 0) then
		local l = Label(scroll, emptyText, "ixTabletS", C.dim)
		l:Dock(TOP)

		return
	end

	for i = #list, 1, -1 do
		local rec = list[i]
		local lines = Wrap(rec.text, S(340), "ixTabletS")
		local row = scroll:Add("EditablePanel")

		row:Dock(TOP)
		row:DockMargin(0, 0, S(8), S(6))
		row:SetTall(S(34) + #lines * S(18))

		row.Paint = function(_, w, h)
			Box(0, 0, w, h, C.panel)
			Outline(0, 0, w, h, C.line)
			Box(0, 0, S(3), h, col)
			draw.SimpleText(rec.by .. " — " .. DateStr(rec.time), "ixTabletT", S(14), S(8), C.dim)

			for k, line in ipairs(lines) do
				draw.SimpleText(line, "ixTabletS", S(14), S(26) + (k - 1) * S(18), C.text)
			end
		end

		if (onDelete) then
			local del = row:Add("ixTabletButton")
			del:SetSize(S(60), S(22))
			del:SetLabel("Снять")
			del.col = C.danger
			del.DoClick = function() onDelete(i) end

			row.PerformLayout = function(_, w) del:SetPos(w - S(68), S(6)) end
		end
	end
end

-- ========== Основной планшет ==========

local PANEL = {}

function PANEL:Init()
	-- Цветовая схема по фракции игрока (theme в ix.tablet.factions).
	UI.SyncTheme()

	local h = ScrH() * 0.82
	local w = h * 1600 / 1067

	if (w > ScrW() * 0.96) then
		w = ScrW() * 0.96
		h = w * 1067 / 1600
	end

	self:SetSize(w, h)
	self:Center()

	-- Затемнение фона; клик по нему закрывает планшет.
	self.backdrop = vgui.Create("DPanel")
	self.backdrop:SetSize(ScrW(), ScrH())
	self.backdrop:SetPos(0, 0)
	self.backdrop:MakePopup()
	self.backdrop:SetKeyboardInputEnabled(false)
	self.backdrop:SetAlpha(0)
	self.backdrop:AlphaTo(255, 0.25, 0)
	self.backdrop.Paint = function(_, sw, sh)
		surface.SetDrawColor(0, 0, 0, 150)
		surface.DrawRect(0, 0, sw, sh)
	end
	self.backdrop.OnMousePressed = function(_, code)
		if (code == MOUSE_LEFT) then self:Close() end
	end

	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.25, 0)

	self.frame = Material("tablet/tablet.png", "smooth mips")
	self.tab = "home"
	self.mapView = nil
	self.mapLayers = {grid = true, markers = true, allies = true}
	self.battery = math.random(58, 96)

	-- Область "стекла" на картинке планшета.
	self.screen = self:Add("EditablePanel")
	self.screen:SetPos(w * 0.150, h * 0.160)
	self.screen:SetSize(w * 0.712, h * 0.675)

	self.screen.Paint = function(_, sw, sh)
		Box(0, 0, sw, sh, C.bg)
	end

	-- Блики стекла и всплывающие уведомления.
	self.screen.PaintOver = function(_, sw, sh)
		Outline(0, 0, sw, sh, Color(0, 0, 0, 160))

		local t = self.toast

		if (t and CurTime() < t.die) then
			local a = math.Clamp((t.die - CurTime()) * 4, 0, 1) * 255

			surface.SetFont("ixTabletS")
			local tw = surface.GetTextSize(t.text)
			local bx, by, bw, bh = sw / 2 - tw / 2 - S(16), sh - S(50), tw + S(32), S(34)

			Box(bx, by, bw, bh, Color(C.panel.r, C.panel.g, C.panel.b, a))
			Outline(bx, by, bw, bh, ColorAlpha(t.col, a))
			Box(bx, by, S(3), bh, ColorAlpha(t.col, a))
			draw.SimpleText(t.text, "ixTabletS", sw / 2, by + bh / 2, ColorAlpha(t.col, a), 1, 1)
		end
	end

	-- Строка состояния
	local bar = self.screen:Add("EditablePanel")
	bar:Dock(TOP)
	bar:SetTall(S(22))
	bar.Paint = function(_, bw, bh)
		Box(0, 0, bw, bh, Color(8, 10, 8))

		for i = 1, 4 do
			Box(S(10) + (i - 1) * S(5), bh - S(5) - i * S(3), S(3), i * S(3), i <= 3 and C.text or C.line)
		end

		draw.SimpleText("ЗАЩИЩЁННАЯ СЕТЬ", "ixTabletT", S(36), bh / 2, C.dim, 0, 1)

		local x = bw - S(10)
		draw.SimpleText(os.date("%H:%M"), "ixTabletT", x, bh / 2, C.text, TEXT_ALIGN_RIGHT, 1)

		x = x - S(48)
		Outline(x - S(22), bh / 2 - S(5), S(20), S(10), C.dim)
		Box(x - S(2), bh / 2 - S(2), S(2), S(4), C.dim)
		Box(x - S(21), bh / 2 - S(4), S(18) * self.battery / 100, S(8), self.battery > 25 and C.ok or C.danger)
		draw.SimpleText(self.battery .. "%", "ixTabletT", x - S(28), bh / 2, C.dim, TEXT_ALIGN_RIGHT, 1)

		local st = ix.tablet.state

		-- Боевая готовность фракции (выше мирного времени) — мигающий индикатор по центру.
		if (st and st.alert and st.alert.level > 1) then
			local lv = ix.tablet.alertLevels[st.alert.level]

			if (lv) then
				local pulse = st.alert.level >= 3 and (0.65 + 0.35 * math.sin(CurTime() * 4)) or 1

				draw.SimpleText("● ГОТОВНОСТЬ: " .. lv.short, "ixTabletT", bw / 2, bh / 2, ColorAlpha(ix.tablet.AlertColor(st.alert.level), 255 * pulse), 1, 1)
			end
		end

		if (st and st.unread > 0) then
			local mx = x - S(78)
			UI.Icon("mail", mx, bh / 2 - S(7), S(14), C.warn)
			draw.SimpleText(st.unread, "ixTabletT", mx + S(18), bh / 2, C.warn, 0, 1)
		end
	end

	self.area = self.screen:Add("EditablePanel")
	self.area:Dock(FILL)

	-- Кнопка питания на рамке закрывает планшет.
	local power = self:Add("DButton")
	power:SetText("")
	power:SetPos(w * 0.903, h * 0.515)
	power:SetSize(w * 0.045, h * 0.075)
	power:SetTooltip("Выключить")
	power.Paint = function() end
	power.DoClick = function() self:Close() end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(255, 255, 255, 255)
	surface.SetMaterial(self.frame)

	-- Анизотропная фильтрация убирает пикселизацию рамки при масштабировании.
	render.PushFilterMag(TEXFILTER.ANISOTROPIC)
	render.PushFilterMin(TEXFILTER.ANISOTROPIC)
	surface.DrawTexturedRect(0, 0, w, h)
	render.PopFilterMin()
	render.PopFilterMag()
end

function PANEL:Think()
	if (!self.closing and input.IsKeyDown(KEY_ESCAPE)) then
		gui.HideGameUI()
		self:Close()
	end
end

function PANEL:Close()
	if (self.closing) then return end

	self.closing = true
	ix.tablet.Send("close")
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	if (IsValid(self.backdrop)) then
		self.backdrop:AlphaTo(0, 0.15, 0)
	end

	self:AlphaTo(0, 0.15, 0, function()
		if (IsValid(self)) then self:Remove() end
	end)
end

function PANEL:OnRemove()
	if (IsValid(self.backdrop)) then
		self.backdrop:Remove()
	end

	if (ix.tablet.panel == self) then
		ix.tablet.panel = nil
	end
end

function PANEL:Toast(text, isError)
	self.toast = {text = text, col = isError and C.danger or C.ok, die = CurTime() + 3}
end

function PANEL:ClearScreen()
	self.area:Clear()
	self.inMain = false
end

function PANEL:OnResponse(action, data)
	if (action == "sync") then
		local old = ix.tablet.state

		data.positions = old and old.positions or {}
		data.recv = CurTime()
		data.me.color = Color(data.me.color.r, data.me.color.g, data.me.color.b)
		ix.tablet.state = data

		-- Планшет мог попасть к бойцу другой фракции — оформление берём по владельцу устройства.
		if (data.me.faction and data.me.faction != UI.themeFaction) then
			UI.SetFactionTheme(data.me.faction)
		end

		if (data.saved) then
			self.selNote = data.saved
		elseif (data.cleared) then
			self.selNote = nil
		end

		if (data.orderPosted) then
			self.orderCompose = false
		end

		if (data.sent) then
			self.msgMode = "inbox"
			self.msgTo = nil
		end

		if (data.toast) then
			self:Toast(data.toast, false)
		end

		if (!self.inMain) then
			self:ShowMain()
		else
			self:RefreshSidebar()
			self:SwitchTab(self.tab, true)
		end
	elseif (action == "error") then
		self:Toast(data.msg or "Ошибка", true)
	elseif (action == "positions") then
		if (ix.tablet.state) then
			ix.tablet.state.positions = data.list or {}
		end
	elseif (action == "kicked") then
		self:Close()
	end
end

-- ----- Экран входа -----

function PANEL:ShowLogin()
	self:ClearScreen()

	local register = !self.hasAccount
	local char = LocalPlayer():GetCharacter()
	local faction = char and ix.faction.indices[char:GetFaction()]
	local fname = faction and faction.name or "—"
	local fcol = faction and faction.color or C.accent

	local p = self.area:Add("EditablePanel")
	p:Dock(FILL)

	p.Paint = function(_, w, h)
		-- Верхняя плашка
		Box(0, 0, w, S(24), C.panel)
		Box(0, S(24), w, 1, C.line)
		draw.SimpleText("ТОЛЬКО ДЛЯ СЛУЖЕБНОГО ПОЛЬЗОВАНИЯ", "ixTabletT", w / 2, S(12), C.warn, 1, 1)

		-- Левая часть: часы и фракция
		local lx = S(48)
		draw.SimpleText(os.date("%H:%M"), "ixTabletClock", lx, h * 0.2, C.text)
		draw.SimpleText(DateLong(), "ixTabletM", lx + S(4), h * 0.2 + S(80), C.dim)

		local sy = h * 0.2 + S(140)
		local sh = S(46)

		local shield = {
			{x = lx, y = sy}, {x = lx + sh, y = sy}, {x = lx + sh, y = sy + sh * 0.55},
			{x = lx + sh / 2, y = sy + sh * 1.1}, {x = lx, y = sy + sh * 0.55}
		}

		Poly(ColorAlpha(fcol, 60), shield)
		SoftOutline(shield, S(2), ColorAlpha(fcol, 255))

		draw.SimpleText(fname, "ixTabletM", lx + sh + S(16), sy + S(4), C.text)
		draw.SimpleText("Служебный терминал", "ixTabletS", lx + sh + S(16), sy + S(28), C.dim)

		-- Разделитель
		Box(w * 0.5, S(48), 1, h - S(96), C.line)

		draw.SimpleText("Несанкционированный доступ преследуется.", "ixTabletT", lx, h - S(24), C.dim, 0, 1)
	end

	local box = p:Add("EditablePanel")
	box:SetSize(S(320), register and S(330) or S(270))

	box.Paint = function(_, w)
		draw.SimpleText(register and "Регистрация" or "Авторизация", "ixTabletL", 0, 0, C.text)
		draw.SimpleText(register and "Логин назначен автоматически — придумайте пароль" or "Введите данные доступа", "ixTabletS", 0, S(32), C.dim)
		Box(0, S(60), S(44), 1, C.accent)
	end

	p.PerformLayout = function(_, w, h)
		box:SetPos(w * 0.5 + (w * 0.5 - box:GetWide()) / 2, (h - box:GetTall()) / 2 + S(12))
	end

	local login = box:Add("DTextEntry")
	login:SetPos(0, S(80))
	login:SetSize(S(320), S(42))
	StyleEntry(login, "ixTabletM")
	login.ph = "Логин"

	-- При регистрации логин берётся из ника персонажа и не редактируется.
	if (register) then
		login:SetText(self.regLogin or "")
		login:SetEditable(false)
	end

	local pass = box:Add("DTextEntry")
	pass:SetPos(0, S(132))
	pass:SetSize(S(320), S(42))
	StyleEntry(pass, "ixTabletM")
	pass.isPassword = true
	pass.ph = "Пароль"

	local y = S(188)

	if (register) then
		local hint = Label(box, "Логин — ник вашего персонажа, он понадобится\nдля входа. Пароль: от 4 символов. Данные\nпривязаны к вашему персонажу.", "ixTabletT", C.dim)
		hint:SetPos(0, y)
		y = y + S(58)
	end

	local go = box:Add("ixTabletButton")
	go:SetPos(0, y + S(8))
	go:SetSize(S(320), S(42))
	go:SetLabel(register and "Зарегистрироваться" or "Войти")

	local function Submit()
		if (register) then
			ix.tablet.Send("register", {pass = pass:GetValue()})
		else
			ix.tablet.Send("login", {login = login:GetValue(), pass = pass:GetValue()})
		end
	end

	go.DoClick = Submit
	login.OnEnter = function() pass:RequestFocus() end
	pass.OnEnter = Submit

	if (register) then
		pass:RequestFocus()
	else
		login:RequestFocus()
	end
end

-- ----- Экран загрузки после входа -----

function PANEL:StartBoot()
	local sw, sh = self.screen:GetSize()
	local boot = self.screen:Add("EditablePanel")

	boot:SetPos(0, S(22))
	boot:SetSize(sw, sh - S(22))
	boot:SetZPos(100)
	boot.start = CurTime()

	local steps = {"Проверка ключа доступа…", "Синхронизация данных…", "Загрузка профиля…", "Готово"}

	boot.Paint = function(s, w, h)
		local t = CurTime() - s.start
		local prog = math.Clamp(t / 1.3, 0, 1)
		local cx, cy = w / 2, h / 2 - S(24)

		Box(0, 0, w, h, C.bg)
		Ring(cx, cy, S(34), ColorAlpha(C.accent, 70))
		Circle(cx, cy, S(5), C.accent)

		-- Дуга спиннера: много коротких сегментов со сглаженной толщиной.
		for i = 0, 29 do
			local a1, a2 = t * 4 + i * 0.04, t * 4 + (i + 1) * 0.04

			SoftLine(cx + math.cos(a1) * S(34), cy + math.sin(a1) * S(34), cx + math.cos(a2) * S(34), cy + math.sin(a2) * S(34), S(2), ColorAlpha(C.accent, 255 - i * 8))
		end

		local bw = S(240)
		Outline(cx - bw / 2, cy + S(62), bw, S(6), C.line)
		Box(cx - bw / 2 + 1, cy + S(63), (bw - 2) * prog, S(4), C.accent)

		draw.SimpleText(steps[math.min(#steps, 1 + math.floor(prog * #steps))], "ixTabletS", cx, cy + S(84), C.dim, 1, 1)
	end

	boot.Think = function(s)
		if (CurTime() - s.start > 1.5 and !s.fading) then
			s.fading = true
			s:AlphaTo(0, 0.3, 0, function()
				if (IsValid(s)) then s:Remove() end
			end)
		end
	end
end

-- ----- Главный экран -----

function PANEL:ShowMain()
	self:ClearScreen()
	self.inMain = true

	local top = self.area:Add("EditablePanel")
	top:Dock(TOP)
	top:SetTall(S(46))
	top.Paint = function(_, w, h)
		local me = ix.tablet.state.me

		Box(0, 0, w, h, C.panel)
		Box(0, h - 1, w, 1, C.line)
		Circle(S(20), h / 2, S(4), me.color, 32)
		draw.SimpleText(me.factionName, "ixTabletS", S(32), h / 2, C.text, 0, 1)
		draw.SimpleText(me.rankName .. " — " .. me.name, "ixTabletS", w - S(110), h / 2, C.dim, TEXT_ALIGN_RIGHT, 1)
	end

	local out = top:Add("ixTabletButton")
	out:SetSize(S(80), S(28))
	out:SetLabel("Выйти")
	out.col = C.dim
	out.DoClick = function() self:Close() end
	top.PerformLayout = function(_, w, h) out:SetPos(w - S(92), (h - S(28)) / 2) end

	self.side = self.area:Add("EditablePanel")
	self.side:Dock(LEFT)
	self.side:SetWide(S(168))
	self.side.Paint = function(_, w, h)
		Box(w - 1, 0, 1, h, C.line)
	end

	self:RefreshSidebar()

	self.content = self.area:Add("EditablePanel")
	self.content:Dock(FILL)
	self.content:DockPadding(S(16), S(14), S(16), S(14))

	self:SwitchTab(self.tab, true)

	if (!self.booted) then
		self.booted = true
		self:StartBoot()
	end
end

function PANEL:RefreshSidebar()
	local st = ix.tablet.state
	self.side:Clear()

	local tabs = {
		{"home", "Главная", "home"},
		{"roster", "Состав", "people"},
		{"orders", "Приказы", "flag"},
		{"messages", "Сообщения", "mail"},
		{"notes", "Записки", "doc"},
		{"map", "Карта", "map"}
	}

	-- Вкладка высшего командования (звания от leaderFrom, см. sh_plugin.lua).
	if (st.me.leader) then
		tabs[#tabs + 1] = {"staff", "Ставка", "star"}
	end

	if (st.me.canManage) then
		tabs[#tabs + 1] = {"log", "Журнал", "log"}
	end

	tabs[#tabs + 1] = {"profile", "Профиль", "user"}

	for _, t in ipairs(tabs) do
		local b = self.side:Add("DButton")
		b:SetText("")
		b:Dock(TOP)
		b:SetTall(S(44))
		b.hover = 0
		b.bar = self.tab == t[1] and 1 or 0

		b.Think = function(s)
			s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0)
			s.bar = Lerp(FrameTime() * 12, s.bar, self.tab == t[1] and 1 or 0)
		end

		b.Paint = function(s, w, h)
			Box(0, 0, w - 1, h, ColorAlpha(C.accent, s.bar * 18 + s.hover * 10))
			Box(0, h * (1 - s.bar) / 2, S(3), h * s.bar, C.accent)

			local col = s.bar > 0.5 and C.text or C.dim
			UI.Icon(t[3], S(18), h / 2 - S(9), S(18), s.bar > 0.5 and C.accent or C.dim)
			draw.SimpleText(t[2], "ixTabletS", S(48), h / 2, col, 0, 1)

			if (t[1] == "messages" and ix.tablet.state.unread > 0) then
				local bx = w - S(26)

				Circle(bx, h / 2, S(9), C.warn)
				draw.SimpleText(ix.tablet.state.unread, "ixTabletT", bx, h / 2, Color(20, 20, 20), 1, 1)
			end
		end

		b.DoClick = function()
			if (self.tab != t[1]) then
				self:SwitchTab(t[1])
			end
		end
	end
end

function PANEL:SwitchTab(name, refresh)
	if (name == "log" and !ix.tablet.state.me.canManage) then
		name = "home"
	end

	if (name == "staff" and !ix.tablet.state.me.leader) then
		name = "home"
	end

	-- Вкладки из других файлов (например, «Ставка» из cl_tabletstaff.lua) лежат в ix.tablet.tabs.
	local build = self["Tab_" .. name] or (ix.tablet.tabs and ix.tablet.tabs[name])

	if (!build) then
		name = "home"
		build = self.Tab_home
	end

	self.tab = name
	self.content:Clear()

	local p = self.content:Add("EditablePanel")
	p:Dock(FILL)
	build(self, p)

	if (!refresh) then
		p:SetAlpha(0)
		p:AlphaTo(255, 0.18, 0)
	end
end

-- ----- Вкладка: Главная -----

function PANEL:Tab_home(p)
	local st = ix.tablet.state
	local me = st.me

	local top = p:Add("EditablePanel")
	top:Dock(TOP)
	top:SetTall(S(104))
	top:DockMargin(0, 0, 0, S(10))

	top.Paint = function(_, w, h)
		Box(0, 0, w, h, C.panel)
		Outline(0, 0, w, h, C.line)
		Box(0, 0, S(3), h, me.color)

		draw.SimpleText(Greeting() .. ",", "ixTabletS", S(110), S(16), C.dim)
		draw.SimpleText(me.name, "ixTabletL", S(110), S(34), C.text)
		draw.SimpleText(me.rankName .. (me.spec and ("  |  " .. me.spec) or "") .. "  |  " .. me.factionName, "ixTabletS", S(110), S(70), C.accent)

		RankIcon(w - S(69), S(16), S(44), me.rank, C.accent)
		draw.SimpleText("звание " .. me.rank .. "/" .. #st.ranks, "ixTabletT", w - S(47), h - S(14), C.dim, 1, 1)
	end

	local av = Avatar(top, me.model, S(76))
	av:SetPos(S(18), S(14))
	AvatarBadge(av, me.spec)

	-- Боевая готовность выше мирного времени — полоса под шапкой.
	local al = st.alert
	local alv = al and al.level > 1 and ix.tablet.alertLevels[al.level]

	if (alv) then
		local strip = p:Add("EditablePanel")

		strip:Dock(TOP)
		strip:SetTall(S(34))
		strip:DockMargin(0, 0, 0, S(10))

		strip.Paint = function(_, w, h)
			local col = ix.tablet.AlertColor(al.level)
			local text = "БОЕВАЯ ГОТОВНОСТЬ: " .. alv.name

			if (al.note and al.note != "") then text = text .. "  —  " .. al.note end

			Box(0, 0, w, h, ColorAlpha(col, 26))
			Outline(0, 0, w, h, ColorAlpha(col, 150))
			Box(0, 0, S(4), h, col)
			draw.SimpleText(Trunc(text, w - S(28), "ixTabletS"), "ixTabletS", S(16), h / 2, col, 0, 1)
		end
	end

	local stats = p:Add("EditablePanel")
	stats:Dock(TOP)
	stats:SetTall(S(64))
	stats:DockMargin(0, 0, 0, S(10))

	local items = {
		{"В СОСТАВЕ", st.stats.total, C.text, "roster"},
		{"НА СВЯЗИ", st.stats.online, C.ok, "roster"},
		{"СООБЩЕНИЙ", st.unread, st.unread > 0 and C.warn or C.dim, "messages"},
		{"ПРИКАЗОВ", #st.orders, C.accent, "orders"}
	}

	local btns = {}

	for i, it in ipairs(items) do
		local b = stats:Add("DButton")
		b:SetText("")
		b.hover = 0

		b.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

		b.Paint = function(s, w, h)
			Box(0, 0, w, h, ColorAlpha(C.accent, s.hover * 12))
			Box(0, 0, w, h, C.panel)
			Box(0, 0, w, h, ColorAlpha(C.accent, s.hover * 14))
			Outline(0, 0, w, h, s.hover > 0.5 and C.accent or C.line)
			draw.SimpleText(it[1], "ixTabletT", S(12), S(14), C.dim, 0, 1)
			draw.SimpleText(it[2], "ixTabletXL", S(12), h - S(8), it[3], 0, TEXT_ALIGN_BOTTOM)
		end

		b.DoClick = function() self:SwitchTab(it[4]) end
		btns[i] = b
	end

	stats.PerformLayout = function(_, w, h)
		local gap = S(8)
		local bw = (w - gap * 3) / 4

		for i, b in ipairs(btns) do
			b:SetPos((i - 1) * (bw + gap), 0)
			b:SetSize(bw, h)
		end
	end

	local row = p:Add("EditablePanel")
	row:Dock(FILL)

	local left = Card(row, "ПОСЛЕДНИЕ ПРИКАЗЫ")
	left:Dock(LEFT)

	local right = Card(row, "НА СВЯЗИ")
	right:Dock(FILL)
	right:DockMargin(S(10), 0, 0, 0)

	row.PerformLayout = function(_, w) left:SetWide(w * 0.58) end

	local orders = SortOrders(st.orders)

	if (#orders == 0) then
		local l = Label(left, "Активных приказов нет", "ixTabletS", C.dim)
		l:Dock(TOP)
	end

	for i = 1, math.min(3, #orders) do
		local o = orders[i]
		local r = left:Add("DButton")

		r:SetText("")
		r:Dock(TOP)
		r:SetTall(S(50))
		r:DockMargin(0, 0, 0, S(6))
		r.hover = 0

		r.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

		r.Paint = function(s, w, h)
			Box(0, 0, w, h, ColorAlpha(C.accent, s.hover * 14))
			Box(0, 0, S(3), h, PR_COL[o.priority] or C.dim)

			local tx = w - S(8)
			if (o.pinned) then tx = Pill(tx, S(7), "ЗАКРЕПЛЁН", C.accent) end
			if (o.priority > 1) then Pill(tx, S(7), PR_TAG[o.priority], PR_COL[o.priority]) end

			draw.SimpleText(Trunc(o.title, w - S(150), "ixTabletS"), "ixTabletS", S(12), S(14), C.text, 0, 1)
			draw.SimpleText(Trunc(o.text, w - S(24), "ixTabletT"), "ixTabletT", S(12), S(32), C.dim, 0, 1)
			draw.SimpleText(Ago(o.time), "ixTabletT", w - S(8), h - S(10), C.dim, TEXT_ALIGN_RIGHT, 1)
		end

		r.DoClick = function() self:SwitchTab("orders") end
	end

	local scroll = right:Add("DScrollPanel")
	scroll:Dock(FILL)
	StyleScroll(scroll)

	local online = {}

	for _, e in ipairs(st.roster) do
		if (e.online) then online[#online + 1] = e end
	end

	table.sort(online, function(a, b) return a.rank > b.rank end)

	if (#online == 0) then
		local l = Label(scroll, "Никого нет на связи", "ixTabletS", C.dim)
		l:Dock(TOP)
	end

	for _, e in ipairs(online) do
		local r = scroll:Add("EditablePanel")

		r:Dock(TOP)
		r:SetTall(S(36))
		r:DockMargin(0, 0, S(6), 0)

		r.Paint = function(_, w, h)
			Circle(S(6), h / 2, S(4), C.ok, 32)
			draw.SimpleText(Trunc(e.name, w - S(64), "ixTabletS"), "ixTabletS", S(18), h / 2 - S(7), C.text, 0, 1)
			draw.SimpleText(st.ranks[e.rank] or "?", "ixTabletT", S(18), h / 2 + S(9), C.dim, 0, 1)
			RankIcon(w - S(32), h / 2 - S(12), S(24), e.rank, C.dim)
		end
	end
end

-- ----- Вкладка: Профиль -----

function PANEL:Tab_profile(p)
	local st = ix.tablet.state
	local me = st.me

	PageHeader(p, "Профиль", "логин: " .. me.login .. "   |   ID: " .. tostring(me.id))

	local info = p:Add("EditablePanel")
	info:Dock(TOP)
	info:SetTall(S(104))
	info:DockMargin(0, 0, 0, S(10))

	info.Paint = function(_, w, h)
		Box(0, 0, w, h, C.panel)
		Outline(0, 0, w, h, C.line)

		draw.SimpleText(me.name, "ixTabletL", S(110), S(10), C.text)
		draw.SimpleText(me.rankName .. "  (" .. me.rank .. "/" .. #st.ranks .. ")" .. (me.spec and ("  |  " .. me.spec) or ""), "ixTabletS", S(110), S(44), C.accent)
		draw.SimpleText("В составе с " .. os.date("%d.%m.%Y", me.since), "ixTabletT", S(110), S(66), C.dim)
		draw.SimpleText("Доступ: " .. (me.canManage and "командный состав" or "стандартный"), "ixTabletT", S(110), S(82), C.dim)

		RankIcon(w - S(66), S(14), S(44), me.rank, C.accent)
	end

	local av = Avatar(info, me.model, S(76))
	av:SetPos(S(18), S(14))
	AvatarBadge(av, me.spec)

	-- Смена пароля
	local pw = Card(p, "СМЕНА ПАРОЛЯ")
	pw:Dock(BOTTOM)
	pw:SetTall(S(92))
	pw:DockMargin(0, S(10), 0, 0)

	local row = pw:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(S(34))

	local old = row:Add("DTextEntry")
	old:Dock(LEFT)
	old:SetWide(S(200))
	StyleEntry(old)
	old.isPassword = true
	old.ph = "Текущий пароль"

	local new = row:Add("DTextEntry")
	new:Dock(LEFT)
	new:DockMargin(S(8), 0, 0, 0)
	new:SetWide(S(200))
	StyleEntry(new)
	new.isPassword = true
	new.ph = "Новый пароль"

	local go = row:Add("ixTabletButton")
	go:Dock(FILL)
	go:DockMargin(S(8), 0, 0, 0)
	go:SetLabel("Изменить")
	go.DoClick = function()
		ix.tablet.Send("passwd", {old = old:GetValue(), new = new:GetValue()})
	end

	-- Выговоры / поощрения
	local mode = self.profileList or "rep"
	local tog = p:Add("EditablePanel")
	tog:Dock(TOP)
	tog:SetTall(S(30))
	tog:DockMargin(0, 0, 0, S(8))

	local tRep = tog:Add("ixTabletToggle")
	tRep:Dock(LEFT)
	tRep:SetWide(S(170))
	tRep:SetLabel("Выговоры (" .. #me.reprimands .. ")")
	tRep.col = C.danger
	tRep.on = mode == "rep"

	local tCom = tog:Add("ixTabletToggle")
	tCom:Dock(LEFT)
	tCom:DockMargin(S(8), 0, 0, 0)
	tCom:SetWide(S(170))
	tCom:SetLabel("Поощрения (" .. #me.commends .. ")")
	tCom.col = C.ok
	tCom.on = mode == "com"

	tRep.DoClick = function() self.profileList = "rep" self:SwitchTab("profile", true) end
	tCom.DoClick = function() self.profileList = "com" self:SwitchTab("profile", true) end

	local scroll = p:Add("DScrollPanel")
	scroll:Dock(FILL)
	StyleScroll(scroll)

	if (mode == "rep") then
		AddEntries(scroll, me.reprimands, C.danger, "Выговоров нет")
	else
		AddEntries(scroll, me.commends, C.ok, "Поощрений пока нет")
	end
end

-- ----- Вкладка: Состав -----

function PANEL:Tab_roster(p)
	local st = ix.tablet.state

	PageHeader(p, "Личный состав", st.stats.total .. " чел.   |   на связи: " .. st.stats.online)

	local left = p:Add("EditablePanel")
	left:Dock(LEFT)
	left:SetWide(S(300))
	left:DockMargin(0, 0, S(14), 0)

	local search = left:Add("DTextEntry")
	search:Dock(TOP)
	search:SetTall(S(32))
	search:DockMargin(0, 0, S(8), S(6))
	StyleEntry(search)
	search.ph = "Поиск по имени"
	search:SetText(self.rosterSearch or "")

	local filt = left:Add("EditablePanel")
	filt:Dock(TOP)
	filt:SetTall(S(28))
	filt:DockMargin(0, 0, S(8), S(6))

	local fAll = filt:Add("ixTabletToggle")
	fAll:Dock(LEFT)
	fAll:SetWide(S(136))
	fAll:SetLabel("Все")
	fAll.on = !self.rosterOnline

	local fOn = filt:Add("ixTabletToggle")
	fOn:Dock(FILL)
	fOn:DockMargin(S(6), 0, 0, 0)
	fOn:SetLabel("На связи")
	fOn.col = C.ok
	fOn.on = self.rosterOnline and true or false

	local list = left:Add("DScrollPanel")
	list:Dock(FILL)
	StyleScroll(list)

	local detail = p:Add("EditablePanel")
	detail:Dock(FILL)

	local function Detail()
		detail:Clear()

		local e

		for _, v in ipairs(st.roster) do
			if (v.id == self.selRoster) then e = v break end
		end

		if (!e) then
			local l = Label(detail, "Выберите бойца из списка", "ixTabletS", C.dim)
			l:Dock(TOP)

			return
		end

		local me = st.me
		local manage = me.canManage and e.id != me.id

		local head = detail:Add("EditablePanel")
		head:Dock(TOP)
		head:SetTall(e.spec and S(100) or S(84))

		head.Paint = function(_, w)
			draw.SimpleText(Trunc(e.name, w - S(170), "ixTabletL"), "ixTabletL", S(88), S(2), C.text)
			draw.SimpleText((st.ranks[e.rank] or "?") .. "  (" .. e.rank .. "/" .. #st.ranks .. ")", "ixTabletS", S(88), S(34), C.accent)
			draw.SimpleText("В составе с " .. os.date("%d.%m.%Y", e.since or 0) .. "   |   ID: " .. tostring(e.id), "ixTabletT", S(88), S(54), C.dim)
			draw.SimpleText(e.online and "На связи" or ("Не в сети  |  был(а) в сети: " .. (e.seen and Ago(e.seen) or "давно")), "ixTabletT", S(88), S(68), e.online and C.ok or C.dim)

			if (e.spec) then
				SpecIcon(S(88), S(81), S(14), e.spec)
				draw.SimpleText("Специализация: " .. e.spec, "ixTabletT", S(108), S(82), C.info)
			end

			RankIcon(w - S(52), S(2), S(40), e.rank, C.accent)

			if (e.suspended) then
				Pill(w - S(8), S(62), "ДОПУСК ПРИОСТАНОВЛЕН", C.danger)
			end
		end

		local av = Avatar(head, e.model, S(76))
		av:SetPos(0, 0)
		AvatarBadge(av, e.spec)

		if (e.id != me.id) then
			local bar = detail:Add("EditablePanel")
			bar:Dock(TOP)
			bar:SetTall(S(32))
			bar:DockMargin(0, S(6), 0, 0)

			if (manage) then
				local up = bar:Add("ixTabletButton")
				up:Dock(LEFT)
				up:SetWide(S(100))
				up:SetLabel("Повысить")
				up:SetEnabled(e.rank < #st.ranks)
				up.DoClick = function() ix.tablet.Send("rank", {id = e.id, dir = 1}) end

				local down = bar:Add("ixTabletButton")
				down:Dock(LEFT)
				down:DockMargin(S(6), 0, 0, 0)
				down:SetWide(S(100))
				down:SetLabel("Понизить")
				down.col = C.danger
				down:SetEnabled(e.rank > 1)
				down.DoClick = function() ix.tablet.Send("rank", {id = e.id, dir = -1}) end
			end

			local msg = bar:Add("ixTabletButton")
			msg:Dock(RIGHT)
			msg:SetWide(S(100))
			msg:SetLabel("Написать")
			msg.col = C.info
			msg.DoClick = function()
				self.msgMode = "compose"
				self.msgTo = e.id
				self:SwitchTab("messages")
			end
		end

		if (manage and st.specs) then
			local sp = detail:Add("ixTabletButton")
			sp:Dock(TOP)
			sp:SetTall(S(32))
			sp:DockMargin(0, S(6), 0, 0)
			sp:SetLabel("Специализация: " .. (e.spec or "не задана"))
			sp.col = C.info
			sp.DoClick = function()
				local menu = DermaMenu()

				menu:SetMinimumWidth(S(220))
				menu.Paint = function(_, w, h)
					Box(0, 0, w, h, C.panel)
					Outline(0, 0, w, h, C.line)
				end

				local function Option(text, index, active, col, icon)
					local opt = menu:AddOption(text, function()
						ix.tablet.Send("spec", {id = e.id, index = index})
					end)

					opt:SetFont("ixTabletT")
					opt:SetTextInset(S(28), 0)
					opt:SetTextColor(active and C.accent or col or C.text)
					opt.Paint = function(s, w, h)
						if (s:IsHovered()) then
							Box(0, 0, w, h, ColorAlpha(C.accent, 40))
						end

						if (icon) then
							SpecIcon(S(7), (h - S(14)) / 2, S(14), icon)
						end
					end
				end

				for index, name in ipairs(st.specs) do
					Option(name, index, e.spec == name, nil, name)
				end

				if (e.spec) then
					Option("Снять специализацию", 0, false, C.danger)
				end

				menu:Open()
			end
		end

		local reason

		if (manage) then
			reason = detail:Add("DTextEntry")
			reason:Dock(TOP)
			reason:DockMargin(0, S(8), 0, 0)
			reason:SetTall(S(32))
			StyleEntry(reason)
			reason.ph = "Причина (выговор / поощрение)"

			local act = detail:Add("EditablePanel")
			act:Dock(TOP)
			act:SetTall(S(32))
			act:DockMargin(0, S(6), 0, 0)

			local rep = act:Add("ixTabletButton")
			rep:Dock(LEFT)
			rep:SetWide(S(140))
			rep:SetLabel("Выдать выговор")
			rep.col = C.danger
			rep.DoClick = function() ix.tablet.Send("reprimand", {id = e.id, text = reason:GetValue()}) end

			local com = act:Add("ixTabletButton")
			com:Dock(LEFT)
			com:DockMargin(S(6), 0, 0, 0)
			com:SetWide(S(140))
			com:SetLabel("Поощрить")
			com.col = C.ok
			com.DoClick = function() ix.tablet.Send("commend", {id = e.id, text = reason:GetValue()}) end

			local reset = act:Add("ixTabletButton")
			reset:Dock(RIGHT)
			reset:SetWide(S(110))
			reset:SetLabel("Сброс доступа")
			reset.col = C.dim
			reset.DoClick = function()
				Derma_Query("Сбросить логин и пароль бойца «" .. e.name .. "»? Он зарегистрирует новые данные при следующем входе.", "Сброс доступа", "Сбросить", function()
					ix.tablet.Send("resetAccount", {id = e.id})
				end, "Отмена")
			end

			-- Только лидерам и только для бойцов ниже по званию: закрыть/вернуть допуск к планшету.
			if (me.leader and e.rank < me.rank) then
				local susp = act:Add("ixTabletButton")
				susp:Dock(RIGHT)
				susp:DockMargin(0, 0, S(6), 0)
				susp:SetWide(S(140))
				susp:SetLabel(e.suspended and "Вернуть допуск" or "Закрыть допуск")
				susp.col = e.suspended and C.ok or C.danger
				susp.DoClick = function()
					if (e.suspended) then
						ix.tablet.Send("restore", {id = e.id})
					else
						Derma_Query("Приостановить допуск бойца «" .. e.name .. "» к планшету? Он потеряет доступ к приказам и составу, пока вы не вернёте допуск.", "Приостановка допуска", "Приостановить", function()
							ix.tablet.Send("suspend", {id = e.id})
						end, "Отмена")
					end
				end
			end
		end

		local mode = self.rosterList or "rep"
		local tog = detail:Add("EditablePanel")
		tog:Dock(TOP)
		tog:SetTall(S(28))
		tog:DockMargin(0, S(10), 0, S(6))

		local tRep = tog:Add("ixTabletToggle")
		tRep:Dock(LEFT)
		tRep:SetWide(S(150))
		tRep:SetLabel("Выговоры (" .. e.count .. ")")
		tRep.col = C.danger
		tRep.on = mode == "rep"

		local tCom = tog:Add("ixTabletToggle")
		tCom:Dock(LEFT)
		tCom:DockMargin(S(6), 0, 0, 0)
		tCom:SetWide(S(150))
		tCom:SetLabel("Поощрения (" .. e.commendCount .. ")")
		tCom.col = C.ok
		tCom.on = mode == "com"

		tRep.DoClick = function() self.rosterList = "rep" Detail() end
		tCom.DoClick = function() self.rosterList = "com" Detail() end

		if (me.canManage or e.id == me.id) then
			local scroll = detail:Add("DScrollPanel")
			scroll:Dock(FILL)
			StyleScroll(scroll)

			if (mode == "rep") then
				AddEntries(scroll, e.reprimands, C.danger, "Выговоров нет", manage and function(index)
					ix.tablet.Send("unreprimand", {id = e.id, index = index})
				end or nil)
			else
				AddEntries(scroll, e.commends, C.ok, "Поощрений нет", manage and function(index)
					ix.tablet.Send("uncommend", {id = e.id, index = index})
				end or nil)
			end
		end
	end

	local function Fill()
		list:Clear()

		local q = Lower(self.rosterSearch or "")
		local entries = {}

		for _, e in ipairs(st.roster) do
			if ((!self.rosterOnline or e.online) and (q == "" or string.find(Lower(e.name), q, 1, true))) then
				entries[#entries + 1] = e
			end
		end

		table.sort(entries, function(a, b)
			if (a.rank != b.rank) then return a.rank > b.rank end
			return a.name < b.name
		end)

		for _, e in ipairs(entries) do
			local row = list:Add("DButton")

			row:SetText("")
			row:Dock(TOP)
			row:SetTall(S(46))
			row:DockMargin(0, 0, S(8), S(4))
			row.hover = 0

			row.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

			row.Paint = function(s, w, h)
				local sel = self.selRoster == e.id

				Box(0, 0, w, h, ColorAlpha(C.accent, sel and 28 or s.hover * 14))
				Outline(0, 0, w, h, sel and C.accent or C.line)

				Circle(S(14), h / 2, S(4), e.online and C.ok or C.line, 32)
				local nameText = Trunc(e.name, w - S(120), "ixTabletS")

				draw.SimpleText(nameText, "ixTabletS", S(28), h / 2 - S(8), C.text, 0, 1)

				-- Логин в скобках правее ника (если он пришёл с сервера).
				local loginText = e.login or (e.id == st.me.id and st.me.login) or nil

				if (loginText and loginText != "") then
					surface.SetFont("ixTabletS")
					local nw = surface.GetTextSize(nameText)
					local avail = w - S(120) - nw - S(8)

					if (avail > S(30)) then
						draw.SimpleText(Trunc("(" .. loginText .. ")", avail, "ixTabletT"), "ixTabletT", S(28) + nw + S(8), h / 2 - S(8), C.dim, 0, 1)
					end
				end

				-- Со специализацией перед званием стоит её значок.
				local tx = e.spec and S(46) or S(28)

				if (e.spec) then
					SpecIcon(S(28), h / 2 + S(2), S(14), e.spec)
				end

				local rankText = Trunc((st.ranks[e.rank] or "?") .. (e.spec and ("  |  " .. e.spec) or ""), w - S(110) - (tx - S(28)), "ixTabletT")

				draw.SimpleText(rankText, "ixTabletT", tx, h / 2 + S(9), C.dim, 0, 1)

				-- Подпись для игроков, которых нет на сервере (если помещается рядом с текстом).
				if (!e.online and surface.GetTextSize(rankText) + (tx - S(28)) + S(70) <= w - S(60)) then
					surface.SetFont("ixTabletT")
					local rw = surface.GetTextSize(rankText)

					draw.SimpleText("·  Не в сети", "ixTabletT", tx + rw + S(6), h / 2 + S(9), C.danger, 0, 1)
				end

				RankIcon(w - S(36), h / 2 - S(13), S(26), e.rank, C.dim)

				if (e.count > 0) then
					draw.SimpleText("В:" .. e.count, "ixTabletT", w - S(46), h / 2 - S(6), C.danger, TEXT_ALIGN_RIGHT, 1)
				end

				if (e.commendCount > 0) then
					draw.SimpleText("П:" .. e.commendCount, "ixTabletT", w - S(46), h / 2 + S(8), C.ok, TEXT_ALIGN_RIGHT, 1)
				end
			end

			row.DoClick = function()
				self.selRoster = e.id
				Detail()
			end
		end
	end

	search.OnChange = function()
		self.rosterSearch = search:GetValue()
		Fill()
	end

	fAll.DoClick = function()
		self.rosterOnline = false
		fAll.on, fOn.on = true, false
		Fill()
	end

	fOn.DoClick = function()
		self.rosterOnline = true
		fAll.on, fOn.on = false, true
		Fill()
	end

	Fill()
	Detail()
end

-- ----- Вкладка: Приказы -----

function PANEL:Tab_orders(p)
	local st = ix.tablet.state
	local head = PageHeader(p, "Приказы и объявления", #st.orders .. " актуальных")

	if (st.me.canManage) then
		local nb = head:Add("ixTabletButton")
		nb:Dock(RIGHT)
		nb:DockMargin(0, S(6), 0, S(8))
		nb:SetWide(S(150))
		nb:SetLabel(self.orderCompose and "Отмена" or "+ Новый приказ")
		nb.DoClick = function()
			self.orderCompose = !self.orderCompose
			self:SwitchTab("orders", true)
		end

		head.subOffset = S(166)
	end

	if (self.orderCompose and st.me.canManage) then
		local leader = st.me.leader and st.clearances and #st.clearances > 0
		local card = Card(p, "НОВЫЙ ПРИКАЗ")
		card:Dock(TOP)
		card:SetTall(S(212) + (leader and S(40) or 0))
		card:DockMargin(0, 0, 0, S(10))

		local title = card:Add("DTextEntry")
		title:Dock(TOP)
		title:SetTall(S(32))
		StyleEntry(title)
		title.ph = "Заголовок приказа"

		local body = card:Add("DTextEntry")
		body:Dock(TOP)
		body:SetTall(S(70))
		body:DockMargin(0, S(6), 0, 0)
		body:SetMultiline(true)
		StyleEntry(body)
		body.ph = "Текст приказа…"

		local row = card:Add("EditablePanel")
		row:Dock(TOP)
		row:SetTall(S(32))
		row:DockMargin(0, S(8), 0, 0)

		local pr, pinned = 1, false
		local togs = {}

		for i, name in ipairs(PR_NAME) do
			local t = row:Add("ixTabletToggle")
			t:Dock(LEFT)
			t:SetWide(S(92))
			t:DockMargin(0, 0, S(6), 0)
			t:SetLabel(name)
			t.col = PR_COL[i] == C.dim and C.accent or PR_COL[i]
			t.on = i == pr
			togs[i] = t

			t.DoClick = function()
				pr = i

				for k, b in ipairs(togs) do b.on = k == pr end
			end
		end

		local pin = row:Add("ixTabletToggle")
		pin:Dock(LEFT)
		pin:SetWide(S(110))
		pin:SetLabel("Закрепить")
		pin.DoClick = function()
			pinned = !pinned
			pin.on = pinned
		end

		-- Лидерам: гриф секретности и подтверждение «принял к исполнению».
		local clear, needAck = 1, false

		if (leader) then
			local row2 = card:Add("EditablePanel")
			row2:Dock(TOP)
			row2:SetTall(S(32))
			row2:DockMargin(0, S(8), 0, 0)

			local cb = row2:Add("ixTabletButton")
			cb:Dock(LEFT)
			cb:SetWide(S(250))
			cb.col = C.danger

			local function Refresh()
				cb:SetLabel("Гриф: " .. st.clearances[clear].name)
			end

			Refresh()

			cb.DoClick = function()
				clear = clear % #st.clearances + 1
				Refresh()
			end

			local ack = row2:Add("ixTabletToggle")
			ack:Dock(LEFT)
			ack:DockMargin(S(6), 0, 0, 0)
			ack:SetWide(S(230))
			ack:SetLabel("Требует подтверждения")
			ack.col = C.info
			ack.DoClick = function()
				needAck = !needAck
				ack.on = needAck
			end
		end

		local pub = row:Add("ixTabletButton")
		pub:Dock(RIGHT)
		pub:SetWide(S(130))
		pub:SetLabel("Опубликовать")
		pub.DoClick = function()
			ix.tablet.Send("order", {title = title:GetValue(), text = body:GetValue(), priority = pr, pinned = pinned, clear = clear, ack = needAck})
		end
	end

	local scroll = p:Add("DScrollPanel")
	scroll:Dock(FILL)
	StyleScroll(scroll)

	local orders = SortOrders(st.orders)

	if (#orders == 0) then
		local l = Label(scroll, "Активных приказов нет", "ixTabletS", C.dim)
		l:Dock(TOP)
	end

	-- Название грифа по минимальному званию (список грифов приходит только лидерам).
	local function ClearName(o)
		for _, c in ipairs(st.clearances or {}) do
			if (c.min == o.minRank) then return "ГРИФ: " .. string.upper(c.name) end
		end

		return "СЕКРЕТНО (от звания " .. o.minRank .. ")"
	end

	for _, o in ipairs(orders) do
		local lines = Wrap(o.text, S(560), "ixTabletS")
		local row = scroll:Add("EditablePanel")

		row:Dock(TOP)
		row:DockMargin(0, 0, S(8), S(8))
		row:SetTall(S(58) + #lines * S(18) + (o.ack and S(38) or 0))

		row.Paint = function(_, w, h)
			Box(0, 0, w, h, C.panel)
			Outline(0, 0, w, h, C.line)
			Box(0, 0, S(4), h, o.minRank and C.danger or (PR_COL[o.priority] or C.dim))

			draw.SimpleText(Trunc(o.title, w - S(330), "ixTabletM"), "ixTabletM", S(16), S(10), C.text)
			draw.SimpleText(o.by .. " — " .. DateStr(o.time), "ixTabletT", S(16), S(34), C.dim)

			for i, l in ipairs(lines) do
				draw.SimpleText(l, "ixTabletS", S(16), S(54) + (i - 1) * S(18), C.text)
			end

			local tx = w - (st.me.canManage and S(176) or S(12))
			if (o.pinned) then tx = Pill(tx, S(10), "ЗАКРЕПЛЁН", C.accent) end
			if (o.priority > 1) then Pill(tx, S(10), PR_TAG[o.priority], PR_COL[o.priority]) end

			-- Гриф секретности и подтверждение — второй строкой плашек (кнопки справа сверху заканчиваются выше).
			local tx2 = w - S(12)
			if (o.minRank) then tx2 = Pill(tx2, S(36), ClearName(o), C.danger) end
			if (o.ack) then Pill(tx2, S(36), "ПОДТВЕРЖДЕНИЕ", C.info) end

			if (o.ack) then
				local y = h - S(34)

				Box(S(16), y - S(4), w - S(32), 1, C.line)

				-- Лидеру — сводка, кто уже принял приказ.
				if (o.ackTotal) then
					local col = o.ackDone >= o.ackTotal and C.ok or C.warn

					draw.SimpleText(string.format("Приняли: %d из %d", o.ackDone, o.ackTotal), "ixTabletS", S(16), y + S(16), col, 0, 1)
				end

				if (o.acked) then
					draw.SimpleText("Принято вами к исполнению", "ixTabletS", w - S(16), y + S(16), C.ok, TEXT_ALIGN_RIGHT, 1)
				end
			end
		end

		local del, pin, ackBtn

		if (st.me.canManage) then
			del = row:Add("ixTabletButton")
			del:SetSize(S(64), S(24))
			del:SetLabel("Удалить")
			del.col = C.danger
			del.DoClick = function() ix.tablet.Send("orderDel", {id = o.id}) end

			pin = row:Add("ixTabletButton")
			pin:SetSize(S(96), S(24))
			pin:SetLabel(o.pinned and "Открепить" or "Закрепить")
			pin.col = C.dim
			pin.DoClick = function() ix.tablet.Send("orderPin", {id = o.id}) end
		end

		if (o.ack and !o.acked) then
			ackBtn = row:Add("ixTabletButton")
			ackBtn:SetSize(S(210), S(26))
			ackBtn:SetLabel("Принял, исполняю")
			ackBtn.col = C.ok
			ackBtn.DoClick = function() ix.tablet.Send("orderAck", {id = o.id}) end
		end

		row.PerformLayout = function(_, w, h)
			if (del) then
				del:SetPos(w - S(72), S(8))
				pin:SetPos(w - S(72) - S(102), S(8))
			end

			if (ackBtn) then
				ackBtn:SetPos(w - S(218), h - S(35))
			end
		end
	end
end

-- ----- Вкладка: Сообщения -----

function PANEL:Tab_messages(p)
	local st = ix.tablet.state

	PageHeader(p, "Сообщения", st.unread > 0 and (st.unread .. " непрочитанных") or "новых нет")

	local mode = self.msgMode or "inbox"

	local left = p:Add("EditablePanel")
	left:Dock(LEFT)
	left:SetWide(S(250))
	left:DockMargin(0, 0, S(14), 0)

	local tabs = left:Add("EditablePanel")
	tabs:Dock(TOP)
	tabs:SetTall(S(30))
	tabs:DockMargin(0, 0, S(8), S(8))

	local tIn = tabs:Add("ixTabletToggle")
	tIn:Dock(LEFT)
	tIn:SetWide(S(116))
	tIn:SetLabel("Входящие")
	tIn.on = mode == "inbox"
	tIn.DoClick = function() self.msgMode = "inbox" self:SwitchTab("messages", true) end

	local tNew = tabs:Add("ixTabletToggle")
	tNew:Dock(FILL)
	tNew:DockMargin(S(6), 0, 0, 0)
	tNew:SetLabel("Написать")
	tNew.on = mode == "compose"
	tNew.DoClick = function() self.msgMode = "compose" self:SwitchTab("messages", true) end

	local right = p:Add("EditablePanel")
	right:Dock(FILL)

	if (mode == "inbox") then
		local inbox = table.Copy(st.inbox)
		table.sort(inbox, function(a, b) return a.time > b.time end)

		local list = left:Add("DScrollPanel")
		list:Dock(FILL)
		StyleScroll(list)

		local cur

		if (#inbox == 0) then
			local l = Label(list, "Входящих нет", "ixTabletS", C.dim)
			l:Dock(TOP)
		end

		for _, m in ipairs(inbox) do
			if (m.id == self.selMsg) then cur = m end

			local row = list:Add("DButton")

			row:SetText("")
			row:Dock(TOP)
			row:SetTall(S(54))
			row:DockMargin(0, 0, S(8), S(4))
			row.hover = 0

			row.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

			row.Paint = function(s, w, h)
				local sel = self.selMsg == m.id

				Box(0, 0, w, h, ColorAlpha(C.accent, sel and 28 or s.hover * 14))
				Outline(0, 0, w, h, sel and C.accent or C.line)

				if (!m.read) then Circle(S(12), S(14), S(4), C.warn, 32) end

				draw.SimpleText(Trunc(m.fromName, w - S(24), "ixTabletS"), "ixTabletS", S(24), S(14), m.read and C.dim or C.text, 0, 1)
				draw.SimpleText(Trunc(m.text, w - S(20), "ixTabletT"), "ixTabletT", S(12), S(32), C.dim, 0, 1)
				draw.SimpleText(Ago(m.time), "ixTabletT", S(12), S(46), C.dim, 0, 1)
			end

			row.DoClick = function()
				self.selMsg = m.id

				if (!m.read) then
					ix.tablet.Send("msgRead", {id = m.id})
				else
					self:SwitchTab("messages", true)
				end
			end
		end

		if (!cur) then
			local l = Label(right, "Выберите сообщение", "ixTabletS", C.dim)
			l:Dock(TOP)

			return
		end

		local head = right:Add("EditablePanel")
		head:Dock(TOP)
		head:SetTall(S(52))
		head.Paint = function(_, w, h)
			draw.SimpleText(cur.fromName, "ixTabletL", 0, S(2), C.text)
			draw.SimpleText(DateStr(cur.time), "ixTabletT", 0, S(34), C.dim)
			Box(0, h - 1, w, 1, C.line)
		end

		local bar = right:Add("EditablePanel")
		bar:Dock(BOTTOM)
		bar:SetTall(S(32))
		bar:DockMargin(0, S(8), 0, 0)

		local reply = bar:Add("ixTabletButton")
		reply:Dock(LEFT)
		reply:SetWide(S(110))
		reply:SetLabel("Ответить")
		reply.DoClick = function()
			self.msgMode = "compose"
			self.msgTo = cur.from
			self:SwitchTab("messages", true)
		end

		local del = bar:Add("ixTabletButton")
		del:Dock(RIGHT)
		del:SetWide(S(100))
		del:SetLabel("Удалить")
		del.col = C.danger
		del.DoClick = function()
			self.selMsg = nil
			ix.tablet.Send("msgDel", {id = cur.id})
		end

		local scroll = right:Add("DScrollPanel")
		scroll:Dock(FILL)
		scroll:DockMargin(0, S(10), 0, 0)
		StyleScroll(scroll)

		local lines = Wrap(cur.text, S(420), "ixTabletS")
		local body = scroll:Add("EditablePanel")

		body:Dock(TOP)
		body:SetTall(#lines * S(20) + S(10))
		body.Paint = function()
			for i, l in ipairs(lines) do
				draw.SimpleText(l, "ixTabletS", 0, (i - 1) * S(20), C.text)
			end
		end

		return
	end

	-- Режим "Написать": выбор получателя + текст
	local search = left:Add("DTextEntry")
	search:Dock(TOP)
	search:SetTall(S(30))
	search:DockMargin(0, 0, S(8), S(6))
	StyleEntry(search)
	search.ph = "Поиск получателя"

	local list = left:Add("DScrollPanel")
	list:Dock(FILL)
	StyleScroll(list)

	local function Fill()
		list:Clear()

		local q = Lower(search:GetValue())
		local entries = {}

		for _, e in ipairs(st.roster) do
			if (e.id != st.me.id and (q == "" or string.find(Lower(e.name), q, 1, true))) then
				entries[#entries + 1] = e
			end
		end

		table.sort(entries, function(a, b) return a.name < b.name end)

		for _, e in ipairs(entries) do
			local row = list:Add("DButton")

			row:SetText("")
			row:Dock(TOP)
			row:SetTall(S(38))
			row:DockMargin(0, 0, S(8), S(4))
			row.hover = 0

			row.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

			row.Paint = function(s, w, h)
				local sel = self.msgTo == e.id

				Box(0, 0, w, h, ColorAlpha(C.accent, sel and 28 or s.hover * 14))
				Outline(0, 0, w, h, sel and C.accent or C.line)
				Circle(S(12), h / 2, S(4), e.online and C.ok or C.line, 32)
				draw.SimpleText(Trunc(e.name, w - S(30), "ixTabletS"), "ixTabletS", S(24), h / 2 - S(6), C.text, 0, 1)
				draw.SimpleText(st.ranks[e.rank] or "?", "ixTabletT", S(24), h / 2 + S(9), C.dim, 0, 1)
			end

			row.DoClick = function() self.msgTo = e.id end
		end
	end

	search.OnChange = Fill
	Fill()

	local target

	for _, e in ipairs(st.roster) do
		if (e.id == self.msgTo) then target = e end
	end

	local to = right:Add("EditablePanel")
	to:Dock(TOP)
	to:SetTall(S(34))
	to.Paint = function(_, w, h)
		local t

		for _, e in ipairs(st.roster) do
			if (e.id == self.msgTo) then t = e end
		end

		draw.SimpleText("Кому:", "ixTabletS", 0, h / 2, C.dim, 0, 1)
		draw.SimpleText(t and t.name or "выберите получателя слева", "ixTabletM", S(52), h / 2, t and C.text or C.dim, 0, 1)
	end

	local bar = right:Add("EditablePanel")
	bar:Dock(BOTTOM)
	bar:SetTall(S(32))
	bar:DockMargin(0, S(8), 0, 0)

	local body = right:Add("DTextEntry")
	body:Dock(FILL)
	body:SetMultiline(true)
	StyleEntry(body)
	body.ph = "Текст сообщения…"

	local send = bar:Add("ixTabletButton")
	send:Dock(RIGHT)
	send:SetWide(S(130))
	send:SetLabel("Отправить")
	send.DoClick = function()
		if (!self.msgTo) then
			self:Toast("Выберите получателя.", true)
			return
		end

		ix.tablet.Send("msgSend", {to = self.msgTo, text = body:GetValue()})
	end

	bar.Paint = function(_, w, h)
		draw.SimpleText((utf8.len(body:GetValue()) or 0) .. "/500", "ixTabletT", S(2), h / 2, C.dim, 0, 1)
	end
end

-- ----- Вкладка: Записки -----

function PANEL:Tab_notes(p)
	local st = ix.tablet.state

	PageHeader(p, "Записки", #st.notes .. " шт.")

	local left = p:Add("EditablePanel")
	left:Dock(LEFT)
	left:SetWide(S(230))
	left:DockMargin(0, 0, S(14), 0)

	local new = left:Add("ixTabletButton")
	new:Dock(TOP)
	new:SetTall(S(34))
	new:DockMargin(0, 0, S(8), S(8))
	new:SetLabel("+ Новая записка")
	new.DoClick = function()
		self.selNote = nil
		self:SwitchTab("notes", true)
	end

	local list = left:Add("DScrollPanel")
	list:Dock(FILL)
	StyleScroll(list)

	local right = p:Add("EditablePanel")
	right:Dock(FILL)

	local notes = table.Copy(st.notes)
	table.sort(notes, function(a, b) return (a.time or 0) > (b.time or 0) end)

	local cur

	for _, n in ipairs(notes) do
		if (n.id == self.selNote) then cur = n end

		local row = list:Add("DButton")

		row:SetText("")
		row:Dock(TOP)
		row:SetTall(S(48))
		row:DockMargin(0, 0, S(8), S(4))
		row.hover = 0

		row.Think = function(s) s.hover = Lerp(FrameTime() * 12, s.hover, s:IsHovered() and 1 or 0) end

		row.Paint = function(s, w, h)
			local sel = self.selNote == n.id

			Box(0, 0, w, h, ColorAlpha(C.accent, sel and 28 or s.hover * 14))
			Outline(0, 0, w, h, sel and C.accent or C.line)
			draw.SimpleText(Trunc(n.title, w - S(20), "ixTabletS"), "ixTabletS", S(10), h / 2 - S(8), C.text, 0, 1)
			draw.SimpleText((n.shared and "общая" or "личная") .. "  |  " .. Ago(n.time), "ixTabletT", S(10), h / 2 + S(10), n.shared and C.accent or C.dim, 0, 1)
		end

		row.DoClick = function()
			self.selNote = n.id
			self:SwitchTab("notes", true)
		end
	end

	local canEdit = !cur or cur.canEdit
	local shared = cur and cur.shared or false

	local title = right:Add("DTextEntry")
	title:Dock(TOP)
	title:SetTall(S(36))
	StyleEntry(title, "ixTabletM")
	title.ph = "Заголовок"
	title:SetText(cur and cur.title or "")
	title:SetEditable(canEdit)

	local bar = right:Add("EditablePanel")
	bar:Dock(BOTTOM)
	bar:SetTall(S(34))
	bar:DockMargin(0, S(8), 0, 0)

	local body = right:Add("DTextEntry")
	body:Dock(FILL)
	body:DockMargin(0, S(8), 0, 0)
	body:SetMultiline(true)
	StyleEntry(body)
	body.ph = "Текст записки…"
	body:SetText(cur and cur.text or "")
	body:SetEditable(canEdit)

	bar.Paint = function(_, w, h)
		draw.SimpleText((utf8.len(body:GetValue()) or 0) .. "/2000", "ixTabletT", w / 2, h / 2, C.dim, 1, 1)
	end

	if (canEdit) then
		local save = bar:Add("ixTabletButton")
		save:Dock(RIGHT)
		save:SetWide(S(110))
		save:SetLabel("Сохранить")
		save.DoClick = function()
			ix.tablet.Send("noteSave", {id = cur and cur.id, title = title:GetValue(), text = body:GetValue(), shared = shared})
		end

		if (cur) then
			local del = bar:Add("ixTabletButton")
			del:Dock(RIGHT)
			del:DockMargin(0, 0, S(8), 0)
			del:SetWide(S(100))
			del:SetLabel("Удалить")
			del.col = C.danger
			del.DoClick = function() ix.tablet.Send("noteDelete", {id = cur.id}) end
		end

		local share = bar:Add("ixTabletToggle")
		share:Dock(LEFT)
		share:SetWide(S(210))

		local function UpdateShare()
			share:SetLabel(shared and "Видна фракции: да" or "Видна фракции: нет")
			share.on = shared
		end

		share.DoClick = function()
			shared = !shared
			UpdateShare()
		end

		UpdateShare()
	elseif (cur) then
		local info = Label(bar, "Автор: " .. (cur.author or "?") .. " (только чтение)", "ixTabletS", C.dim)
		info:Dock(LEFT)
	end
end

-- ----- Вкладка: Карта -----

function PANEL:Tab_map(p)
	self.mapView = self.mapView or {zoom = 1, pan = {x = 0, y = 0}}

	local map

	local bar = p:Add("EditablePanel")
	bar:Dock(TOP)
	bar:SetTall(S(32))
	bar:DockMargin(0, 0, 0, S(8))

	local function Btn(label, w, fn)
		local b = bar:Add("ixTabletButton")
		b:Dock(LEFT)
		b:SetWide(w)
		b:DockMargin(0, 0, S(6), 0)
		b:SetLabel(label)
		b.DoClick = fn

		return b
	end

	Btn("К себе", S(76), function()
		local me = map:GetMe()

		if (me) then map:CenterOn(me.x, me.y, math.max(map.view.zoom, 2)) end
	end)

	Btn("+", S(34), function() map:ZoomBy(1.4) end)
	Btn("−", S(34), function() map:ZoomBy(1 / 1.4) end)

	local function Layer(label, key, w)
		local t = bar:Add("ixTabletToggle")
		t:Dock(LEFT)
		t:SetWide(w)
		t:DockMargin(S(6), 0, 0, 0)
		t:SetLabel(label)
		t.on = self.mapLayers[key]
		t.DoClick = function()
			self.mapLayers[key] = !self.mapLayers[key]
			t.on = self.mapLayers[key]
		end
	end

	Layer("Сетка", "grid", S(70))
	Layer("Метки", "markers", S(70))
	Layer("Свои", "allies", S(66))

	-- Легенда меток справа
	bar.Paint = function(_, w, h)
		local x = w - S(6)

		for i = #ix.tablet.markerKinds, 1, -1 do
			local name = ix.tablet.markerKinds[i]

			surface.SetFont("ixTabletT")
			local tw = surface.GetTextSize(name)

			draw.SimpleText(name, "ixTabletT", x, h / 2, C.dim, TEXT_ALIGN_RIGHT, 1)
			UI.DrawMarker(i, x - tw - S(12), h / 2, S(4))
			x = x - tw - S(28)
		end
	end

	map = p:Add("ixTabletMap")
	map:Dock(FILL)
	map.view = self.mapView
	map.layers = self.mapLayers

	map.PaintOver = function(_, w, h)
		Outline(0, 0, w, h, C.line)
	end
end

-- ----- Вкладка: Журнал (deputy / commander) -----

function PANEL:Tab_log(p)
	local st = ix.tablet.state
	local log = st.log or {}

	PageHeader(p, "Журнал действий", #log .. " записей")

	local scroll = p:Add("DScrollPanel")
	scroll:Dock(FILL)
	StyleScroll(scroll)

	if (#log == 0) then
		local l = Label(scroll, "Журнал пуст", "ixTabletS", C.dim)
		l:Dock(TOP)

		return
	end

	for i = #log, 1, -1 do
		local rec = log[i]
		local kind = LOG_KIND[rec.kind] or {"ПРОЧЕЕ", C.dim}
		local lines = Wrap(rec.text, S(500), "ixTabletS")
		local row = scroll:Add("EditablePanel")

		row:Dock(TOP)
		row:DockMargin(0, 0, S(8), S(4))
		row:SetTall(math.max(S(36), #lines * S(18) + S(18)))

		row.Paint = function(_, w, h)
			Box(0, 0, w, h, C.panel)
			Box(0, 0, S(3), h, kind[2])
			draw.SimpleText(DateStr(rec.time), "ixTabletMono", S(14), S(10), C.dim, 0, 1)
			Pill(S(232), (h - S(18)) / 2, kind[1], kind[2])

			for k, line in ipairs(lines) do
				draw.SimpleText(line, "ixTabletS", S(246), S(9) + (k - 1) * S(18), C.text)
			end
		end
	end
end

vgui.Register("ixMilTablet", PANEL, "EditablePanel")