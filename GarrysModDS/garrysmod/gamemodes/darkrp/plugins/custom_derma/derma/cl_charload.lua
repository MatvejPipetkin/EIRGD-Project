--[[
	cl_charload.lua  —  выбор персонажа (Helix), версия «Карточки персонажей»

	Что внутри:
	  • каждый слот — вертикальная карточка в стиле выбора фракции из cl_charcreate: картинка фракции
	    с параллаксом, модель персонажа, номер, метка, имя, раскрывающееся при наведении описание
	  • выбранная карточка раскрывается в досье: слева модель (вращается мышью), справа данные,
	    разложенные по маленьким карточкам, и кнопки «Удалить» / «Войти в игру»
	  • свободный слот и заблокированный слот — тоже карточки
	  • на фоне живая сцена Сити 17 и кинополосы из cl_character, акцент по умолчанию — лямбда-оранж

	Управление: ЛКМ по карточке — открыть досье, ПКМ / крестик / клик мимо карточек — закрыть.

	КАРТИНКИ ФРАКЦИЙ — те же, что в cl_charcreate: materials/factions/<uniqueID фракции>.png
	(или свой путь в CFG.cards[...].image). Нет картинки — рисуется заставка в цвете фракции.
]]

local glowMat = Material("sprites/light_glow02_add")

local CFG = {
	slots = 3, -- всего слотов
	unlockedSlots = 1, -- сколько слотов открыто, если хук slotHook ничего не вернул
	slotHook = "GetMaxPlayerCharacter", -- хук, возвращающий число доступных слотов: hook.Run(slotHook, LocalPlayer())
	autoSelect = false, -- сразу раскрывать досье персонажа при открытии меню
	hideMenuHud = true, -- прятать HUD из cl_character на время работы меню (так же, как в cl_charcreate)

	-- ===== КАРТОЧКИ =====
	cardTop = 0.215, -- верх карточек (доля высоты экрана)
	cardHeight = 0.62, -- высота карточек (доля высоты экрана)
	cardMaxWidth = 0.235, -- максимальная ширина свёрнутой карточки (доля ширины экрана)
	cardGap = 0.009, -- промежуток между карточками (доля ширины экрана)
	rowWidth = 0.88, -- максимальная ширина всего ряда (доля ширины экрана)
	openWidth = 0.54, -- ширина раскрытой карточки-досье (доля ширины экрана)
	hoverGrow = 1.5, -- во сколько раз «весит» наведённая карточка (1 = не расширяется)
	imageDir = "factions/", -- папка картинок фракций (в materials/)
	imageOverscan = 1.17, -- насколько картинка крупнее карточки (запас для смещения)
	parallax = true,
	parallaxPower = 1, -- сила смещения картинок и слоёв (0.5 слабее, 2 сильнее)
	scanlines = true, -- мелкие строки развёртки на карточках

	-- ===== МОДЕЛЬ =====
	modelFOV = 72, -- угол обзора превью-модели
	modelScale = 1, -- размер модели в карточке
	modelFace = 0, -- подстройка разворота к камере в градусах
	modelTurnMax = 14, -- максимальный поворот модели за курсором (градусы)
	wipeFeet = 0.89, -- где в панели модели находятся ноги (доля высоты панели)
	wipeHead = 0.13, -- где в панели модели находится макушка
	revealTime = 1.1, -- длительность проявления модели (сек.)
	dragSpeed = 0.6, -- скорость вращения модели при перетаскивании мышью
	dragReturn = 2.5, -- через сколько секунд после отпускания модель возвращается в исходный поворот

	-- ===== ФОН =====
	menuScene = true, -- показывать сцену Сити 17 и кинополосы из cl_character (false = сплошной тёмный фон)
	sceneDim = 185, -- затемнение этой сцены (0..255)
	barHeight = 0.075, -- высота кинополос: должна совпадать с CFG.barHeight в cl_character
	pageBackdrop = true, -- картинка фракции на фоне, пока открыто досье
	particles = 36, -- плывущие светлые точки (0 = выкл)
	gridAlpha = 1, -- прозрачность сетки (0 = без сетки)

	descLines = 5, -- максимум строк описания персонажа в досье
	maxAttributes = 6, -- максимум характеристик в досье
	enterDelay = 0.8, -- пауза перед входом в игру после нажатия кнопки (сек.)

	idleColor = Color(255, 156, 38), -- общий акцент (лямбда-оранж, как в cl_character)
	lockedColor = Color(120, 126, 138), -- цвет заблокированных слотов
	dangerColor = Color(232, 68, 68), -- цвет удаления

	-- Оформление фракций. Ключ — имя глобальной константы (как CFG.cards в cl_charcreate).
	-- Все поля необязательные: tag, image, logo, color.
	cards = {
		FACTION_FVUR = {tag = "УЗИРСКАЯ РЕСПУБЛИКА", image = "factions/fvur.png", logo = "fvur_logo.png", color = Color(70, 140, 235)},
		FACTION_OPG = {tag = "ТЕНЕВАЯ СТОРОНА", image = "factions/opg.png", color = Color(235, 180, 60)},
		FACTION_EIR = {tag = "ЕДИНАЯ РЕСПУБЛИКА", image = "factions/eir.png", logo = "eir_logo.png", color = Color(232, 68, 68)}
	},

	-- ===== ТЕКСТЫ =====
	heading = "ВЫБЕРИТЕ ПЕРСОНАЖА",
	subHeading = "НАЖМИТЕ НА КАРТОЧКУ, ЧТОБЫ ОТКРЫТЬ ДОСЬЕ",
	archiveText = "АРХИВ ПЕРСОНАЖЕЙ",
	slotLabel = "СЛОТ",
	openText = "ОТКРЫТЬ ДОСЬЕ",
	freeText = "СВОБОДНЫЙ СЛОТ",
	freeSlogan = "НОВОЕ ЛИЧНОЕ ДЕЛО",
	freeDesc = "Здесь пока никого нет. Выберите фракцию и зарегистрируйте нового персонажа.",
	createText = "СОЗДАТЬ ПЕРСОНАЖА",
	lockedText = "СЛОТ ЗАБЛОКИРОВАН",
	lockedSlogan = "ДОСТУП ЗАКРЫТ",
	lockedDesc = "Этот слот будет доступен позже.",
	lockedCta = "НЕДОСТУПНО",
	activeText = "В ИГРЕ",
	dossierText = "ЛИЧНОЕ ДЕЛО",
	factionLabel = "ФРАКЦИЯ",
	unknownFaction = "НЕИЗВЕСТНО",
	descLabel = "ОПИСАНИЕ",
	noDescText = "Описание отсутствует.",
	dragHint = "ПЕРЕТАЩИТЕ, ЧТОБЫ ПОВЕРНУТЬ",
	backText = "ВЕРНУТЬСЯ",
	enterText = "ВОЙТИ В ИГРУ",
	enteringText = "ВХОД...",
	deleteText = "УДАЛИТЬ",
	confirmTitle = "ПОДТВЕРДИТЕ УДАЛЕНИЕ",
	confirmText = "Персонаж будет удалён безвозвратно. Это действие нельзя отменить.",
	confirmYes = "ДА, УДАЛИТЬ",
	confirmNo = "ОТМЕНА",

	sounds = true,
	soundVolume = 0.55,
	soundSet = {
		hover = {"buttons/blip1.wav", 0.35, 115},
		click = {"buttons/button15.wav", 0.5, 100},
		deny = {"buttons/button10.wav", 0.5, 100},
		open = {"buttons/combine_button1.wav", 0.4, 105},
		tick = {"buttons/blip2.wav", 0.18, 130},
		boom = {"ambient/machines/thumper_hit.wav", 0.55, 100},
		confirm = {"buttons/combine_button7.wav", 0.45, 100}
	}
}

local charCache = {}

local function CreateFonts()
	local h = ScrH()

	charCache = {}

	local function Make(name, size, weight)
		surface.CreateFont(name, {font = "Roboto", size = math.max(math.floor(h * size), 8), weight = weight, extended = true, antialias = true})
	end

	Make("ixLoadHead", 0.046, 300)
	Make("ixLoadIndex", 0.12, 200)
	Make("ixLoadName1", 0.042, 700)
	Make("ixLoadName2", 0.034, 700)
	Make("ixLoadName3", 0.027, 700)
	Make("ixLoadMid", 0.0205, 600)
	Make("ixLoadSlogan", 0.0155, 600)
	Make("ixLoadBody", 0.0155, 400)
	Make("ixLoadTag", 0.0125, 600)
	Make("ixLoadCta", 0.0148, 600)
	Make("ixLoadSmall", 0.0165, 500)
	Make("ixLoadBtn", 0.0205, 600)
end

CreateFonts()

local C = TEXT_ALIGN_CENTER
local LEFT = TEXT_ALIGN_LEFT
local RIGHT = TEXT_ALIGN_RIGHT
local TOP = TEXT_ALIGN_TOP

local function EaseOutCubic(x)
	return 1 - (1 - x) ^ 3
end

local function EaseOutExpo(x)
	return x >= 1 and 1 or 1 - 2 ^ (-10 * x)
end

local function Clamp01(x)
	return math.Clamp(x, 0, 1)
end

-- прогресс 0..1 для времени t, начинающегося в t0 и длящегося dur
local function Prog(t, t0, dur)
	return math.Clamp((t - t0) / dur, 0, 1)
end

local function Upper(text)
	return (string.utf8upper or string.upper)(text)
end

-- эффект «печатной машинки» с учётом UTF-8
local function TypeText(text, p)
	local len = utf8.len(text) or #text
	local n = math.floor(len * math.Clamp(p, 0, 1))

	if (n >= len) then
		return text
	end

	return text:sub(1, (utf8.offset(text, n + 1) or (#text + 1)) - 1)
end

-- укорачивает строку до maxW пикселей, добавляя «...» (результат кэшируется)
local ellipsisCache = {}

local function Ellipsize(text, font, maxW)
	local key = font .. "|" .. math.floor(maxW) .. "|" .. text

	if (ellipsisCache[key]) then
		return ellipsisCache[key]
	end

	surface.SetFont(font)

	local result = text

	if (surface.GetTextSize(text) > maxW) then
		local len = utf8.len(text) or #text

		result = "..."

		for n = len - 1, 1, -1 do
			local cut = text:sub(1, (utf8.offset(text, n + 1) or (#text + 1)) - 1) .. "..."

			if (surface.GetTextSize(cut) <= maxW) then
				result = cut

				break
			end
		end
	end

	ellipsisCache[key] = result

	return result
end

-- перенос по словам с учётом абзацев; maxLines обрезает хвост многоточием
local function WrapLines(text, font, maxW, maxLines)
	local lines = {}

	surface.SetFont(font)

	for para in string.gmatch(text .. "\n", "(.-)\n") do
		local cur = ""

		for word in string.gmatch(para, "%S+") do
			local try = (cur == "") and word or (cur .. " " .. word)

			if (cur != "" and surface.GetTextSize(try) > maxW) then
				lines[#lines + 1] = cur
				cur = word
			else
				cur = try
			end
		end

		lines[#lines + 1] = cur
	end

	while (#lines > 1 and lines[#lines] == "") do
		lines[#lines] = nil
	end

	if (maxLines and #lines > maxLines) then
		local last = lines[maxLines]

		for i = #lines, maxLines + 1, -1 do
			lines[i] = nil
		end

		lines[maxLines] = Ellipsize(last .. "...", font, maxW)
	end

	return lines
end

--[[
	СГЛАЖЕННАЯ ОТРИСОВКА (как в cl_character): ядро линии + два полупрозрачных края
]]
local FEATHER = {{0, 0.6, 0.45}, {0.6, 1.3, 0.14}}
local quad = {{x = 0, y = 0}, {x = 0, y = 0}, {x = 0, y = 0}, {x = 0, y = 0}}

local function SetQuad(x1, y1, x2, y2, x3, y3, x4, y4)
	local q = quad

	q[1].x, q[1].y = x1, y1
	q[2].x, q[2].y = x2, y2
	q[3].x, q[3].y = x3, y3
	q[4].x, q[4].y = x4, y4

	surface.DrawPoly(q)
end

local function LineBand(x1, y1, x2, y2, nx, ny, o1, o2)
	SetQuad(x1 + nx * o1, y1 + ny * o1, x2 + nx * o1, y2 + ny * o1, x2 + nx * o2, y2 + ny * o2, x1 + nx * o2, y1 + ny * o2)
end

local function SmoothLine(x1, y1, x2, y2, thick, r, g, b, a)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)

	if (len < 0.001 or a <= 0) then
		return
	end

	local nx, ny = -dy / len, dx / len
	local half = thick * 0.5

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, a)
	LineBand(x1, y1, x2, y2, nx, ny, -half, half)

	for _, f in ipairs(FEATHER) do
		surface.SetDrawColor(r, g, b, a * f[3])
		LineBand(x1, y1, x2, y2, nx, ny, half + f[1], half + f[2])
		LineBand(x1, y1, x2, y2, nx, ny, -half - f[2], -half - f[1])
	end
end

-- sq — сжатие по вертикали (1 = круг, <1 = эллипс)
local function RingBand(cx, cy, rIn, rOut, a0, step, seg, sq)
	if (rOut <= 0) then
		return
	end

	rIn = math.max(rIn, 0)
	sq = sq or 1

	local c0, s0 = math.cos(a0), math.sin(a0)

	for i = 1, seg do
		local a = a0 + step * i
		local c1, s1 = math.cos(a), math.sin(a)

		SetQuad(
			cx + c0 * rOut, cy + s0 * rOut * sq,
			cx + c1 * rOut, cy + s1 * rOut * sq,
			cx + c1 * rIn, cy + s1 * rIn * sq,
			cx + c0 * rIn, cy + s0 * rIn * sq
		)

		c0, s0 = c1, s1
	end
end

local function SmoothArc(cx, cy, r, deg0, deg1, thick, seg, cr, cg, cb, ca, sq)
	if (ca <= 0 or deg1 <= deg0) then
		return
	end

	local a0 = math.rad(deg0)
	local step = math.rad(deg1 - deg0) / seg
	local half = thick * 0.5

	draw.NoTexture()
	surface.SetDrawColor(cr, cg, cb, ca)
	RingBand(cx, cy, r - half, r + half, a0, step, seg, sq)

	for _, f in ipairs(FEATHER) do
		surface.SetDrawColor(cr, cg, cb, ca * f[3])
		RingBand(cx, cy, r + half + f[1], r + half + f[2], a0, step, seg, sq)
		RingBand(cx, cy, r - half - f[2], r - half - f[1], a0, step, seg, sq)
	end
end

local function DrawBrackets(x, y, w, h, len, r, g, b, a)
	surface.SetDrawColor(r, g, b, a)

	surface.DrawRect(x, y, len, 2)
	surface.DrawRect(x, y, 2, len)
	surface.DrawRect(x + w - len, y, len, 2)
	surface.DrawRect(x + w - 2, y, 2, len)
	surface.DrawRect(x, y + h - 2, len, 2)
	surface.DrawRect(x, y + h - len, 2, len)
	surface.DrawRect(x + w - len, y + h - 2, len, 2)
	surface.DrawRect(x + w - 2, y + h - len, 2, len)
end

-- замок: s — ширина корпуса, rattle — подъём дужки (дрожание)
local function DrawLock(cx, cy, s, r, g, b, a, rattle)
	local bw, bh = math.floor(s), math.floor(s * 0.78)
	local bx, by = math.floor(cx - bw * 0.5), math.floor(cy - bh * 0.1)
	local sr = math.floor(bw * 0.3)
	local lift = math.floor(rattle or 0)
	local arcY = by - math.floor(bh * 0.15) - lift

	draw.NoTexture()

	-- дужка
	SmoothArc(cx, arcY, sr, 180, 360, 3, 18, r, g, b, a)
	surface.SetDrawColor(r, g, b, a)
	surface.DrawRect(cx - sr - 1, arcY, 3, by - arcY + 2)
	surface.DrawRect(cx + sr - 1, arcY, 3, by - arcY + 2)

	-- корпус
	surface.SetDrawColor(r, g, b, a * 0.22)
	surface.DrawRect(bx, by, bw, bh)
	surface.SetDrawColor(r, g, b, a)
	surface.DrawOutlinedRect(bx, by, bw, bh, 2)

	-- замочная скважина
	local kr = math.max(math.floor(bw * 0.09), 2)

	SmoothArc(cx, by + bh * 0.4, kr * 0.5, 0, 360, kr, 16, 255, 255, 255, a)
	surface.SetDrawColor(255, 255, 255, a)
	surface.DrawRect(cx - 1, math.floor(by + bh * 0.45), 2, math.floor(bh * 0.28))
end

-- материалы логотипов фракций (ищутся один раз; если файла нет — логотип не рисуется)
local matCache = {}

local function LoadMaterial(path)
	if (!path or path == "") then
		return false
	end

	if (matCache[path] == nil) then
		matCache[path] = false

		local mat = Material(path, "smooth mips")

		if (mat and !mat:IsError()) then
			matCache[path] = mat
		end
	end

	return matCache[path]
end


-- самый крупный шрифт, в который название влезает в одну строку; иначе перенос по словам (до двух строк)
local NAME_FONTS = {"ixLoadName1", "ixLoadName2", "ixLoadName3"}

local function FitName(text, maxW)
	-- DrawSpaced добавляет 1 px между буквами — учитываем это в ширине
	local room = maxW - (utf8.len(text) or #text)

	for _, font in ipairs(NAME_FONTS) do
		surface.SetFont(font)

		local tw, th = surface.GetTextSize(text)

		if (tw <= room) then
			return font, {text}, th
		end
	end

	local font = NAME_FONTS[#NAME_FONTS]
	local lines = WrapLines(text, font, maxW * 0.9, 2)

	for i, line in ipairs(lines) do
		lines[i] = Ellipsize(line, font, maxW * 0.9)
	end

	surface.SetFont(font)

	return font, lines, select(2, surface.GetTextSize("A"))
end

local function FontHeight(font)
	surface.SetFont(font)

	return select(2, surface.GetTextSize("A"))
end

--[[
	ТЕКСТ С РАЗРЯДКОЙ (как в cl_charcreate)
]]
local function CharW(font, ch)
	local c = charCache[font]

	if (!c) then
		c = {}
		charCache[font] = c
	end

	local w = c[ch]

	if (!w) then
		surface.SetFont(font)
		w = surface.GetTextSize(ch)
		c[ch] = w
	end

	return w
end

local function SpacedWidth(text, font, spacing)
	local total = 0

	for _, code in utf8.codes(text) do
		total = total + CharW(font, utf8.char(code)) + spacing
	end

	return math.max(total - spacing, 0)
end

-- y — вертикальный центр строки
local function DrawSpaced(text, font, x, y, r, g, b, a, alignX, spacing, shadow)
	if (a <= 1 or text == "") then
		return
	end

	spacing = spacing or 0

	if (alignX == C) then
		x = x - SpacedWidth(text, font, spacing) * 0.5
	elseif (alignX == RIGHT) then
		x = x - SpacedWidth(text, font, spacing)
	end

	surface.SetFont(font)

	local _, th = surface.GetTextSize("A")
	local ty = math.floor(y - th * 0.5)
	local cx = math.floor(x)

	for _, code in utf8.codes(text) do
		local ch = utf8.char(code)

		if (shadow) then
			surface.SetTextColor(0, 0, 0, a * 0.6)
			surface.SetTextPos(cx + 1, ty + 1)
			surface.DrawText(ch)
		end

		surface.SetTextColor(r, g, b, a)
		surface.SetTextPos(cx, ty)
		surface.DrawText(ch)

		cx = cx + CharW(font, ch) + spacing
	end
end

-- градиенты из полос: a0 — прозрачность в начале, a1 — в конце
local function GradV(x, y, w, h, r, g, b, a0, a1, steps)
	steps = steps or 20

	draw.NoTexture()

	for i = 0, steps - 1 do
		local y0 = math.floor(y + h * i / steps)
		local y1 = math.floor(y + h * (i + 1) / steps)

		surface.SetDrawColor(r, g, b, Lerp((i + 0.5) / steps, a0, a1))
		surface.DrawRect(x, y0, w, y1 - y0)
	end
end

local function GradH(x, y, w, h, r, g, b, a0, a1, steps)
	steps = steps or 20

	draw.NoTexture()

	for i = 0, steps - 1 do
		local x0 = math.floor(x + w * i / steps)
		local x1 = math.floor(x + w * (i + 1) / steps)

		surface.SetDrawColor(r, g, b, Lerp((i + 0.5) / steps, a0, a1))
		surface.DrawRect(x0, y, x1 - x0, h)
	end
end

-- маленькая карточка (блок досье, счётчик): подложка, тонкая рамка и маркер слева
local function DrawPlate(x, y, w, h, c, a)
	if (a <= 0.01) then
		return
	end

	draw.NoTexture()
	surface.SetDrawColor(6, 8, 12, 165 * a)
	surface.DrawRect(x, y, w, h)
	surface.SetDrawColor(c.r, c.g, c.b, 18 * a)
	surface.DrawRect(x, y, w, h)
	surface.SetDrawColor(c.r, c.g, c.b, 75 * a)
	surface.DrawOutlinedRect(x, y, w, h, 1)
	surface.SetDrawColor(c.r, c.g, c.b, 230 * a)
	surface.DrawRect(x, y, 3, h)
end

local function DrawImage(mat, x, y, w, h, over, px, py, a)
	local iw, ih = math.max(mat:Width(), 1), math.max(mat:Height(), 1)
	local sc = math.max(w / iw, h / ih) * over
	local dw, dh = iw * sc, ih * sc

	render.PushFilterMag(TEXFILTER.ANISOTROPIC)
	render.PushFilterMin(TEXFILTER.ANISOTROPIC)
		surface.SetMaterial(mat)
		surface.SetDrawColor(255, 255, 255, a)
		surface.DrawTexturedRect(
			math.floor(x + w * 0.5 - dw * 0.5 - px * (dw - w) * 0.5),
			math.floor(y + h * 0.5 - dh * 0.5 - py * (dh - h) * 0.5),
			math.ceil(dw), math.ceil(dh)
		)
	render.PopFilterMin()
	render.PopFilterMag()

	draw.NoTexture()
end

local styleCache = {}

-- цвет, картинка, логотип и метка фракции по её индексу
local function FactionStyle(index)
	if (styleCache[index]) then
		return styleCache[index]
	end

	local faction = ix.faction.indices[index]
	local cfg = {}

	for const, data in pairs(CFG.cards) do
		if (_G[const] == index) then
			cfg = data

			break
		end
	end

	local style = {
		color = cfg.color or (faction and faction.color) or CFG.idleColor,
		tag = cfg.tag,
		logo = LoadMaterial(cfg.logo),
		image = LoadMaterial(cfg.image or (faction and (CFG.imageDir .. tostring(faction.uniqueID) .. ".png"))),
		name = faction and Upper(L(faction.name)) or CFG.unknownFaction
	}

	if (faction) then
		styleCache[index] = style
	end

	return style
end

-- рисует логотип по центру (cx, cy) высотой h, не шире maxW; возвращает итоговую ширину
local function DrawLogo(mat, cx, cy, h, c, a, glow, maxW)
	local w = h * mat:Width() / math.max(mat:Height(), 1)

	if (maxW and w > maxW) then
		h = h * maxW / w
		w = maxW
	end

	if (glow and glow > 0) then
		local gs = h * 2.4

		surface.SetMaterial(glowMat)
		surface.SetDrawColor(c.r, c.g, c.b, glow)
		surface.DrawTexturedRect(cx - gs * 0.5, cy - gs * 0.5, gs, gs)
	end

	render.PushFilterMag(TEXFILTER.ANISOTROPIC)
	render.PushFilterMin(TEXFILTER.ANISOTROPIC)
		surface.SetMaterial(mat)
		surface.SetDrawColor(255, 255, 255, a)
		surface.DrawTexturedRect(math.Round(cx - w * 0.5), math.Round(cy - h * 0.5), math.Round(w), math.Round(h))
	render.PopFilterMin()
	render.PopFilterMag()

	draw.NoTexture()

	return w
end

local lastPlayed = {}

local function PlayUI(key, pitchMul, volMul)
	local def = CFG.soundSet[key]

	if (!CFG.sounds or !def) then
		return
	end

	local now = RealTime()

	-- защита от «залпа» одинаковых звуков в один кадр
	if (lastPlayed[key] and now - lastPlayed[key] < 0.05) then
		return
	end

	lastPlayed[key] = now

	local vol = math.Clamp(def[2] * (volMul or 1) * CFG.soundVolume, 0, 1)
	local pitch = math.Clamp(def[3] * (pitchMul or 1), 40, 255)
	local ply = LocalPlayer()

	if (IsValid(ply)) then
		ply:EmitSound(def[1], 75, pitch, vol, CHAN_AUTO)
	else
		surface.PlaySound(def[1])
	end
end

-- угол, при котором модель смотрит прямо на камеру превью (см. cl_charcreate)
local function FaceYaw(panel, entity)
	local cam = panel.GetCamPos and panel:GetCamPos()

	if (cam) then
		local dir = cam - entity:GetPos()

		if (math.abs(dir.x) + math.abs(dir.y) > 0.01) then
			return math.deg(math.atan2(dir.y, dir.x)) + CFG.modelFace
		end
	end

	return 45 + CFG.modelFace
end

local function IsCurrentCharacter(character)
	local ply = LocalPlayer()

	return IsValid(ply) and ply.GetCharacter and ply:GetCharacter() == character
end

local function FormatTime(ts)
	if (isnumber(ts) and ts > 86400) then
		return os.date("%d.%m.%Y", ts)
	end
end

local function MoneyText(character)
	local money = character.GetMoney and character:GetMoney()

	if (!money) then
		return nil
	end

	if (ix.currency and ix.currency.Get) then
		return tostring(ix.currency.Get(money))
	end

	return tostring(money)
end

--[[
	КНОПКА В СТИЛЕ МЕНЮ ИЗ cl_character
]]
DEFINE_BASECLASS("DButton")
local BUTTON = {}

function BUTTON:Init()
	self.hoverFrac = 0
	self.pressFrac = 0
	self.label = ""
	self.pulse = false
	self.accentFn = function() return CFG.idleColor end

	self:SetText("")
end

function BUTTON:SetLabel(text)
	self.label = text
end

function BUTTON:SetAccentFunc(fn)
	self.accentFn = fn
end

-- подсвечивать кнопку «дыханием» (главное действие)
function BUTTON:SetPulse(state)
	self.pulse = state
end

function BUTTON:OnCursorEntered()
	self.shineStart = RealTime()

	if (!self:GetDisabled()) then
		PlayUI("hover", math.Rand(0.96, 1.06))
	end
end

function BUTTON:OnCursorExited()
end

function BUTTON:OnMousePressed(code)
	if (code == MOUSE_LEFT) then
		if (self:GetDisabled()) then
			PlayUI("deny")
		else
			PlayUI("click")
			self.pressFrac = 1
		end
	end

	return BaseClass.OnMousePressed(self, code)
end

function BUTTON:Paint(w, h)
	local disabled = self:GetDisabled()
	local target = (!disabled and self:IsHovered()) and 1 or 0
	local accent = self.accentFn()
	local k = disabled and 0.3 or 1
	local now = RealTime()
	local dt = RealFrameTime()

	self.hoverFrac = Lerp(math.min(dt * 14, 1), self.hoverFrac, target)
	self.pressFrac = Lerp(math.min(dt * 7, 1), self.pressFrac, 0)

	local f = self.hoverFrac
	local ef = EaseOutCubic(f)
	local pf = self.pressFrac
	local y, bh = 3, h - 6
	local glow = (self.pulse and !disabled) and (0.5 + 0.5 * math.sin(now * 2.4)) or 0

	draw.NoTexture()

	surface.SetDrawColor(accent.r, accent.g, accent.b, (16 + 34 * f + 18 * glow) * k)
	surface.DrawRect(0, y, w, bh)

	-- заливка, выезжающая слева при наведении
	if (ef > 0.01) then
		surface.SetDrawColor(accent.r, accent.g, accent.b, 40 * ef * k)
		surface.DrawRect(0, y, math.floor(w * ef), bh)
	end

	-- одиночный блик
	if (f > 0.05 and !disabled) then
		local st = (now - (self.shineStart or now)) * 1.7

		if (st < 1) then
			local sx = math.floor(-40 + (w + 80) * EaseOutCubic(st))

			for i = 0, 7 do
				local x = sx + i * 5

				if (x >= 0 and x < w) then
					surface.SetDrawColor(255, 255, 255, 38 * math.sin((i + 0.5) / 8 * math.pi) * f)
					surface.DrawRect(x, y, 5, bh)
				end
			end
		end
	end

	-- рамка с лёгким «дыханием»
	local breathe = 0.5 + 0.5 * math.sin(now * 1.6 + h)

	surface.SetDrawColor(accent.r, accent.g, accent.b, (104 + 8 * breathe + 108 * f + 40 * glow) * k)
	surface.DrawOutlinedRect(0, y, w, bh, 1)

	-- маркер слева
	surface.SetDrawColor(255, 255, 255, (70 + 185 * f) * k)
	surface.DrawRect(0, y, 4 + math.floor(3 * ef), bh)

	-- скобки справа при наведении
	if (ef > 0.02 and w > 24) then
		local bl = math.floor(10 * ef)

		surface.SetDrawColor(255, 255, 255, 200 * ef * k)
		surface.DrawRect(w - bl - 1, y, bl, 2)
		surface.DrawRect(w - 2, y, 2, bl)
		surface.DrawRect(w - bl - 1, y + bh - 2, bl, 2)
		surface.DrawRect(w - 2, y + bh - bl, 2, bl)
	end

	-- вспышка при нажатии
	if (pf > 0.01) then
		surface.SetDrawColor(255, 255, 255, 70 * pf * k)
		surface.DrawRect(0, y, w, bh)
	end

	local text = self.label
	local font = "ixLoadBtn"
	local tx = w * 0.5
	local ty = h * 0.5 + pf

	surface.SetFont(font)

	local tw = surface.GetTextSize(text)

	draw.SimpleText(text, font, tx + 1, ty + 1, Color(0, 0, 0, 150 * k), C, C)
	draw.SimpleText(text, font, tx, ty, Color(255, 255, 255, (200 + 55 * f) * k), C, C)

	-- шевроны по бокам текста при наведении
	if (ef > 0.02) then
		local off = 26 - 10 * ef
		local lx, rxx = tx - tw * 0.5 - off, tx + tw * 0.5 + off

		SmoothLine(lx, ty - 5, lx + 5, ty, 1.5, 255, 255, 255, 230 * ef * k)
		SmoothLine(lx + 5, ty, lx, ty + 5, 1.5, 255, 255, 255, 230 * ef * k)
		SmoothLine(rxx, ty - 5, rxx - 5, ty, 1.5, 255, 255, 255, 230 * ef * k)
		SmoothLine(rxx - 5, ty, rxx, ty + 5, 1.5, 255, 255, 255, 230 * ef * k)
	end

	return true
end

vgui.Register("ixCharLoadButton", BUTTON, "DButton")

--[[
	ЭКРАН ЗАГРУЗКИ ПЕРСОНАЖА: ряд карточек-слотов, выбранная раскрывается в досье
]]
local SCREEN = {}

function SCREEN:Init()
	self.cards = {}
	self.sel = 0
	self.selChar = nil
	self.info = nil
	self.selAt = -10
	self.hoverIdx = 0
	self.shownAt = RealTime()
	self.mx, self.my = 0, 0
	self.openW = 0
	self.confirm = false
	self.confirmAt = 0
	self.entering = nil
	self.enterDone = false
	self.dragging = false
	self.dragX = 0
	self.lastDrag = 0
	self.userYaw = 0
	self.particles = {}
	self.curAccent = Color(CFG.idleColor.r, CFG.idleColor.g, CFG.idleColor.b)

	for n = 1, CFG.particles do
		self.particles[n] = {
			x = math.random(), y = math.random(), d = 0.3 + math.random() * 0.9,
			s = math.random(3, 7), sp = 0.004 + math.random() * 0.012, ph = math.random() * 6.28
		}
	end

	self:SetMouseInputEnabled(true)

	local screen = self
	local accentFn = function() return screen.curAccent end
	local dangerFn = function() return CFG.dangerColor end

	local function MakeButton(parent, label, fn)
		local button = parent:Add("ixCharLoadButton")

		button:SetLabel(label)
		button:SetAccentFunc(fn)

		return button
	end

	self.btnBack = MakeButton(self, CFG.backText, accentFn)
	self.btnBack.DoClick = function(this)
		if (this:GetDisabled() or screen.confirm or screen.entering) then
			return
		end

		screen:OnBack()
	end

	self.btnDelete = MakeButton(self, CFG.deleteText, dangerFn)
	self.btnDelete.DoClick = function(this)
		if (this:GetDisabled()) then
			return
		end

		screen:OpenConfirm()
	end

	self.btnEnter = MakeButton(self, CFG.enterText, accentFn)
	self.btnEnter:SetPulse(true)
	self.btnEnter.DoClick = function(this)
		if (this:GetDisabled()) then
			return
		end

		screen:BeginEnter()
	end

	self.btnDelete:SetVisible(false)
	self.btnEnter:SetVisible(false)

	-- окно подтверждения удаления: отдельная панель поверх всего
	local conf = self:Add("Panel")
	conf:SetVisible(false)
	conf.Paint = function(this, pw, ph)
		screen:PaintConfirm(pw, ph)
	end
	conf.OnMousePressed = function() end

	self.confirmPanel = conf

	self.btnYes = MakeButton(conf, CFG.confirmYes, dangerFn)
	self.btnYes.DoClick = function()
		screen:CloseConfirm(true)
	end

	self.btnNo = MakeButton(conf, CFG.confirmNo, accentFn)
	self.btnNo.DoClick = function()
		screen:CloseConfirm(false)
	end
end

-- ===== обратные вызовы (переопределяются панелью) =====
function SCREEN:OnSelect(character)
end

function SCREEN:OnBack()
end

function SCREEN:OnCreate()
end

function SCREEN:OnEnter(character)
end

function SCREEN:OnDelete(character)
end

function SCREEN:GetSelectedCharacter()
	return self.selChar
end

function SCREEN:IsBusy()
	return self.entering != nil
end

function SCREEN:PerformLayout(w, h)
	local barH = math.floor(h * CFG.barHeight)
	local btnH = math.floor(h * 0.052)

	self.btnH = btnH
	self.barH = barH

	self.btnBack:SetSize(math.floor(w * 0.12), btnH)
	self.btnBack:SetPos(40, barH + math.floor(h * 0.018))

	self.confirmPanel:SetSize(w, h)
	self.confirmPanel:SetPos(0, 0)

	local cw, ch = math.floor(w * 0.34), math.floor(h * 0.29)
	local cx, cy = math.floor((w - cw) * 0.5), math.floor((h - ch) * 0.5)

	self.confRect = {x = cx, y = cy, w = cw, h = ch}

	local bw = math.floor((cw - 72) * 0.5)
	local by = cy + ch - btnH - 24

	self.btnYes:SetSize(bw, btnH)
	self.btnYes:SetPos(cx + 24, by)
	self.btnNo:SetSize(bw, btnH)
	self.btnNo:SetPos(cx + cw - 24 - bw, by)

	self:LayoutCards(w, h)
	self:LayoutChildren()
end

-- сброс при каждом открытии меню
function SCREEN:Reset()
	if (self.dragging) then
		self:MouseCapture(false)
	end

	self.shownAt = RealTime()
	self.confirm = false
	self.entering = nil
	self.enterDone = false
	self.dragging = false
	self.sel = 0
	self.selChar = nil
	self.info = nil
	self.hoverIdx = 0
	self.userYaw = 0

	for _, c in ipairs(self.cards) do
		c.hover, c.open, c.lx, c.ly, c.w, c.reveal, c.yaw, c.shake = 0, 0, 0, 0, nil, 0, 0, nil
	end

	self.confirmPanel:SetVisible(false)
	self.btnDelete:SetVisible(false)
	self.btnEnter:SetVisible(false)

	self:SetMouseInputEnabled(true)
end

-- модель персонажа для карточки (рисуется вручную, внутри карточки)
function SCREEN:CreateModel(character)
	local screen = self
	local mp = self:Add("ixModelPanel")

	mp:SetPaintedManually(true)
	mp:SetMouseInputEnabled(false)
	mp:SetModel(character:GetModel(), character:GetData("skin", 0))
	mp:SetFOV(CFG.modelFOV)
	mp.PaintModel = mp.Paint
	mp.yaw = 0

	mp.LayoutEntity = function(this, entity)
		this:RunAnimation()

		if (IsValid(entity)) then
			entity:SetAngles(Angle(0, FaceYaw(this, entity) + this.yaw, 0))
		end
	end

	local entity = mp.Entity

	if (IsValid(entity)) then
		for i = 0, (entity:GetNumBodyGroups() - 1) do
			entity:SetBodygroup(i, 0)
		end

		local groups = character:GetData("groups", nil)

		if (istable(groups)) then
			for k, v in pairs(groups) do
				entity:SetBodygroup(k, v)
			end
		end
	end

	-- кнопки и окно подтверждения остаются выше моделей
	if (IsValid(screen.confirmPanel)) then
		screen.confirmPanel:MoveToFront()
	end

	return mp
end

-- list[i] = {character = персонаж или nil, locked = true/false}
function SCREEN:SetSlots(list)
	local prev = self.selChar
	local want

	for _, c in ipairs(self.cards) do
		if (IsValid(c.model)) then
			c.model:Remove()
		end
	end

	self.cards = {}
	self.hoverIdx = 0

	for i, slot in ipairs(list) do
		local card = {
			slot = slot, hover = 0, open = 0, lx = 0, ly = 0, reveal = 0, yaw = 0,
			hoverStart = 0, shine = -10, x = 0, y = 0, h = 0
		}

		if (slot.character) then
			card.model = self:CreateModel(slot.character)

			if (prev and slot.character == prev) then
				want = i
			end
		end

		self.cards[i] = card
	end

	if (want) then
		-- тот же персонаж остался в списке — выбор не сбрасываем
		self.sel = want
		self.cards[want].open = 1
	else
		self.sel = 0
		self.selChar = nil
		self.info = nil

		if (CFG.autoSelect) then
			local pick

			for i, slot in ipairs(list) do
				if (slot.character) then
					pick = pick or i

					if (IsCurrentCharacter(slot.character)) then
						pick = i

						break
					end
				end
			end

			if (pick) then
				self:Select(pick)
			end
		end
	end

	self:InvalidateLayout()
end

--[[
	Раскладка ряда: без выбора — «гибкие» ширины, как на экране фракций; с выбором — одна карточка
	раскрыта в досье, остальные делят остаток; при входе в игру выбранная занимает весь ряд.
	dt = nil — расставить сразу, без анимации.
]]
function SCREEN:LayoutCards(w, h, dt)
	local n = #self.cards

	if (n == 0) then
		return
	end

	local now = RealTime()
	local gap = math.floor(w * CFG.cardGap)
	local row = w * CFG.rowWidth - gap * (n - 1)
	local base = math.min(row / n, w * CFG.cardMaxWidth)
	local others = math.max(n - 1, 1)
	local openW = math.Clamp(math.max(w * CFG.openWidth, h * 0.92), base, w * 0.68)

	openW = math.min(openW, row - (n - 1) * math.min(w * 0.04, base))
	self.openW = math.floor(openW)

	local rest = math.min((row - openW) / others, base)
	local sum = 0

	for i, c in ipairs(self.cards) do
		c.weight = 1

		if (i == self.hoverIdx and i != self.sel) then
			c.weight = c.slot.locked and (1 + (CFG.hoverGrow - 1) * 0.3) or CFG.hoverGrow

			if (self.sel != 0) then
				c.weight = 1 + (c.weight - 1) * 0.4
			end
		end

		if (i != self.sel) then
			sum = sum + c.weight
		end
	end

	local total, shown = 0, 0

	for i, c in ipairs(self.cards) do
		local target

		if (self.entering) then
			target = (i == self.sel) and w * CFG.rowWidth or 0
		elseif (self.sel == 0) then
			target = base * n * c.weight / sum
		elseif (i == self.sel) then
			target = openW
		else
			target = rest * (n - 1) * c.weight / sum
		end

		if (!c.w or !dt) then
			c.w = target
		else
			c.w = Lerp(math.min(dt * 7, 1), c.w, target)
		end

		total = total + c.w
		shown = shown + math.Clamp(c.w / 24, 0, 1)
	end

	local x = (w - total - gap * math.max(shown - 1, 0)) * 0.5
	local top, ch = h * CFG.cardTop, h * CFG.cardHeight

	for i, c in ipairs(self.cards) do
		local ap = EaseOutCubic(Prog(now - self.shownAt, 0.15 + (i - 1) * 0.09, 0.75))
		local shake = 0

		if (c.shake) then
			local s = now - c.shake

			if (s < 0.4) then
				shake = math.sin(s * 60) * 7 * (1 - s / 0.4)
			else
				c.shake = nil
			end
		end

		c.appear = ap
		c.x, c.y, c.h = x + shake, top + (1 - ap) * 70, ch
		x = x + c.w + gap * math.Clamp(c.w / 24, 0, 1)
	end
end

-- геометрия досье внутри раскрытой карточки (считается от конечной ширины, чтобы текст не «прыгал»)
function SCREEN:DossierRect(c)
	local zone = math.floor(self.openW * 0.4)
	local pad = math.max(math.floor(self.openW * 0.025), 12)

	return math.floor(c.x) + zone + pad, math.floor(c.y) + pad, self.openW - zone - pad * 2, math.floor(c.h) - pad * 2, zone
end

-- модели и кнопки следуют за своими карточками
function SCREEN:LayoutChildren()
	local screenW = self:GetWide()

	for _, c in ipairs(self.cards) do
		local mp = c.model

		if (IsValid(mp) and c.w) then
			local o = EaseOutCubic(c.open)
			local zone = self.openW * 0.4
			local mh = math.floor(c.h * Lerp(o, 0.97, 1.05) * CFG.modelScale)
			local cx = c.x + Lerp(o, c.w * 0.5, zone * 0.5)
			local feet = c.y + c.h * Lerp(o, 0.12, 0.07) + mh * (CFG.wipeFeet - CFG.wipeHead)

			-- область 3D-вида не должна выходить за края экрана, иначе движок искажает картинку:
			-- у крайних карточек модель чуть уменьшается, ноги остаются на месте
			mh = math.max(math.min(mh, math.floor(math.min(cx, screenW - cx) * 2 / 0.886)), 1)

			local mw = math.floor(mh * 0.886)

			mp:SetSize(mw, mh)
			mp:SetPos(math.floor(cx - mw * 0.5), math.floor(feet - mh * CFG.wipeFeet))
		end
	end

	local c = self.cards[self.sel]

	if (c and c.w) then
		local x, y, w, h = self:DossierRect(c)
		local by = y + h - self.btnH
		local delW = math.floor(w * 0.34)

		self.btnDelete:SetSize(delW, self.btnH)
		self.btnDelete:SetPos(x, by)
		self.btnEnter:SetSize(w - delW - 10, self.btnH)
		self.btnEnter:SetPos(x + delW + 10, by)
	end
end

function SCREEN:CardAt(mx, my)
	for i, c in ipairs(self.cards) do
		if (c.w and c.w >= 6 and mx >= c.x and mx <= c.x + c.w and my >= c.y and my <= c.y + c.h) then
			return i
		end
	end

	return 0
end

-- крестик в правом верхнем углу раскрытой карточки
function SCREEN:CloseRect(c)
	return math.floor(c.x + c.w) - 40, math.floor(c.y) + 12, 28, 28
end

function SCREEN:OverClose(mx, my)
	local c = self.cards[self.sel]

	if (!c) then
		return false
	end

	local x, y, w, h = self:CloseRect(c)

	return mx >= x and mx <= x + w and my >= y and my <= y + h
end

function SCREEN:InModelArea(mx, my)
	local c = self.cards[self.sel]

	if (!c) then
		return false
	end

	return mx >= c.x and mx <= c.x + self.openW * 0.4 and my >= c.y and my <= c.y + c.h
end

-- собирает данные для досье
function SCREEN:BuildInfo(character)
	local style = FactionStyle(character:GetFaction())

	local info = {
		char = character,
		name = Upper(tostring(character:GetName() or "")),
		faction = style.name,
		color = style.color,
		logo = style.logo,
		desc = tostring(character:GetDescription() or ""),
		id = character:GetID(),
		money = MoneyText(character),
		created = character.GetCreateTime and FormatTime(character:GetCreateTime()) or nil,
		lastJoin = character.GetLastJoinTime and FormatTime(character:GetLastJoinTime()) or nil,
		attrs = {}
	}

	if (ix.attributes and istable(ix.attributes.list)) then
		local maxValue = ix.config.Get("maxAttributes", 30)

		for key, attr in SortedPairs(ix.attributes.list) do
			if (#info.attrs >= CFG.maxAttributes) then
				break
			end

			local value = character.GetAttribute and character:GetAttribute(key, 0) or 0

			info.attrs[#info.attrs + 1] = {
				name = Upper(L(attr.name or key)),
				value = value,
				max = attr.maxValue or maxValue
			}
		end
	end

	return info
end

function SCREEN:Select(i)
	local c = self.cards[i]

	if (!c or !c.slot.character or self.sel == i) then
		return
	end

	self.sel = i
	self.selChar = c.slot.character
	self.selAt = RealTime()
	self.info = self:BuildInfo(self.selChar)
	self.userYaw = 0

	PlayUI("confirm", 1.05)
	PlayUI("tick", 0.9)

	self:OnSelect(self.selChar)
end

function SCREEN:Deselect()
	if (self.sel == 0 or self.entering or self.confirm) then
		return
	end

	self.sel = 0
	self.selChar = nil

	PlayUI("click", 0.85)
end

function SCREEN:ClickCard(i)
	local c = self.cards[i]

	if (!c) then
		return
	end

	if (c.slot.locked) then
		PlayUI("deny")
		c.shake = RealTime()

		return
	end

	PlayUI("click")

	if (!c.slot.character) then
		self:OnCreate()

		return
	end

	self:Select(i)
end

function SCREEN:BeginEnter()
	if (!self.selChar or self.entering or self.confirm) then
		return
	end

	self.entering = RealTime()
	self.enterDone = false

	PlayUI("confirm")
	PlayUI("boom", 1.1)
end

function SCREEN:OpenConfirm()
	if (!self.selChar or self.entering or self.confirm) then
		return
	end

	self.confirm = true
	self.confirmAt = RealTime()
	self.confirmLines = WrapLines(CFG.confirmText, "ixLoadBody", self.confRect.w - 64, 3)

	self.confirmPanel:SetVisible(true)
	self.confirmPanel:MoveToFront()
	self.btnYes:SetAlpha(0)
	self.btnNo:SetAlpha(0)

	PlayUI("open")
end

function SCREEN:CloseConfirm(bYes)
	self.confirm = false
	self.confirmPanel:SetVisible(false)

	if (bYes and self.selChar) then
		PlayUI("boom", 0.8)
		self:OnDelete(self.selChar)
	else
		PlayUI("click", 0.9)
	end
end

function SCREEN:OnMousePressed(code)
	if (self.confirm or self.entering) then
		return
	end

	if (code == MOUSE_RIGHT) then
		self:Deselect()

		return
	end

	if (code != MOUSE_LEFT) then
		return
	end

	local mx, my = self:CursorPos()

	if (self:OverClose(mx, my)) then
		self:Deselect()

		return
	end

	local i = self:CardAt(mx, my)

	if (i == 0) then
		self:Deselect()
	elseif (i != self.sel) then
		self:ClickCard(i)
	elseif (self:InModelArea(mx, my)) then
		self.dragging = true
		self.dragX = mx
		self.lastDrag = RealTime()

		self:MouseCapture(true)
	end
end

function SCREEN:OnMouseReleased(code)
	if (self.dragging) then
		self.dragging = false
		self.userYaw = math.NormalizeAngle(self.userYaw)
		self.lastDrag = RealTime()

		self:MouseCapture(false)
	end
end

function SCREEN:Think()
	if (!self.btnH) then
		return
	end

	local w, h = self:GetSize()
	local now = RealTime()
	local dt = math.min(RealFrameTime(), 0.05)
	local mx, my = self:CursorPos()
	local hovered = self:IsHovered() and !self.entering and !self.confirm

	-- параллакс от курсора (-1..1), сглаженный
	local tx, ty = 0, 0

	if (CFG.parallax) then
		tx = math.Clamp((mx - w * 0.5) / (w * 0.5), -1, 1)
		ty = math.Clamp((my - h * 0.5) / (h * 0.5), -1, 1)
	end

	self.mx = Lerp(math.min(dt * 3.5, 1), self.mx, tx)
	self.my = Lerp(math.min(dt * 3.5, 1), self.my, ty)

	local hi = hovered and self:CardAt(mx, my) or 0

	if (hi != self.hoverIdx) then
		self.hoverIdx = hi

		if (hi != 0) then
			local c = self.cards[hi]

			c.hoverStart = now
			c.shine = now

			if (hi != self.sel) then
				PlayUI("hover", c.slot.locked and 0.75 or math.Rand(0.96, 1.06))
			end
		end
	end

	if (hi != 0 and (hi != self.sel or self:OverClose(mx, my))) then
		self:SetCursor("hand")
	elseif (hi != 0 and self:InModelArea(mx, my)) then
		self:SetCursor("sizewe")
	else
		self:SetCursor("arrow")
	end

	-- вращение модели: перетаскивание мышью, затем плавный возврат
	if (self.dragging) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self:OnMouseReleased(MOUSE_LEFT)
		else
			self.userYaw = self.userYaw + (mx - self.dragX) * CFG.dragSpeed
			self.dragX = mx
			self.lastDrag = now
		end
	elseif (now - self.lastDrag > CFG.dragReturn) then
		self.userYaw = Lerp(math.min(dt * 1.5, 1), self.userYaw, 0)
	end

	for i, c in ipairs(self.cards) do
		local lx, ly = 0, 0

		if (i == self.hoverIdx and c.w) then
			lx = math.Clamp((mx - (c.x + c.w * 0.5)) / math.max(c.w * 0.5, 1), -1, 1)
			ly = math.Clamp((my - (c.y + c.h * 0.5)) / math.max(c.h * 0.5, 1), -1, 1)
		end

		c.hover = Lerp(math.min(dt * 9, 1), c.hover, (i == self.hoverIdx or i == self.sel) and 1 or 0)
		c.open = Lerp(math.min(dt * 7, 1), c.open, (i == self.sel) and 1 or 0)
		c.lx = Lerp(math.min(dt * 6, 1), c.lx, lx)
		c.ly = Lerp(math.min(dt * 6, 1), c.ly, ly)

		if (now - self.shownAt > 0.4 + (i - 1) * 0.12) then
			c.reveal = math.min(c.reveal + dt / CFG.revealTime, 1)
		end

		if (IsValid(c.model)) then
			local want = c.lx * CFG.modelTurnMax + math.sin(now * 0.8 + i) * 2.5

			if (i == self.sel) then
				want = want * 0.35 + self.userYaw
			end

			c.yaw = Lerp(math.min(dt * (self.dragging and 16 or 5), 1), c.yaw, want)
			c.model.yaw = c.yaw
			c.model.brightness = 0.72 + 0.28 * c.hover
		end
	end

	-- акцент плавно тянется к цвету наведённой или выбранной карточки
	local focus = self.cards[self.sel != 0 and self.sel or self.hoverIdx]
	local target = CFG.idleColor

	if (focus and focus.slot.character) then
		target = FactionStyle(focus.slot.character:GetFaction()).color
	end

	local c, k = self.curAccent, math.min(RealFrameTime() * 6, 1)

	c.r = Lerp(k, c.r, target.r)
	c.g = Lerp(k, c.g, target.g)
	c.b = Lerp(k, c.b, target.b)

	self:LayoutCards(w, h, dt)
	self:LayoutChildren()

	-- кнопки
	local busy = self.confirm or self.entering != nil
	local selected = self.cards[self.sel]
	local da = selected and Clamp01((selected.open - 0.6) / 0.35) or 0
	local show = da > 0.01

	if (self.entering) then
		da = da * (1 - Clamp01((now - self.entering) / (CFG.enterDelay * 0.6)))
	end

	self.btnBack:SetDisabled(busy)
	self.btnBack:SetAlpha(255 * EaseOutCubic(Prog(now - self.shownAt, 0.5, 0.5)))

	for _, button in ipairs({self.btnEnter, self.btnDelete}) do
		button:SetVisible(show)
		button:SetDisabled(busy or !self.selChar)
		button:SetAlpha(255 * da)
	end

	self.btnEnter:SetLabel(self.entering and CFG.enteringText or CFG.enterText)

	if (self.confirm) then
		local ba = Clamp01((EaseOutCubic(Prog(now - self.confirmAt, 0, 0.3)) - 0.5) / 0.5)

		self.btnYes:SetAlpha(255 * ba)
		self.btnNo:SetAlpha(255 * ba)
	end

	-- вход в игру после короткой паузы
	if (self.entering and !self.enterDone and now - self.entering >= CFG.enterDelay) then
		self.enterDone = true
		self:OnEnter(self.selChar)
	end
end


--[[
	ОТРИСОВКА: фон, заголовок
]]
function SCREEN:PaintBackground(w, h, now)
	local ac = self.curAccent
	local pp = CFG.parallaxPower
	local top, bottom = 0, h

	draw.NoTexture()

	if (CFG.menuScene) then
		-- полосы из cl_character остаются открытыми, сцена между ними затемняется
		top, bottom = self.barH, h - self.barH
		surface.SetDrawColor(3, 5, 8, CFG.sceneDim)
	else
		surface.SetDrawColor(4, 6, 10, 255)
	end

	surface.DrawRect(0, top, w, bottom - top)

	-- картинка фракции на фоне, пока открыто досье
	local sc = self.cards[self.sel]

	if (CFG.pageBackdrop and sc and sc.slot.character) then
		local img = FactionStyle(sc.slot.character:GetFaction()).image

		if (img) then
			local sx, sy = self:LocalToScreen(0, top)

			render.SetScissorRect(sx, sy, sx + w, sy + bottom - top, true)
				DrawImage(img, 0, top, w, bottom - top, 1.12, self.mx * pp, self.my * pp, 55 * sc.open)
			render.SetScissorRect(0, 0, 0, 0, false)
		end
	end

	-- туман цвета фракции за выбранной/наведённой карточкой
	local focus = self.cards[self.sel != 0 and self.sel or self.hoverIdx]
	local fx = (focus and focus.w) and (focus.x + focus.w * 0.5) or w * 0.5

	self.glowX = Lerp(math.min(RealFrameTime() * 4, 1), self.glowX or fx, fx)

	local gs = h * 1.5

	surface.SetMaterial(glowMat)
	surface.SetDrawColor(ac.r, ac.g, ac.b, 28 + 10 * math.sin(now * 1.2))
	surface.DrawTexturedRect(self.glowX - gs * 0.5 - self.mx * 50 * pp, h * 0.52 - gs * 0.5 - self.my * 26 * pp, gs, gs)
	draw.NoTexture()

	if (CFG.gridAlpha > 0) then
		local step = math.max(math.floor(h / 12), 48)
		local ox = math.floor(-self.mx * step * 0.4 * pp) % step

		for gx = ox, w, step do
			surface.SetDrawColor(ac.r, ac.g, ac.b, 4 * CFG.gridAlpha)
			surface.DrawRect(gx, top, 1, bottom - top)
		end

		for gy = top + step, bottom - 1, step do
			surface.SetDrawColor(ac.r, ac.g, ac.b, 4 * CFG.gridAlpha)
			surface.DrawRect(0, gy, w, 1)
		end
	end

	-- большие кольца позади карточек (как на экране фракций)
	local rx, ry = w * 0.5 - self.mx * 70 * pp, h * 0.52 - self.my * 36 * pp

	SmoothArc(rx, ry, h * 0.4, 0, 360, 1.5, 100, ac.r, ac.g, ac.b, 26)

	for k = 0, 2 do
		local s = now * 8 + k * 120

		SmoothArc(rx, ry, h * 0.4, s, s + 18, 3, 8, ac.r, ac.g, ac.b, 90)
	end

	-- частицы
	surface.SetMaterial(glowMat)

	for _, p in ipairs(self.particles) do
		local py = (p.y - now * p.sp) % 1
		local px = p.x + math.sin(now * 0.3 + p.ph) * 0.02
		local size = p.s * 2.6 * p.d
		local a = (28 + 70 * p.d) * (0.5 + 0.5 * math.sin(now * 1.3 + p.ph))

		surface.SetDrawColor(ac.r, ac.g, ac.b, a)
		surface.DrawTexturedRect(px * w - self.mx * 46 * p.d * pp, top + py * (bottom - top - size), size, size)
	end

	draw.NoTexture()
end

function SCREEN:PaintHeading(w, h, now, since)
	local ac = self.curAccent
	local a = EaseOutCubic(Clamp01(since / 0.8))
	local hy = math.floor(h * 0.125)
	local cx = math.floor(w * 0.5 - self.mx * 8 * CFG.parallaxPower)
	-- место под заголовок: между кнопкой «назад» и карточкой «архив»
	local archive = CFG.archiveText .. "  //  " .. #self.cards .. " / " .. #self.cards
	local side = math.max(math.floor(w * 0.12), SpacedWidth(archive, "ixLoadTag", 3) + 36) + 64
	local room = w - side * 2
	local headFont, spacing = "ixLoadHead", 12

	while (spacing > 2 and SpacedWidth(CFG.heading, headFont, spacing) > room) do
		spacing = spacing - 1
	end

	if (SpacedWidth(CFG.heading, headFont, spacing) > room) then
		headFont = "ixLoadName2"
	end

	local fw = SpacedWidth(CFG.heading, headFont, spacing)

	DrawSpaced(TypeText(CFG.heading, since / 0.9), headFont, cx - fw * 0.5, hy, 255, 255, 255, 240 * a, LEFT, spacing, true)

	local lw = math.floor(w * 0.2 * EaseOutCubic(Prog(since, 0.2, 0.9)))
	local ly = hy + math.floor(h * 0.036)

	draw.NoTexture()
	surface.SetDrawColor(ac.r, ac.g, ac.b, 220 * a)
	surface.DrawRect(math.floor(cx - lw * 0.5), ly, lw, 2)

	local sp = (now * 0.35) % 1

	surface.SetDrawColor(255, 255, 255, 200 * a)
	surface.DrawRect(math.floor(cx - lw * 0.5 + lw * sp - 12), ly, 24, 2)

	local sw = SpacedWidth(CFG.subHeading, "ixLoadSmall", 4)

	DrawSpaced(TypeText(CFG.subHeading, (since - 0.4) / 1.3), "ixLoadSmall", cx - sw * 0.5, ly + math.floor(h * 0.025), 255, 255, 255, 140 * a, LEFT, 4)

	-- карточка «архив» справа сверху
	local used = 0

	for _, c in ipairs(self.cards) do
		if (c.slot.character) then
			used = used + 1
		end
	end

	local text = CFG.archiveText .. "  //  " .. used .. " / " .. #self.cards
	local tw = SpacedWidth(text, "ixLoadTag", 3)
	local pw, ph = tw + 36, self.btnH - 6
	local px, py = w - 40 - pw, self.barH + math.floor(h * 0.018) + 3

	DrawPlate(px, py, pw, ph, ac, a)
	DrawSpaced(text, "ixLoadTag", px + 20, py + ph * 0.5, 255, 255, 255, 190 * a, LEFT, 3)
end

-- счётчики слотов внизу: три маленькие карточки
function SCREEN:PaintCounters(w, h, since)
	local used, free, locked = 0, 0, 0

	for _, c in ipairs(self.cards) do
		if (c.slot.character) then
			used = used + 1
		elseif (c.slot.locked) then
			locked = locked + 1
		else
			free = free + 1
		end
	end

	local list = {
		{"ЗАНЯТО", used, self.curAccent},
		{"СВОБОДНО", free, color_white},
		{"ЗАБЛОКИРОВАНО", locked, CFG.lockedColor}
	}
	local pw, ph, gap = math.floor(w * 0.11), math.floor(h * 0.038), math.floor(w * 0.008)

	for _, item in ipairs(list) do
		pw = math.max(pw, SpacedWidth(item[1], "ixLoadTag", 3) + 64)
	end

	local x = math.floor((w - pw * #list - gap * (#list - 1)) * 0.5)
	local y = math.floor(h * 0.862)

	for i, item in ipairs(list) do
		local a = EaseOutCubic(Prog(since, 0.8 + i * 0.08, 0.5))
		local px = x + (i - 1) * (pw + gap)

		DrawPlate(px, y, pw, ph, item[3], a)
		DrawSpaced(item[1], "ixLoadTag", px + 14, y + ph * 0.5, 255, 255, 255, 150 * a, LEFT, 3)
		DrawSpaced(tostring(item[2]), "ixLoadMid", px + pw - 14, y + ph * 0.5, 255, 255, 255, 240 * a, RIGHT, 1)
	end
end

--[[
	ОТРИСОВКА: карточка
]]
-- фон карточки: картинка фракции или заставка в цвете слота
function SCREEN:DrawArt(i, c, x, y, cw, ch, col, image, now, px, py)
	local hv = c.hover
	local r, g, b = col.r, col.g, col.b

	if (image) then
		DrawImage(image, x, y, cw, ch, CFG.imageOverscan + 0.06 * hv + 0.012 * math.sin(now * 0.8 + i), px, py, 255)

		return
	end

	draw.NoTexture()
	surface.SetDrawColor(5 + r * 0.07, 6 + g * 0.07, 9 + b * 0.07, 255)
	surface.DrawRect(x, y, cw, ch)
	GradV(x, y, cw, math.floor(ch * 0.75), r, g, b, 70 + 30 * hv, 0, 24)

	local step = 46
	local off = math.floor(-px * 26) % step

	for k = -8, math.ceil((cw + ch) / step) do
		local lx = x + k * step + off

		SmoothLine(lx, y + ch, lx + ch * 0.6, y, 1, r, g, b, 12 + 12 * hv)
	end
end

-- «пол» под моделью и свечение за ней
function SCREEN:DrawFloor(cx, fy, rx, col, hv, now)
	local r, g, b = col.r, col.g, col.b

	surface.SetMaterial(glowMat)
	surface.SetDrawColor(r, g, b, 45 + 55 * hv)
	surface.DrawTexturedRect(cx - rx * 1.8, fy - rx * 3.4, rx * 3.6, rx * 3.8)
	draw.NoTexture()

	SmoothArc(cx, fy, rx, 0, 360, 2, 64, r, g, b, 90 + 100 * hv, 0.2)
	SmoothArc(cx, fy, rx * 0.7, 0, 360, 1, 48, 255, 255, 255, 30 + 40 * hv, 0.2)

	for k = 0, 3 do
		local s = now * (30 + 20 * hv) + k * 90

		SmoothArc(cx, fy, rx * 1.14, s, s + 24, 3, 8, 255, 255, 255, 60 + 100 * hv, 0.2)
	end
end

-- модель с проявлением снизу вверх; рисуется в пределах прямоугольника (x0, y0)-(x1, y1)
function SCREEN:DrawModel(c, x0, y0, x1, y1, alpha, col)
	local mp = c.model

	if (!IsValid(mp) or !IsValid(mp.Entity) or c.reveal <= 0.001) then
		return
	end

	local e = EaseOutCubic(c.reveal)
	local px, py = mp:GetPos()
	local mw, mh = mp:GetSize()
	local lineY = py + mh * (CFG.wipeFeet - (CFG.wipeFeet - CFG.wipeHead) * e)
	local top = (e >= 0.999) and y0 or math.max(y0, math.floor(lineY))
	local sx, sy = self:LocalToScreen(0, 0)
	local old = surface.GetAlphaMultiplier()

	render.SetScissorRect(sx + x0, sy + top, sx + x1, sy + y1, true)
		mp:SetAlpha(255 * alpha)
		mp:PaintManual()
	render.SetScissorRect(sx + x0, sy + y0, sx + x1, sy + y1, true)

	surface.SetAlphaMultiplier(old)

	if (e < 0.999) then
		local lx0, lx1 = math.max(x0, px + mw * 0.2), math.min(x1, px + mw * 0.8)

		SmoothLine(lx0, lineY, lx1, lineY, 2, 255, 255, 255, 230 * (1 - e * 0.6))
		SmoothLine(lx0, lineY + 3, lx1, lineY + 3, 2, col.r, col.g, col.b, 180 * (1 - e * 0.6))
	end
end

-- текст свёрнутой карточки: метка, имя, раскрывающееся описание, девиз и нижняя строка
function SCREEN:DrawCardText(c, data, x, y, cw, ch, col, now, px)
	local hv = c.hover
	local r, g, b = col.r, col.g, col.b
	local padX = math.max(math.floor(cw * 0.075), 12)
	local innerW = cw - padX * 2

	-- слишком узкая карточка (персонажей много): оставляем только стрелку
	if (innerW < 110) then
		local ax, ay = x + cw * 0.5 - 3, y + ch - math.floor(ch * 0.06)

		if (!data.locked and cw > 20) then
			SmoothLine(ax, ay - 6, ax + 6, ay, 1.6, r, g, b, 140 + 115 * hv)
			SmoothLine(ax + 6, ay, ax, ay + 6, 1.6, r, g, b, 140 + 115 * hv)
		end

		return
	end

	local tx = x + padX + math.floor(-px * 6)
	local ctaH = math.max(math.floor(ch * 0.075), 28)
	local ctaY = y + ch - math.floor(ch * 0.03) - ctaH
	local br, bg, bb = Lerp(0.45, r, 255), Lerp(0.45, g, 255), Lerp(0.45, b, 255)
	local ka = data.dim and 0.6 or 1

	-- переносы кэшируются; ширина округляется, чтобы не пересчитывать их каждый кадр анимации
	local wrapW = math.floor(innerW / 8) * 8
	local cache = c.text

	if (!cache or cache.w != wrapW) then
		cache = {w = wrapW}
		cache.nameFont, cache.name, cache.nameH = FitName(data.name, wrapW)
		cache.slogan = data.slogan != "" and WrapLines(data.slogan, "ixLoadSlogan", wrapW, 2) or {}

		for k, line in ipairs(cache.slogan) do
			cache.slogan[k] = Ellipsize(line, "ixLoadSlogan", wrapW)
		end

		cache.desc = data.desc != "" and WrapLines(data.desc, "ixLoadBody", wrapW, 5) or {}
		c.text = cache
	end

	draw.NoTexture()
	surface.SetDrawColor(255, 255, 255, 30)
	surface.DrawRect(x + padX, ctaY, innerW, 1)

	if (data.locked) then
		DrawSpaced(Ellipsize(data.cta, "ixLoadCta", innerW * 0.75), "ixLoadCta", tx, ctaY + ctaH * 0.5, 225, 110, 110, 215, LEFT, 3)
	else
		surface.SetDrawColor(r, g, b, 230 * hv)
		surface.DrawRect(x + padX, ctaY, math.floor(innerW * hv), 1)

		-- подпись рисуется, только если помещается рядом со стрелкой
		if (SpacedWidth(data.cta, "ixLoadCta", 3) <= innerW - 28) then
			DrawSpaced(data.cta, "ixLoadCta", tx + math.floor(8 * hv), ctaY + ctaH * 0.5, 255, 255, 255, 120 + 135 * hv, LEFT, 3)
		end

		local ax = x + cw - padX - 14 + math.floor(6 * hv)
		local acy = ctaY + ctaH * 0.5

		SmoothLine(ax, acy - 6, ax + 6, acy, 1.6, r, g, b, 140 + 115 * hv)
		SmoothLine(ax + 6, acy, ax, acy + 6, 1.6, r, g, b, 140 + 115 * hv)
	end

	local slh = FontHeight("ixLoadSlogan") + 2
	local sTop = ctaY - 12 - #cache.slogan * slh

	for k, line in ipairs(cache.slogan) do
		DrawSpaced(line, "ixLoadSlogan", tx, sTop + (k - 0.5) * slh, br, bg, bb, (170 + 85 * hv) * ka, LEFT, 0)
	end

	-- описание раскрывается при наведении
	local dlh = FontHeight("ixLoadBody") + 3
	local dH = #cache.desc > 0 and (#cache.desc * dlh + 10) or 0
	local dTop = sTop - dH * hv

	if (dH > 0 and hv > 0.05) then
		local total = 0

		for _, line in ipairs(cache.desc) do
			total = total + (utf8.len(line) or #line)
		end

		local shown = math.floor(total * Clamp01((now - c.hoverStart - 0.1) / 0.7))

		for k, line in ipairs(cache.desc) do
			local len = utf8.len(line) or #line

			draw.SimpleText(TypeText(line, shown / math.max(len, 1)), "ixLoadBody", tx, math.floor(dTop + 4 + (k - 1) * dlh), Color(255, 255, 255, 200 * hv * hv), LEFT, TOP)

			shown = math.max(shown - len, 0)
		end
	end

	local nTop = dTop - 10 - #cache.name * cache.nameH

	for k, line in ipairs(cache.name) do
		DrawSpaced(line, cache.nameFont, tx, nTop + (k - 0.5) * cache.nameH, 255, 255, 255, 250 * ka, LEFT, 1, true)
	end

	local tagY = nTop - 12

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, 255 * ka)
	surface.DrawRect(tx, math.floor(tagY - 3), 6, 6)
	DrawSpaced(Ellipsize(data.tag, "ixLoadTag", innerW * 0.72), "ixLoadTag", tx + 16, tagY, br, bg, bb, 220 * ka, LEFT, 2)
end

-- досье внутри раскрытой карточки: каждый блок — отдельная маленькая карточка
function SCREEN:DrawDossier(c, now, alpha)
	local info = self.info

	if (!info or alpha <= 0.01) then
		return
	end

	local col = info.color
	local r, g, b = col.r, col.g, col.b
	local t = now - self.selAt
	local x, y, w, h = self:DossierRect(c)
	local limit = y + h - self.btnH - 10
	local tagH = FontHeight("ixLoadTag")
	local bodyH = FontHeight("ixLoadBody")
	local midH = FontHeight("ixLoadMid")
	local gap = math.max(math.floor(h * 0.012), 5)
	local lineH = math.floor(bodyH * 1.2)

	-- блок появляется со сдвигом справа
	local function Block(delay)
		local p = EaseOutCubic(Prog(t, delay, 0.4))

		return p, x + math.floor(24 * (1 - p))
	end

	if (!c.dossier or c.dossier.info != info or c.dossier.w != w) then
		local d = {info = info, w = w}
		local text = (string.Trim(info.desc) == "") and CFG.noDescText or info.desc

		d.nameFont, d.name, d.nameH = FitName(info.name, w - 36)
		d.desc = WrapLines(text, "ixLoadBody", w - 28, CFG.descLines)
		d.full = text
		c.dossier = d
	end

	local d = c.dossier

	-- шапка и имя
	DrawSpaced(CFG.dossierText .. "  //  " .. CFG.slotLabel .. " " .. string.format("%02d", self.sel), "ixLoadTag", x, y + tagH * 0.5, r, g, b, 235 * Prog(t, 0, 0.25), LEFT, 3)

	y = y + tagH + gap

	local pName = Prog(t, 0.08, 0.5)

	for k, line in ipairs(d.name) do
		DrawSpaced(TypeText(line, pName), d.nameFont, x, y + (k - 0.5) * d.nameH, 255, 255, 255, 255, LEFT, 1, true)
	end

	y = y + #d.name * d.nameH + 4

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, 40)
	surface.DrawRect(x, y, w, 1)
	surface.SetDrawColor(r, g, b, 230)
	surface.DrawRect(x, y, math.floor(w * EaseOutCubic(Prog(t, 0.2, 0.5))), 2)

	y = y + gap + 3

	-- карточка фракции
	local fh = tagH + midH + 14
	local p, bx = Block(0.25)

	DrawPlate(bx, y, w, fh, col, p)

	local textX = bx + 14

	if (info.logo) then
		local lw = DrawLogo(info.logo, bx + 14 + fh * 0.5, y + fh * 0.5, fh - 12, col, 235 * p, 40 * p, fh)

		textX = bx + 14 + math.max(lw, fh) + 8
	end

	DrawSpaced(CFG.factionLabel, "ixLoadTag", textX, y + 6 + tagH * 0.5, r, g, b, 200 * p, LEFT, 3)
	draw.SimpleText(Ellipsize(info.faction, "ixLoadMid", bx + w - textX - 12), "ixLoadMid", textX, y + 8 + tagH, Color(255, 255, 255, 240 * p), LEFT, TOP)

	y = y + fh + gap

	-- карточки данных 2x2
	local cells = {
		{"ИДЕНТИФИКАТОР", string.format("#%06d", info.id)},
		{"СРЕДСТВА", info.money or "-"}
	}

	if (info.created) then
		cells[#cells + 1] = {"СОЗДАН", info.created}
	end

	if (info.lastJoin) then
		cells[#cells + 1] = {"ПОСЛЕДНИЙ ВХОД", info.lastJoin}
	end

	if (#cells < 4) then
		cells[#cells + 1] = {"СТАТУС", IsCurrentCharacter(info.char) and CFG.activeText or "В АРХИВЕ"}
	end

	if (#cells < 4) then
		cells[#cells + 1] = {"ДОПУСК", "ПОДТВЕРЖДЁН"}
	end

	local cellW = math.floor((w - gap) * 0.5)
	local cellH = tagH + midH + 12
	local cellsH = cellH * 2 + gap

	-- описанию достаётся столько строк, сколько остаётся после данных и характеристик
	local attrH = tagH + 20
	local attrRows = math.ceil(#info.attrs / 2)
	local attrTotal = attrRows > 0 and (attrRows * (attrH + gap)) or 0
	local descHead = tagH + 18
	local fit = math.floor((limit - y - cellsH - attrTotal - gap * 2 - descHead) / lineH)
	local count = math.Clamp(fit, 1, #d.desc)

	if (d.count != count) then
		d.count = count
		d.shown = WrapLines(d.full, "ixLoadBody", w - 28, count)
	end

	local dh = descHead + #d.shown * lineH

	p, bx = Block(0.35)
	DrawPlate(bx, y, w, dh, col, p)
	DrawSpaced(CFG.descLabel, "ixLoadTag", bx + 14, y + 7 + tagH * 0.5, r, g, b, 200 * p, LEFT, 3)

	local total = 0

	for _, line in ipairs(d.shown) do
		total = total + (utf8.len(line) or #line)
	end

	local shown = math.floor(total * Prog(t, 0.5, math.Clamp(total * 0.01, 0.3, 1.2)))

	for k, line in ipairs(d.shown) do
		local len = utf8.len(line) or #line

		draw.SimpleText(TypeText(line, shown / math.max(len, 1)), "ixLoadBody", bx + 14, y + tagH + 12 + (k - 1) * lineH, Color(255, 255, 255, 210 * p), LEFT, TOP)

		shown = math.max(shown - len, 0)
	end

	y = y + dh + gap

	for i, cell in ipairs(cells) do
		local column, row = (i - 1) % 2, math.floor((i - 1) / 2)

		p, bx = Block(0.45 + (i - 1) * 0.06)

		local cx = bx + column * (cellW + gap)
		local cy = y + row * (cellH + gap)

		DrawPlate(cx, cy, cellW, cellH, col, p)
		DrawSpaced(cell[1], "ixLoadTag", cx + 14, cy + 5 + tagH * 0.5, r, g, b, 190 * p, LEFT, 2)
		draw.SimpleText(Ellipsize(cell[2], "ixLoadMid", cellW - 24), "ixLoadMid", cx + 14, cy + tagH + 7, Color(255, 255, 255, 235 * p), LEFT, TOP)
	end

	y = y + cellsH + gap

	-- характеристики: по две в ряд, полосы заполняются по очереди
	for i, attr in ipairs(info.attrs) do
		local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
		local cy = y + row * (attrH + gap)

		if (cy + attrH > limit) then
			break
		end

		p, bx = Block(0.65 + (i - 1) * 0.06)

		local cx = bx + column * (cellW + gap)
		local e = EaseOutCubic(Prog(t, 0.8 + (i - 1) * 0.08, 0.6))
		local frac = Clamp01(attr.value / math.max(attr.max, 1))
		local barW = cellW - 28
		local barY = cy + attrH - 9

		DrawPlate(cx, cy, cellW, attrH, col, p)
		DrawSpaced(Ellipsize(attr.name, "ixLoadTag", barW * 0.7), "ixLoadTag", cx + 14, cy + 5 + tagH * 0.5, 255, 255, 255, 200 * p, LEFT, 1)
		DrawSpaced(tostring(math.floor(attr.value * e + 0.5)), "ixLoadTag", cx + cellW - 14, cy + 5 + tagH * 0.5, 255, 255, 255, 235 * p, RIGHT, 1)

		draw.NoTexture()
		surface.SetDrawColor(r, g, b, 45 * p)
		surface.DrawRect(cx + 14, barY, barW, 4)
		surface.SetDrawColor(255, 255, 255, 235 * p)
		surface.DrawRect(cx + 14, barY, math.floor(barW * frac * e), 4)
		surface.SetDrawColor(7, 10, 15, 210 * p)

		for s = 1, 9 do
			surface.DrawRect(cx + 14 + math.floor(barW * s / 10), barY, 1, 4)
		end
	end
end

function SCREEN:DrawCard(i, c, now)
	local slot = c.slot
	local character = slot.character
	local alpha = c.appear or 0

	if (self.entering and i != self.sel) then
		alpha = alpha * (1 - Clamp01((now - self.entering) / 0.4))
	end

	if (alpha <= 0.01 or !c.w or c.w < 6) then
		return
	end

	local x, y = math.floor(c.x), math.floor(c.y)
	local cw, ch = math.floor(c.w), math.floor(c.h)
	local hv, o = c.hover, c.open
	local style = character and FactionStyle(character:GetFaction())
	local col = style and style.color or (slot.locked and CFG.lockedColor or CFG.idleColor)
	local r, g, b = col.r, col.g, col.b
	local pp = CFG.parallaxPower
	local px = math.Clamp((self.mx * 0.55 + c.lx * 0.65) * pp, -1, 1)
	local py = math.Clamp((self.my * 0.55 + c.ly * 0.65) * pp, -1, 1)
	local old = surface.GetAlphaMultiplier()
	local live = !slot.locked

	surface.SetAlphaMultiplier(old * alpha)

	if (hv > 0.03 and live) then
		surface.SetMaterial(glowMat)
		surface.SetDrawColor(r, g, b, 55 * hv)
		surface.DrawTexturedRect(x - cw * 0.25, y - ch * 0.1, cw * 1.5, ch * 1.2)
		draw.NoTexture()
	end

	local sx, sy = self:LocalToScreen(x, y)

	render.SetScissorRect(sx, sy, sx + cw, sy + ch, true)

	-- 1) фон
	self:DrawArt(i, c, x, y, cw, ch, col, style and style.image, now, px, py)

	-- большой номер слота
	local indexFont = (cw < ch * 0.25) and "ixLoadName1" or "ixLoadIndex"

	DrawSpaced(string.format("%02d", i), indexFont, x + math.max(math.floor(cw * 0.04), 12) + math.floor(-px * 16), y + math.floor(ch * 0.1), 255, 255, 255, (26 + 54 * hv) * (live and 1 or 0.6), LEFT, 2)

	-- 2) содержимое: персонаж, плюс или замок
	if (character) then
		local eo = EaseOutCubic(o)
		local zone = math.floor(Lerp(eo, cw, math.min(self.openW * 0.4, cw)))
		local fx = x + Lerp(eo, cw * 0.5, self.openW * 0.2)

		self:DrawFloor(fx, y + ch * 0.855, math.min(cw * 0.36, ch * 0.2), col, hv, now)
		self:DrawModel(c, x, y, x + zone, y + ch, alpha * (self.sel != 0 and i != self.sel and 0.8 or 1), col)

		-- DrawModel меняет область обрезки — возвращаем обрезку по карточке
		render.SetScissorRect(sx, sy, sx + cw, sy + ch, true)
	else
		local mx, my = x + cw * 0.5 - px * 12, y + ch * 0.36 - py * 8
		local R = math.min(cw * 0.26, ch * 0.13)
		local pulse = 0.5 + 0.5 * math.sin(now * 2 + i)

		SmoothArc(mx, my, R, 0, 360, 2, 64, r, g, b, 90 + 90 * hv)

		for k = 0, 3 do
			local s = now * (22 + 30 * hv) * (live and 1 or 0.2) + k * 90

			SmoothArc(mx, my, R * 1.22, s, s + 28, 3, 10, 255, 255, 255, live and (80 + 100 * hv) or 40)
		end

		if (live) then
			local s = R * (0.34 + 0.1 * hv)

			SmoothLine(mx - s, my, mx + s, my, 3, 255, 255, 255, 170 + 80 * pulse)
			SmoothLine(mx, my - s, mx, my + s, 3, 255, 255, 255, 170 + 80 * pulse)
		else
			DrawLock(mx, my - R * 0.05, R * 0.78, 220, 224, 235, 130 + 70 * pulse, hv * math.abs(math.sin(now * 14)) * 3)

			-- штриховка заблокированной карточки
			draw.NoTexture()

			for gx = -ch, cw, 22 do
				SmoothLine(x + gx, y + ch, x + gx + ch, y, 1, 255, 255, 255, 7)
			end
		end
	end

	-- 3) затемнение под текст
	GradV(x, y, cw, math.floor(ch * 0.2), 0, 0, 0, 140, 0, 10)
	GradV(x, y + math.floor(ch * 0.46), cw, ch - math.floor(ch * 0.46), 0, 0, 0, 0, 245 * (1 - o * 0.55), 24)

	draw.NoTexture()
	surface.SetDrawColor(0, 0, 0, (1 - hv) * (self.sel != 0 and 110 or 60) + (slot.locked and 80 or 0))
	surface.DrawRect(x, y, cw, ch)

	if (hv > 0.02 and live) then
		GradV(x, y + math.floor(ch * 0.7), cw, ch - math.floor(ch * 0.7), r, g, b, 0, 60 * hv * (1 - o * 0.6), 14)
	end

	if (CFG.scanlines) then
		draw.NoTexture()
		surface.SetDrawColor(0, 0, 0, 34)

		for ly = y + math.floor((now * 8) % 4), y + ch - 1, 4 do
			surface.DrawRect(x, ly, cw, 1)
		end
	end

	-- блик при наведении
	local st = (now - c.shine) * 1.5

	if (hv > 0.05 and live and i != self.sel and st < 1) then
		local bx = math.floor(x - 60 + (cw + 120) * EaseOutCubic(st))

		draw.NoTexture()

		for k = 0, 9 do
			surface.SetDrawColor(255, 255, 255, 30 * math.sin((k + 0.5) / 10 * math.pi) * hv)
			surface.DrawRect(bx + k * 7, y, 7, ch)
		end
	end

	-- логотип фракции и метка «в игре»
	local rightEdge = x + math.floor(Lerp(EaseOutCubic(o), cw, math.min(self.openW * 0.4, cw)))

	if (style and style.logo and cw > 150) then
		DrawLogo(style.logo, rightEdge - ch * 0.07, y + ch * 0.085, ch * 0.065, col, 220, 30, ch * 0.1)
	end

	if (character and IsCurrentCharacter(character) and cw > 100) then
		local tw = SpacedWidth(CFG.activeText, "ixLoadTag", 3) + 24
		local bh = FontHeight("ixLoadTag") + 10
		local bx = x + math.max(math.floor(cw * 0.04), 12)
		local byy = y + math.floor(ch * 0.19)

		DrawPlate(bx, byy, tw, bh, col, 1)
		DrawSpaced(CFG.activeText, "ixLoadTag", bx + 14, byy + bh * 0.5, 255, 255, 255, 230, LEFT, 3)
	end

	-- 4) текст свёрнутой карточки
	local ta = Clamp01(1 - o * 2.2)

	if (ta > 0.01) then
		local data

		if (character) then
			data = {
				name = Upper(tostring(character:GetName() or "")),
				tag = style.tag or (CFG.slotLabel .. " " .. string.format("%02d", i)),
				slogan = style.name,
				desc = tostring(character:GetDescription() or ""),
				cta = CFG.openText
			}
		elseif (slot.locked) then
			data = {name = CFG.lockedText, tag = CFG.slotLabel .. " " .. string.format("%02d", i), slogan = CFG.lockedSlogan, desc = CFG.lockedDesc, cta = CFG.lockedCta, locked = true, dim = true}
		else
			data = {name = CFG.freeText, tag = CFG.slotLabel .. " " .. string.format("%02d", i), slogan = CFG.freeSlogan, desc = CFG.freeDesc, cta = CFG.createText}
		end

		surface.SetAlphaMultiplier(old * alpha * ta)
			self:DrawCardText(c, data, x, y, cw, ch, col, now, px)
		surface.SetAlphaMultiplier(old * alpha)
	end

	-- 5) досье раскрытой карточки
	if (i == self.sel and character) then
		local da = Clamp01((o - 0.55) / 0.4)

		if (self.entering) then
			da = da * (1 - Clamp01((now - self.entering) / (CFG.enterDelay * 0.6)))
		end

		local zone = math.floor(self.openW * 0.4)

		GradH(x + zone - 60, y, 60, ch, 5, 7, 11, 0, 225 * o, 10)
		draw.NoTexture()
		surface.SetDrawColor(5, 7, 11, 225 * o)
		surface.DrawRect(x + zone, y, math.max(cw - zone, 0), ch)

		surface.SetAlphaMultiplier(old * alpha * da)
			self:DrawDossier(c, now, da)

			-- крестик и подсказка о вращении
			if (!self.entering) then
				local qx, qy, qw, qh = self:CloseRect(c)
				local mx, my = self:CursorPos()
				local over = self:OverClose(mx, my)

				DrawPlate(qx, qy, qw, qh, col, over and 1 or 0.7)
				SmoothLine(qx + 9, qy + 9, qx + qw - 9, qy + qh - 9, 1.6, 255, 255, 255, over and 255 or 170)
				SmoothLine(qx + qw - 9, qy + 9, qx + 9, qy + qh - 9, 1.6, 255, 255, 255, over and 255 or 170)

				local hint = Ellipsize(CFG.dragHint, "ixLoadTag", zone * 0.82)

				DrawSpaced(hint, "ixLoadTag", x + zone * 0.5, y + ch - math.floor(ch * 0.035), 255, 255, 255, 110 + 50 * math.sin(now * 2), C, 1)
			end
		surface.SetAlphaMultiplier(old * alpha)
	end

	-- вспышка выбора
	if (i == self.sel) then
		local p = (now - self.selAt) / 0.6

		if (p >= 0 and p < 1) then
			draw.NoTexture()
			surface.SetDrawColor(Lerp(0.6, r, 255), Lerp(0.6, g, 255), Lerp(0.6, b, 255), 90 * (1 - p) ^ 2)
			surface.DrawRect(x, y, cw, ch)
		end
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	-- 6) рамка, верхняя полоса, скобки
	draw.NoTexture()

	if (live) then
		surface.SetDrawColor(Lerp(hv, 255, r), Lerp(hv, 255, g), Lerp(hv, 255, b), 30 + 170 * hv)
	else
		surface.SetDrawColor(255, 255, 255, 26)
	end

	surface.DrawOutlinedRect(x, y, cw, ch, 1)
	surface.SetDrawColor(r, g, b, 220)
	surface.DrawRect(x, y, math.floor(cw * (0.22 + 0.78 * hv)), 3)

	if (live and hv > 0.02) then
		DrawBrackets(x - 4, y - 4, cw + 8, ch + 8, 10 + math.floor(14 * hv), 255, 255, 255, 230 * hv)
	end

	surface.SetAlphaMultiplier(old)
end

function SCREEN:Paint(w, h)
	if (!self.btnH) then
		return
	end

	local now = RealTime()
	local since = now - self.shownAt

	self:PaintBackground(w, h, now)
	self:PaintHeading(w, h, now, since)

	-- сначала обычные карточки, наведённая и выбранная рисуются поверх соседей
	for i, c in ipairs(self.cards) do
		if (i != self.hoverIdx and i != self.sel) then
			self:DrawCard(i, c, now)
		end
	end

	if (self.hoverIdx != 0 and self.hoverIdx != self.sel and self.cards[self.hoverIdx]) then
		self:DrawCard(self.hoverIdx, self.cards[self.hoverIdx], now)
	end

	if (self.cards[self.sel]) then
		self:DrawCard(self.sel, self.cards[self.sel], now)
	end

	self:PaintCounters(w, h, since)
end

-- вход в игру: вспышка в цвете фракции и уход в тёмный фон
function SCREEN:PaintOver(w, h)
	if (!self.entering) then
		return
	end

	local t = RealTime() - self.entering
	local c = self.curAccent
	local flash = (1 - Clamp01(t / 0.5)) ^ 2

	draw.NoTexture()

	if (flash > 0) then
		surface.SetDrawColor(Lerp(0.7, c.r, 255), Lerp(0.7, c.g, 255), Lerp(0.7, c.b, 255), 110 * flash)
		surface.DrawRect(0, 0, w, h)
	end

	for r = 0, 1 do
		local p = (t - r * 0.15) / 1.1

		if (p > 0 and p < 1) then
			SmoothArc(w * 0.5, h * 0.5, h * 0.12 + EaseOutExpo(p) * h * 0.75, 0, 360, 2 + (1 - p) * 5, 120, c.r, c.g, c.b, 220 * (1 - p) ^ 2)
		end
	end

	local fo = Clamp01((t - CFG.enterDelay * 0.45) / 0.4)

	if (fo > 0) then
		draw.NoTexture()
		surface.SetDrawColor(4, 6, 10, 255 * fo)
		surface.DrawRect(0, 0, w, h)
	end
end

-- окно подтверждения удаления (рисуется панелью confirmPanel под кнопками «да/нет»)
function SCREEN:PaintConfirm(w, h)
	local rect = self.confRect
	local now = RealTime()
	local p = Prog(now - self.confirmAt, 0, 0.3)
	local e = EaseOutCubic(p)
	local red = CFG.dangerColor
	local x, y, cw, ch = rect.x, rect.y, rect.w, rect.h
	local pulse = 0.5 + 0.5 * math.sin(now * 4)

	draw.NoTexture()

	surface.SetDrawColor(0, 0, 0, 200 * e)
	surface.DrawRect(0, 0, w, h)

	-- карточка раскрывается от центра по вертикали
	local rh = math.floor(ch * e)
	local ry = y + math.floor((ch - rh) * 0.5)

	surface.SetDrawColor(9, 12, 18, 245 * e)
	surface.DrawRect(x, ry, cw, rh)
	surface.SetDrawColor(red.r, red.g, red.b, (18 + 10 * pulse) * e)
	surface.DrawRect(x, ry, cw, rh)

	if (p < 0.55) then
		return
	end

	local k = Clamp01((p - 0.55) / 0.45)

	-- бегущие предупреждающие полосы сверху
	local bar = 10
	local sx, sy = self:LocalToScreen(x, y)

	render.SetScissorRect(sx, sy, sx + cw, sy + bar, true)
		draw.NoTexture()
		surface.SetDrawColor(red.r, red.g, red.b, 200 * k)

		local off = (now * 30) % 24

		for gx = -bar - 24, cw, 24 do
			SetQuad(x + gx + off + bar, y, x + gx + off + bar + 12, y, x + gx + off + 12, y + bar, x + gx + off, y + bar)
		end
	render.SetScissorRect(0, 0, 0, 0, false)

	draw.NoTexture()
	surface.SetDrawColor(red.r, red.g, red.b, 200 * k)
	surface.DrawOutlinedRect(x, y, cw, ch, 1)
	DrawBrackets(x - 5, y - 5, cw + 10, ch + 10, 22, red.r, red.g, red.b, 230 * k)

	local cx = x + math.floor(cw * 0.5)
	local ty = y + bar + 18
	local titleFont, titleLines, titleH = FitName(CFG.confirmTitle, cw - 48)

	for i, line in ipairs(titleLines) do
		DrawSpaced(line, titleFont, cx, ty + (i - 0.5) * titleH, red.r, red.g, red.b, 255 * k, C, 1, true)
	end

	ty = ty + #titleLines * titleH + 8

	if (self.info) then
		draw.SimpleText(Ellipsize(self.info.name, "ixLoadMid", cw - 64), "ixLoadMid", cx, ty, Color(255, 255, 255, 240 * k), C, TOP)
	end

	ty = ty + FontHeight("ixLoadMid") + 10

	local lineH = math.floor(FontHeight("ixLoadBody") * 1.25)

	for i, line in ipairs(self.confirmLines or {}) do
		draw.SimpleText(line, "ixLoadBody", cx, ty + (i - 1) * lineH, Color(255, 255, 255, 170 * k), C, TOP)
	end
end

vgui.Register("ixCharLoadScreen", SCREEN, "EditablePanel")

--[[
	ПАНЕЛЬ ЗАГРУЗКИ ПЕРСОНАЖА (ixCharMenuLoad)
	Оболочка вокруг экрана выше: связывает его с меню cl_character, сетью Helix и списком персонажей.
]]
DEFINE_BASECLASS("ixCharMenuPanel")
local PANEL = {}

AccessorFunc(PANEL, "animationTime", "AnimationTime", FORCE_NUMBER)

function PANEL:Init()
	local parent = self:GetParent()

	self.animationTime = 1

	-- служебная подпанель (нужна базовому классу); весь интерфейс лежит поверх неё и растянут на весь экран
	self.panel = self:AddSubpanel("main")
	self.panel:SetTitle(nil)
	self.panel:SetMouseInputEnabled(false)

	self.screen = self:Add("ixCharLoadScreen")
	self.screen:SetPos(0, 0)
	self.screen:SetSize(parent:GetWide(), parent:GetTall())
	self.screen:InvalidateLayout(true)

	self.screen.OnSelect = function(this, character)
		self.character = character
	end

	self.screen.OnBack = function()
		self:SlideDown()
		parent.mainPanel:Undim()
	end

	-- свободный открытый слот ведёт на создание персонажа
	self.screen.OnCreate = function()
		if (#ix.characters >= self:GetUnlockedSlots()) then
			parent:ShowNotice(3, L("maxCharacters"))

			return
		end

		self:SlideDown()

		parent.newCharacterPanel:SetActiveSubpanel("faction", 0)
		parent.newCharacterPanel:SlideUp()
	end

	self.screen.OnEnter = function(this, character)
		self.character = character

		self:SlideDown(self.animationTime, function()
			net.Start("ixCharacterChoose")
				net.WriteUInt(character:GetID(), 32)
			net.SendToServer()
		end, true)
	end

	self.screen.OnDelete = function(this, character)
		local id = character:GetID()

		parent:ShowNotice(1, L("deleteComplete", character:GetName()))
		self:Populate(id)

		net.Start("ixCharacterDelete")
			net.WriteUInt(id, 32)
		net.SendToServer()
	end

	self:SetActiveSubpanel("main", 0)
	self.screen:MoveToFront()

	-- главное меню (cl_character) на время выбора персонажа прячется; Undim возвращает его
	local main = parent.mainPanel

	if (IsValid(main) and !main.ixLoadHooked) then
		local baseUndim = main.OnUndim

		main.ixLoadHooked = true
		main.OnUndim = function(this, ...)
			this:SetVisible(true)
			parent.ixHideHud = false

			if (baseUndim) then
				return baseUndim(this, ...)
			end
		end
	end
end

-- сколько слотов открыто: хук слота, иначе CFG.unlockedSlots
function PANEL:GetUnlockedSlots()
	local count = hook.Run(CFG.slotHook, LocalPlayer())

	if (!isnumber(count)) then
		count = CFG.unlockedSlots
	end

	return math.max(math.floor(count), 0)
end

function PANEL:OnCharacterDeleted(character)
	if (self.bActive and #ix.characters == 0) then
		self:SlideDown()
	end
end

-- ignoreID — персонаж, который только что удалили (с сервера список ещё не обновился)
function PANEL:Populate(ignoreID)
	local list = {}

	for i = 1, #ix.characters do
		local character = ix.char.loaded[ix.characters[i]]

		if (character and character:GetID() != ignoreID) then
			list[#list + 1] = character
		end
	end

	local total = math.max(CFG.slots, #list)
	local unlocked = self:GetUnlockedSlots()
	local slots = {}

	for i = 1, total do
		local character = list[i]

		slots[i] = {character = character, locked = (!character and i > unlocked)}
	end

	self.screen:SetSlots(slots)
	self.character = self.screen:GetSelectedCharacter()
end

function PANEL:OnSlideUp()
	local menu = self:GetParent()

	self.bActive = true

	-- HUD из cl_character на время работы меню прячется (см. HookMenuDraw в cl_charcreate)
	if (IsValid(menu)) then
		menu.ixHideHud = CFG.hideMenuHud

		if (IsValid(menu.mainPanel)) then
			menu.mainPanel:SetVisible(false)
		end
	end

	self.screen:Reset()
	self:Populate()
	self.screen:MoveToFront()
end

function PANEL:OnSlideDown()
	local menu = self:GetParent()

	self.bActive = false

	if (IsValid(menu)) then
		menu.ixHideHud = false
	end
end

-- фон рисует сам экран: так сквозь него видна сцена из cl_character
function PANEL:Paint(width, height)
	BaseClass.Paint(self, width, height)
end

vgui.Register("ixCharMenuLoad", PANEL, "ixCharMenuPanel")