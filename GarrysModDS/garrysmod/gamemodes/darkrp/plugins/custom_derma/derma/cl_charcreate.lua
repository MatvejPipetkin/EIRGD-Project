--[[
	cl_charcreate.lua  —  создание персонажа (Helix), версия «Карточки фракций»

	Что внутри:
	  • первый этап — ряд карточек фракций: у каждой своя картинка с параллаксом (от курсора),
	    слои с разной глубиной (картинка, декор, текст, частицы), наведённая карточка расширяется,
	    раскрывает описание, выбранная заполняет экран
	  • показываются ВСЕ фракции сервера; если у игрока нет вайтлиста — карточка закрыта замком
	  • следующие этапы (описание, навыки) — тот же стиль: на фоне размытая картинка выбранной фракции
	  • кнопки — в стиле cl_character; вся логика Helix (payload, переменные персонажа, net) сохранена

	КАК ДОБАВИТЬ КАРТИНКУ ФРАКЦИИ
	  1. Положите файл в materials/factions/<uniqueID фракции>.png (например materials/factions/fvur.png)
	     либо укажите свой путь в CFG.cards[...].image (путь от папки materials/).
	  2. На сервере добавьте resource.AddFile("materials/factions/fvur.png").
	  Нет картинки — рисуется красивая запасная заставка в цвете фракции (кольца, линии, логотип).
	  Рекомендуемый размер картинки: вертикальный, примерно 800x1200 (подойдёт и любая другая — она «обрезается по карточке»).
]]

local padding = ScreenScale(32)
local glowMat = Material("sprites/light_glow02_add")

local CFG = {
	hideMenuHud = true, -- прятать HUD из cl_character на время создания персонажа
	hideMenuAtmosphere = false, -- прятать и атмосферу (развёртку, зерно, виньетку)
	fallbackModel = "models/player/kleiner.mdl", -- модель превью, если у фракции её нет

	-- ===== КАРТОЧКИ =====
	showLocked = true, -- показывать фракции, на которые у игрока нет вайтлиста (закрытыми)
	hiddenFactions = {}, -- фракции, которые не показывать совсем: {"FACTION_STAFF", "citizen"} (константа или uniqueID)
	cardTop = 0.19, -- верх карточек (доля высоты экрана)
	cardHeight = 0.66, -- высота карточек (доля высоты экрана)
	cardMaxWidth = 0.235, -- максимальная ширина одной карточки (доля ширины экрана)
	cardGap = 0.009, -- промежуток между карточками (доля ширины экрана)
	hoverGrow = 1.5, -- во сколько раз «весит» наведённая карточка (1 = не расширяется)
	imageDir = "factions/", -- папка картинок по умолчанию (в materials/); файл = <uniqueID>.png
	pickDelay = 0.9, -- пауза после выбора перед переходом дальше (сек.)

	-- ===== ПАРАЛЛАКС И ЭФФЕКТЫ =====
	parallax = true,
	parallaxPower = 1, -- сила смещения картинок и слоёв (0.5 слабее, 2 сильнее)
	imageOverscan = 1.1, -- насколько картинка крупнее карточки (запас для смещения)
	particles = 46, -- плывущие частицы на фоне (0 = выкл)
	gridAlpha = 1, -- прозрачность сетки (0 = без сетки)
	scanlines = false, -- мелкие строки развёртки на карточках
	pageBackdrop = true, -- картинка фракции на фоне этапов описания/навыков
	cardDim = 40, -- затемнение неактивной карточки (0 = картинка всегда яркая)
	cardLockedDim = 80, -- дополнительное затемнение закрытой карточки
	cardShade = 205, -- плотность тёмного градиента под текстом внизу карточки (0..255)
	pageBackdropDim = 205, -- затемнение этой картинки (0..255, больше = темнее)

	-- ===== ТЕКСТЫ =====
	heading = "ВЫБЕРИТЕ ФРАКЦИЮ",
	subHeading = "НАВЕДИТЕ КУРСОР НА КАРТОЧКУ И НАЖМИТЕ, ЧТОБЫ ПОДТВЕРДИТЬ ВЫБОР",
	chooseText = "ВЫБРАТЬ ФРАКЦИЮ",
	lockedText = "НЕТ ВАЙТЛИСТА",
	previewText = "ПРЕДПРОСМОТР",
	sideLabel = "ФРАКЦИЯ",
	pageTitles = {description = "ЛИЧНОЕ ДЕЛО", attributes = "НАВЫКИ"},
	defaultColor = Color(255, 156, 38),

	--[[
		ОПИСАНИЕ КАРТОЧЕК. Ключ — имя глобальной константы фракции (FACTION_...).
		Все поля необязательные: чего нет — берётся у самой фракции (название, цвет, описание).
			name    — название на карточке
			tag     — маленькая надпись над названием
			slogan  — короткий девиз (виден всегда)
			desc    — описание (раскрывается при наведении)
			image   — картинка от materials/ (по умолчанию factions/<uniqueID>.png)
			logo    — логотип от materials/ (рисуется на запасной заставке и в углу этапов)
			color   — цвет фракции
			model   — модель превью, если у фракции её нет
		Если константа у вас называется иначе — поправьте ключ.
	]]
	cards = {
		FACTION_CITIZEN = {
			name = "ГРАЖДАНЕ",
			tag = "ГРАЖДАНСКИЕ ЛИЦА",
			slogan = "ТИХО ЖИВИ — ДОЛГО ЖИВИ.",
			desc = "Обычные жители Сити 17: работа, паёк и комендантский час. Не привлекайте внимания Альянса.",
			image = "factions/citizen.png"
		},
		FACTION_CWU = {
			name = "ГСР",
			tag = "ГРАЖДАНСКИЙ СОЮЗ РАБОЧИХ",
			slogan = "ТРУД — ОСНОВА ПОРЯДКА.",
			desc = "Рабочие города: заводы, склады, ремонт и обслуживание. Лучший паёк — за лучшую работу.",
			image = "factions/cwu.png"
		},
		FACTION_BEGLEC = {
			name = "БЕГЛЕЦЫ",
			tag = "ВНЕ СИСТЕМЫ",
			slogan = "ОНИ ИЩУТ ТЕБЯ. НЕ ДАЙ СЕБЯ НАЙТИ.",
			desc = "Те, кто сбежал из-под надзора Альянса и прячется в тоннелях и заброшенных кварталах.",
			image = "factions/beglec.png"
		},
		FACTION_REBELS = {
			name = "СОПРОТИВЛЕНИЕ",
			tag = "ПОДПОЛЬЕ",
			slogan = "СВОБОДА НЕ ДАЁТСЯ — ЕЁ ВЫРЫВАЮТ.",
			desc = "Подпольная борьба против Альянса: диверсии, разведка и помощь тем, кто не сдался.",
			image = "factions/rebels.png"
		},
		FACTION_MPF = {
			name = "MPF",
			tag = "ГРАЖДАНСКАЯ ОБОРОНА",
			slogan = "СОХРАНЯЙТЕ СПОКОЙСТВИЕ И СЛЕДУЙТЕ УКАЗАНИЯМ.",
			desc = "Городская полиция Альянса: патрули, проверки документов и поддержание порядка.",
			image = "factions/mpf.png"
		},
		-- в вашем sh_sd.lua константа называется FACTION_OPG
		FACTION_OPG = {
			name = "SD",
			tag = "ГРАЖДАНСКАЯ ОБОРОНА",
			slogan = "ПОРЯДОК ЛЮБОЙ ЦЕНОЙ.",
			desc = "Подразделение Гражданской Обороны, обеспечивающее безопасность важных объектов и операций Альянса.",
			image = "factions/sd.png"
		},
		FACTION_OTA = {
			name = "OTA",
			tag = "СВЕРХЧЕЛОВЕЧЕСКИЙ ОТДЕЛ ПАТРУЛЯ",
			slogan = "ВЫСШАЯ ФОРМА ПОДЧИНЕНИЯ.",
			desc = "Элитные солдаты Альянса. Вызываются там, где обычной полиции уже недостаточно.",
			image = "factions/ota.png"
		},
		FACTION_CMB_CMD = {
			name = "КОМАНДОВАНИЕ",
			tag = "АЛЬЯНС",
			slogan = "ПРИКАЗЫ НЕ ОБСУЖДАЮТСЯ.",
			desc = "Руководство сил Альянса в городе: планирование операций и управление подразделениями.",
			image = "factions/cmb_cmd.png"
		},
		FACTION_DARK_KNIGHTS = {
			name = "ТЁМНЫЙ ОТРЯД",
			tag = "ОСОБОЕ ПОДРАЗДЕЛЕНИЕ",
			slogan = "ИХ НЕ ВИДНО — ПОКА НЕ СТАНЕТ ПОЗДНО.",
			desc = "Закрытое подразделение, о котором не говорят вслух.",
			image = "factions/dark_knights.png",
			color = Color(150, 150, 140) -- в sh_dark_knights.lua цвет почти чёрный, на карточке он не виден
		},

		-- если на сервере есть эти фракции, они тоже получат карточки
		FACTION_FVUR = {
			name = "ФВУР",
			tag = "УЗИРСКАЯ РЕСПУБЛИКА",
			slogan = "СМЕРТЬ ВРАГАМ УЗИРСКОЙ РЕСПУБЛИКИ!",
			desc = "Свобода — это ваш девиз.",
			image = "factions/fvur.png",
			logo = "fvur_logo.png",
			color = Color(70, 140, 235),
			model = "models/player/leet.mdl"
		},
		FACTION_EIR = {
			name = "ЕИР",
			tag = "ЕДИНАЯ РЕСПУБЛИКА",
			slogan = "ВОЙНА — МИР, СВОБОДА — РАБСТВО.",
			desc = "Зачем свобода, если есть порядок?",
			image = "factions/eir.png",
			logo = "eir_logo.png",
			color = Color(232, 68, 68),
			model = "models/player/gasmask.mdl"
		}
	},

	-- ===== ЗВУК =====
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

local function CreateFonts()
	local h = ScrH()

	local function F(name, size, weight)
		surface.CreateFont(name, {font = "Roboto", size = math.max(math.floor(h * size), 8), weight = weight, extended = true, antialias = true})
	end

	F("ixFCHead", 0.046, 300)
	F("ixFCIndex", 0.085, 200)
	F("ixFCName1", 0.042, 700)
	F("ixFCName2", 0.034, 700)
	F("ixFCName3", 0.027, 700)
	F("ixFCName4", 0.021, 700)
	F("ixFCName5", 0.0165, 700)
	F("ixFCTitle", 0.036, 300)
	F("ixFCStep", 0.0128, 600)
	F("ixFCLabel", 0.0135, 600)
	F("ixFCWater", 0.24, 800)
	F("ixFCSlogan", 0.0155, 600)
	F("ixFCBody", 0.0155, 400)
	F("ixFCTag", 0.0125, 600)
	F("ixFCCta", 0.0148, 600)
	F("ixFCSmall", 0.0165, 500)
end

CreateFonts()

local C = TEXT_ALIGN_CENTER
local charCache = {}

local function EaseOutCubic(x)
	return 1 - (1 - x) ^ 3
end

local function EaseOutExpo(x)
	return x >= 1 and 1 or 1 - 2 ^ (-10 * x)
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

-- на время создания персонажа гасит (плавно) часть рисования меню cl_character: метод оборачивается на самом меню,
-- сам cl_character не меняется. Флаг menu.ixHideHud выставляет панель создания.
local function HookMenuDraw(menu, method, enabled)
	local base = menu[method]

	if (not base or menu["ixHooked_" .. method]) then
		return
	end

	menu["ixHooked_" .. method] = true

	local keepKey = "ixKeep_" .. method

	menu[keepKey] = 1

	menu[method] = function(this, w, h)
		local target = (enabled() and this.ixHideHud) and 0 or 1

		this[keepKey] = Lerp(math.min(RealFrameTime() * 8, 1), this[keepKey], target)

		if (this[keepKey] < 0.01) then
			return
		end

		local old = surface.GetAlphaMultiplier()

		surface.SetAlphaMultiplier(old * this[keepKey])
			base(this, w, h)
		surface.SetAlphaMultiplier(old)
	end
end

-- градиент из полос (без текстур): a0 — прозрачность в начале, a1 — в конце
local function GradV(x, y, w, h, r, g, b, a0, a1, steps)
	steps = steps or 20

	draw.NoTexture()

	for i = 0, steps - 1 do
		local y0 = math.floor(y + h * i / steps)
		local y1 = math.floor(y + h * (i + 1) / steps)

		surface.SetDrawColor(r, g, b, Lerp((i + 0.5) / steps, a0, a1))
		surface.DrawRect(x, y0, w, y1 - y0 + 1)
	end
end

local function GradH(x, y, w, h, r, g, b, a0, a1, steps)
	steps = steps or 20

	draw.NoTexture()

	for i = 0, steps - 1 do
		local x0 = math.floor(x + w * i / steps)
		local x1 = math.floor(x + w * (i + 1) / steps)

		surface.SetDrawColor(r, g, b, Lerp((i + 0.5) / steps, a0, a1))
		surface.DrawRect(x0, y, x1 - x0 + 1, h)
	end
end

-- перенос по словам
local function WrapText(text, font, maxW)
	local lines, cur = {}, ""

	surface.SetFont(font)

	for word in string.gmatch(text, "%S+") do
		local try = (cur == "") and word or (cur .. " " .. word)

		if (cur ~= "" and surface.GetTextSize(try) > maxW) then
			lines[#lines + 1] = cur
			cur = word
		else
			cur = try
		end
	end

	if (cur ~= "") then
		lines[#lines + 1] = cur
	end

	return lines
end

-- самый крупный шрифт, в который название влезает целиком (не более 2 строк, ни одно слово не шире карточки)
local NAME_FONTS = {"ixFCName1", "ixFCName2", "ixFCName3", "ixFCName4", "ixFCName5"}

local function FitName(text, maxW)
	local font, lines

	for _, f in ipairs(NAME_FONTS) do
		font = f
		lines = WrapText(text, f, maxW)

		surface.SetFont(f)

		local ok = #lines <= 2

		for _, line in ipairs(lines) do
			if (surface.GetTextSize(line) > maxW) then
				ok = false

				break
			end
		end

		if (ok) then
			break
		end
	end

	surface.SetFont(font)

	return font, lines, select(2, surface.GetTextSize("A"))
end

local function CharW(font, ch)
	local c = charCache[font]

	if (not c) then
		c = {}
		charCache[font] = c
	end

	local w = c[ch]

	if (not w) then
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

-- возвращает x начала текста и его ширину
local function DrawSpaced(text, font, x, y, r, g, b, a, alignX, spacing, shadow)
	if (a <= 1 or text == "") then
		return x, 0
	end

	spacing = spacing or 0

	local width = SpacedWidth(text, font, spacing)

	surface.SetFont(font)

	local _, th = surface.GetTextSize("A")

	if (alignX == TEXT_ALIGN_CENTER) then
		x = x - width * 0.5
	elseif (alignX == TEXT_ALIGN_RIGHT) then
		x = x - width
	end

	x = math.floor(x)

	local ty = math.floor(y - th * 0.5)
	local cx = x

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

	return x, width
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

-- логотип стороны: материал ищется один раз; если файла нет, логотип не рисуется
local function GetLogo(side)
	if (side.logoMat == nil) then
		side.logoMat = false

		if (side.logo and side.logo ~= "") then
			local mat = Material(side.logo, "smooth mips")

			if (mat and not mat:IsError()) then
				side.logoMat = mat
			end
		end
	end

	return side.logoMat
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

	-- целочисленные координаты и анизотропная фильтрация: картинка без размытия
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

	if (not CFG.sounds or not def) then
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

-- кнопка в стиле меню из cl_character; getAccent возвращает текущий акцентный цвет
local function StyleButton(button, getAccent)
	button.hoverFrac = 0
	button.pressFrac = 0

	local basePressed = button.OnMousePressed

	button.OnCursorEntered = function(this)
		this.shineStart = RealTime()

		if (not this:GetDisabled()) then
			PlayUI("hover", math.Rand(0.96, 1.06))
		end
	end

	button.OnCursorExited = function() end

	button.OnMousePressed = function(this, code)
		if (code == MOUSE_LEFT) then
			if (this:GetDisabled()) then
				PlayUI("deny")
			else
				PlayUI("click")
				this.pressFrac = 1
			end
		end

		if (basePressed) then
			return basePressed(this, code)
		end
	end

	button.Paint = function(this, w, h)
		local disabled = this:GetDisabled()
		local target = (not disabled and this:IsHovered()) and 1 or 0
		local accent = getAccent()
		local k = disabled and 0.3 or 1
		local now = RealTime()
		local dt = RealFrameTime()

		this.hoverFrac = Lerp(math.min(dt * 14, 1), this.hoverFrac, target)
		this.pressFrac = Lerp(math.min(dt * 7, 1), this.pressFrac, 0)

		local f = this.hoverFrac
		local ef = EaseOutCubic(f)
		local pf = this.pressFrac
		local y, bh = 3, h - 6

		draw.NoTexture()

		surface.SetDrawColor(accent.r, accent.g, accent.b, (16 + 34 * f) * k)
		surface.DrawRect(0, y, w, bh)

		-- заливка, выезжающая слева при наведении
		if (ef > 0.01) then
			surface.SetDrawColor(accent.r, accent.g, accent.b, 40 * ef * k)
			surface.DrawRect(0, y, math.floor(w * ef), bh)
		end

		-- одиночный блик
		if (f > 0.05 and not disabled) then
			local st = (now - (this.shineStart or now)) * 1.7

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

		surface.SetDrawColor(accent.r, accent.g, accent.b, (104 + 8 * breathe + 108 * f) * k)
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

		local text = this:GetText()
		local font = this:GetFont()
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
end

--[[
	ДАННЫЕ КАРТОЧЕК: описание из CFG.cards + запасные значения у самой фракции
]]
local cardCache = {}

local function FactionConstName(index)
	for const in pairs(CFG.cards) do
		if (_G[const] == index) then
			return const
		end
	end
end

local function LoadMaterial(path)
	if (path and path ~= "") then
		local mat = Material(path, "smooth mips")

		if (mat and not mat:IsError()) then
			return mat
		end
	end

	return false
end

local function IsHiddenFaction(faction)
	for _, key in ipairs(CFG.hiddenFactions) do
		if (key == faction.uniqueID or (isstring(key) and _G[key] == faction.index)) then
			return true
		end
	end

	return false
end

local function ResolveCard(faction, order)
	local cached = cardCache[faction.index]

	if (cached) then
		return cached
	end

	local const = FactionConstName(faction.index)
	local cfg = const and CFG.cards[const] or {}
	local fc = cfg.color or faction.color or CFG.defaultColor
	local desc = cfg.desc

	if (not desc and faction.description) then
		desc = L(faction.description)
	end

	local card = {
		name = Upper(cfg.name or L(faction.name)),
		tag = cfg.tag or string.format("ФРАКЦИЯ %02d", order),
		slogan = cfg.slogan or "",
		desc = desc or "",
		model = cfg.model,
		logo = cfg.logo,
		color = Color(fc.r, fc.g, fc.b),
		image = LoadMaterial(cfg.image or (CFG.imageDir .. tostring(faction.uniqueID) .. ".png"))
	}

	cardCache[faction.index] = card

	return card
end

-- замок для закрытых карточек
local function DrawLock(cx, cy, s, r, g, b, a)
	local bx, by, bw, bh = math.floor(cx - s * 0.5), math.floor(cy), math.floor(s), math.floor(s * 0.78)

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, a * 0.18)
	surface.DrawRect(bx, by, bw, bh)
	surface.SetDrawColor(r, g, b, a)
	surface.DrawOutlinedRect(bx, by, bw, bh, 2)

	SmoothArc(cx, by, s * 0.32, 180, 360, 3, 22, r, g, b, a)
	SmoothLine(cx - s * 0.32, by, cx - s * 0.32, by + s * 0.16, 3, r, g, b, a)
	SmoothLine(cx + s * 0.32, by, cx + s * 0.32, by + s * 0.16, 3, r, g, b, a)

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, a)
	surface.DrawRect(math.floor(cx - 2), math.floor(by + bh * 0.34), 4, math.floor(bh * 0.3))
end

--[[
	ЭКРАН ВЫБОРА ФРАКЦИИ: ряд карточек с параллаксом
	События (задаются снаружи): OnHover(entry|nil), OnSelect(entry), OnProceed(entry)
]]
local SEL = {}

function SEL:Init()
	self.cards = {}
	self.shownAt = RealTime()
	self.mx, self.my = 0, 0
	self.hoverIdx = 0
	self.pick = 0
	self.pickStart = 0
	self.proceeded = false
	self.closing = false
	self.availableCount = 0
	self.accent = Color(CFG.defaultColor.r, CFG.defaultColor.g, CFG.defaultColor.b)
	self.particles = {}

	for i = 1, CFG.particles do
		self.particles[i] = {
			x = math.random(), y = math.random(), d = 0.3 + math.random() * 0.9,
			s = math.random(3, 7), sp = 0.004 + math.random() * 0.012, ph = math.random() * 6.28
		}
	end

	self:SetMouseInputEnabled(true)
end

function SEL:SetEntries(entries)
	self.cards = {}
	self.availableCount = 0

	for i, entry in ipairs(entries) do
		self.cards[i] = {entry = entry, hover = 0, weight = 1, lx = 0, ly = 0, hoverStart = 0, shine = -10, x = 0, y = 0, w = 0, h = 0}

		if (entry.available) then
			self.availableCount = self.availableCount + 1
		end
	end

	self.hoverIdx = 0
	self:InvalidateLayout()
end

function SEL:Reset()
	self.shownAt = RealTime()
	self.pick = 0
	self.proceeded = false
	self.closing = false
	self.hoverIdx = 0

	for _, c in ipairs(self.cards) do
		c.hover, c.weight, c.lx, c.ly = 0, 1, 0, 0
	end

	self:LayoutCards(self:GetSize())
end

function SEL:FadeOut()
	self.closing = true
	self.closeStart = RealTime()
end

function SEL:IsBusy()
	return self.pick ~= 0
end

-- раскладка: ширина карточек «гибкая» — наведённая расширяется, остальные сжимаются, общая ширина постоянна
function SEL:LayoutCards(w, h)
	local n = #self.cards

	if (n == 0) then
		return
	end

	local gap = math.floor(w * CFG.cardGap)
	local base = math.min((w * 0.88 - gap * (n - 1)) / n, w * CFG.cardMaxWidth)
	local total = base * n + gap * (n - 1)
	local usable = total - gap * (n - 1)
	local sum = 0

	for _, c in ipairs(self.cards) do
		sum = sum + c.weight
	end

	local x = (w - total) * 0.5
	local top, ch = h * CFG.cardTop, h * CFG.cardHeight

	for _, c in ipairs(self.cards) do
		local cw = usable * c.weight / sum

		c.x, c.y, c.w, c.h = x, top, cw, ch
		x = x + cw + gap
	end
end

function SEL:PerformLayout(w, h)
	self:LayoutCards(w, h)
end

function SEL:Think()
	local dt = RealFrameTime()
	local k = math.min(dt * 6, 1)
	local w, h = self:GetSize()
	local cx, cy = self:CursorPos()
	local now = RealTime()

	if (self.closing and now - self.closeStart >= 0.4) then
		self.closing = false
		self:SetVisible(false)

		return
	end

	-- параллакс от курсора (-1..1), сглаженный
	local tx, ty = 0, 0

	if (CFG.parallax and self:IsHovered()) then
		tx = math.Clamp((cx - w * 0.5) / (w * 0.5), -1, 1)
		ty = math.Clamp((cy - h * 0.5) / (h * 0.5), -1, 1)
	end

	self.mx = Lerp(math.min(dt * 3.5, 1), self.mx, tx)
	self.my = Lerp(math.min(dt * 3.5, 1), self.my, ty)

	-- под курсором
	local hi = 0

	if (self.pick == 0 and not self.closing and self:IsHovered()) then
		for i, c in ipairs(self.cards) do
			if (cx >= c.x and cx <= c.x + c.w and cy >= c.y and cy <= c.y + c.h) then
				hi = i

				break
			end
		end
	end

	if (hi ~= self.hoverIdx) then
		self.hoverIdx = hi

		if (hi ~= 0) then
			local c = self.cards[hi]

			c.hoverStart = now
			c.shine = now

			PlayUI("hover", c.entry.available and math.Rand(0.96, 1.06) or 0.8)
		end

		if (self.OnHover) then
			self.OnHover(self, hi ~= 0 and self.cards[hi].entry or nil)
		end
	end

	for i, c in ipairs(self.cards) do
		local target = ((i == self.hoverIdx) or (i == self.pick)) and 1 or 0
		local wt = 1

		if (self.pick ~= 0) then
			wt = (i == self.pick) and 9 or 0.02
		elseif (i == self.hoverIdx) then
			local grow = math.max(CFG.hoverGrow, #self.cards * 0.28)

			wt = c.entry.available and grow or (1 + (grow - 1) * 0.3)
		end

		local lx, ly = 0, 0

		if (i == self.hoverIdx) then
			lx = math.Clamp((cx - (c.x + c.w * 0.5)) / math.max(c.w * 0.5, 1), -1, 1)
			ly = math.Clamp((cy - (c.y + c.h * 0.5)) / math.max(c.h * 0.5, 1), -1, 1)
		end

		c.hover = Lerp(math.min(dt * 9, 1), c.hover, target)
		c.weight = Lerp(math.min(dt * 6, 1), c.weight, wt)
		c.lx = Lerp(k, c.lx, lx)
		c.ly = Lerp(k, c.ly, ly)
	end

	-- акцентный цвет экрана плавно тянется к наведённой/выбранной карточке
	local ci = self.pick ~= 0 and self.pick or self.hoverIdx
	local target = ci ~= 0 and self.cards[ci].entry.card.color or CFG.defaultColor
	local ka = math.min(dt * 5, 1)

	self.accent.r = Lerp(ka, self.accent.r, target.r)
	self.accent.g = Lerp(ka, self.accent.g, target.g)
	self.accent.b = Lerp(ka, self.accent.b, target.b)

	self:LayoutCards(w, h)

	-- переход дальше после выбора
	if (self.pick ~= 0 and not self.proceeded and now - self.pickStart >= CFG.pickDelay) then
		self.proceeded = true

		PlayUI("confirm")

		if (self.OnProceed) then
			self.OnProceed(self, self.cards[self.pick].entry)
		end
	end
end

function SEL:OnMousePressed(code)
	if (code ~= MOUSE_LEFT or self.pick ~= 0 or self.closing or self.hoverIdx == 0) then
		return
	end

	local c = self.cards[self.hoverIdx]

	if (not c.entry.available) then
		PlayUI("deny")
		c.shake = RealTime()

		return
	end

	self.pick = self.hoverIdx
	self.pickStart = RealTime()

	PlayUI("click")
	PlayUI("boom")

	if (self.OnSelect) then
		self.OnSelect(self, c.entry)
	end
end

--[[
	ОТРИСОВКА
]]
function SEL:PaintBackground(w, h, now)
	local ac = self.accent

	surface.SetDrawColor(4, 6, 10, 255)
	surface.DrawRect(0, 0, w, h)

	-- туман цвета фракции за наведённой карточкой
	local fx = w * 0.5
	local ci = self.pick ~= 0 and self.pick or self.hoverIdx
	local hc = self.cards[ci]

	if (hc) then
		fx = hc.x + hc.w * 0.5
	end

	self.glowX = Lerp(math.min(RealFrameTime() * 4, 1), self.glowX or fx, fx)

	local gs = h * 1.8
	local pp = CFG.parallaxPower

	surface.SetMaterial(glowMat)
	surface.SetDrawColor(ac.r, ac.g, ac.b, 30 + 10 * math.sin(now * 1.2))
	surface.DrawTexturedRect(self.glowX - gs * 0.5 - self.mx * 50 * pp, h * 0.52 - gs * 0.5 - self.my * 26 * pp, gs, gs)
	draw.NoTexture()

	-- сетка (дальний слой, смещается слабо)
	if (CFG.gridAlpha > 0) then
		local step = math.max(math.floor(h / 12), 48)
		local ox = math.floor(-self.mx * step * 0.4 * pp) % step
		local oy = math.floor(-self.my * step * 0.3 * pp) % step

		for gx = ox - step, w, step do
			local major = (math.floor((gx - ox) / step + 0.5) % 4) == 0

			surface.SetDrawColor(ac.r, ac.g, ac.b, (major and 7 or 3) * CFG.gridAlpha)
			surface.DrawRect(gx, 0, 1, h)
		end

		for gy = oy - step, h, step do
			local major = (math.floor((gy - oy) / step + 0.5) % 4) == 0

			surface.SetDrawColor(ac.r, ac.g, ac.b, (major and 7 or 3) * CFG.gridAlpha)
			surface.DrawRect(0, gy, w, 1)
		end
	end

	-- огромные кольца позади карточек (средний слой)
	local rx, ry = w * 0.5 - self.mx * 70 * pp, h * 0.52 - self.my * 36 * pp

	SmoothArc(rx, ry, h * 0.62, 0, 360, 1.5, 120, ac.r, ac.g, ac.b, 26)
	SmoothArc(rx, ry, h * 0.78, 0, 360, 1, 140, 255, 255, 255, 10)

	for k = 0, 2 do
		local s = now * 8 + k * 120

		SmoothArc(rx, ry, h * 0.62, s, s + 18, 3, 8, ac.r, ac.g, ac.b, 90)
	end

	-- частицы (ближний слой — смещаются сильнее всего)
	surface.SetMaterial(glowMat)

	for _, p in ipairs(self.particles) do
		local py = (p.y - now * p.sp) % 1
		local px = p.x + math.sin(now * 0.3 + p.ph) * 0.02
		local sx = px * w - self.mx * 46 * p.d * pp
		local sy = py * h - self.my * 26 * p.d * pp
		local size = p.s * 2.6 * p.d
		local a = (28 + 70 * p.d) * (0.5 + 0.5 * math.sin(now * 1.3 + p.ph))

		surface.SetDrawColor(ac.r, ac.g, ac.b, a)
		surface.DrawTexturedRect(sx - size * 0.5, sy - size * 0.5, size, size)
	end

	draw.NoTexture()
end

function SEL:PaintHeading(w, h, now, since)
	local ac = self.accent
	local a = EaseOutCubic(math.Clamp(since / 0.8, 0, 1))
	local hy = math.floor(h * 0.075)
	local cx = math.floor(w * 0.5 - self.mx * 8 * CFG.parallaxPower)
	local fw = SpacedWidth(CFG.heading, "ixFCHead", 14)

	DrawSpaced(TypeText(CFG.heading, since / 0.9), "ixFCHead", cx - fw * 0.5, hy, 255, 255, 255, 240 * a, TEXT_ALIGN_LEFT, 14, true)

	local lw = math.floor(w * 0.2 * EaseOutCubic(math.Clamp((since - 0.2) / 0.9, 0, 1)))
	local ly = hy + math.floor(h * 0.042)

	draw.NoTexture()
	surface.SetDrawColor(ac.r, ac.g, ac.b, 220 * a)
	surface.DrawRect(math.floor(cx - lw * 0.5), ly, lw, 2)

	-- бегущий блик по линии
	local sp = (now * 0.35) % 1

	surface.SetDrawColor(255, 255, 255, 200 * a)
	surface.DrawRect(math.floor(cx - lw * 0.5 + lw * sp - 12), ly, 24, 2)

	local sw = SpacedWidth(CFG.subHeading, "ixFCSmall", 4)

	DrawSpaced(TypeText(CFG.subHeading, (since - 0.4) / 1.3), "ixFCSmall", cx - sw * 0.5, ly + math.floor(h * 0.03), 255, 255, 255, 140 * a, TEXT_ALIGN_LEFT, 4)

	-- счётчик слотов внизу
	local fa = EaseOutCubic(math.Clamp((since - 0.9) / 0.6, 0, 1))
	local text = string.format("ДОСТУПНО ФРАКЦИЙ: %d / %d", self.availableCount, #self.cards)

	DrawSpaced(text, "ixFCSmall", cx, math.floor(h * 0.925), 255, 255, 255, 120 * fa, TEXT_ALIGN_CENTER, 5)
	surface.SetDrawColor(ac.r, ac.g, ac.b, 120 * fa)
	surface.DrawRect(math.floor(cx - w * 0.04), math.floor(h * 0.925) + 16, math.floor(w * 0.08), 1)
end

-- запасная заставка, если картинки фракции нет
function SEL:DrawFallbackArt(c, x, y, cw, ch, hv, now, px, py)
	local card = c.entry.card
	local col = card.color
	local r, g, b = col.r, col.g, col.b

	draw.NoTexture()
	surface.SetDrawColor(5 + r * 0.07, 6 + g * 0.07, 9 + b * 0.07, 255)
	surface.DrawRect(x, y, cw, ch)
	GradV(x, y, cw, ch * 0.75, r, g, b, 80 + 30 * hv, 0, 24)

	-- диагональные линии (средний слой)
	local step = 46
	local off = math.floor(-px * 26) % step

	for k = -8, math.ceil((cw + ch) / step) do
		local lx = x + k * step + off

		SmoothLine(lx, y + ch, lx + ch * 0.6, y, 1, r, g, b, 14 + 14 * hv)
	end

	-- кольца и вращающиеся дуги (ближе — смещаются сильнее)
	local cx = x + cw * 0.5 - px * cw * 0.1
	local cy = y + ch * 0.38 - py * ch * 0.05
	local R = math.min(cw, ch) * 0.3

	SmoothArc(cx, cy, R, 0, 360, 2, 72, r, g, b, 120 + 80 * hv)
	SmoothArc(cx, cy, R * 0.72, 0, 360, 1, 60, 255, 255, 255, 40)

	for k = 0, 3 do
		local s = now * (28 + 14 * hv) + k * 90

		SmoothArc(cx, cy, R * 1.14, s, s + 26, 3, 10, 255, 255, 255, 130)
		SmoothArc(cx, cy, R * 0.86, -s, -s + 16, 2, 8, r, g, b, 150)
	end

	-- свечение и логотип (самый ближний слой)
	surface.SetMaterial(glowMat)
	surface.SetDrawColor(r, g, b, 70 + 50 * hv)
	surface.DrawTexturedRect(cx - R * 1.6, cy - R * 1.6, R * 3.2, R * 3.2)
	draw.NoTexture()

	local logo = GetLogo(card)

	if (logo) then
		DrawLogo(logo, cx - px * 10, cy - py * 6, R * 0.9, col, 235, 0, R * 1.3)
	end
end

function SEL:DrawCard(i, c, now, since)
	local entry = c.entry
	local card = entry.card
	local avail = entry.available
	local hv = c.hover
	local ap = EaseOutCubic(math.Clamp((since - 0.15 - (i - 1) * 0.09) / 0.75, 0, 1))
	local fade = 1

	if (self.pick ~= 0 and i ~= self.pick) then
		fade = 1 - math.Clamp((now - self.pickStart) / 0.5, 0, 1)
	end

	local alpha = ap * fade

	if (alpha <= 0.01 or c.w < 6) then
		return
	end

	local x, y = math.floor(c.x), math.floor(c.y + (1 - ap) * 70)
	local cw, ch = math.floor(c.w), math.floor(c.h)

	-- закрытая карточка «трясётся» при клике
	if (c.shake) then
		local s = now - c.shake

		if (s < 0.4) then
			x = x + math.floor(math.sin(s * 60) * 7 * (1 - s / 0.4))
		else
			c.shake = nil
		end
	end

	local col = card.color
	local r, g, b = col.r, col.g, col.b
	local pp = CFG.parallaxPower
	local px = math.Clamp((self.mx * 0.55 + c.lx * 0.65) * pp, -1, 1)
	local py = math.Clamp((self.my * 0.55 + c.ly * 0.65) * pp, -1, 1)
	local old = surface.GetAlphaMultiplier()

	surface.SetAlphaMultiplier(old * alpha)

	-- свечение вокруг наведённой карточки
	if (hv > 0.03 and avail) then
		local gw, gh = cw * 1.5, ch * 1.2

		surface.SetMaterial(glowMat)
		surface.SetDrawColor(r, g, b, 55 * hv)
		surface.DrawTexturedRect(x + cw * 0.5 - gw * 0.5, y + ch * 0.5 - gh * 0.5, gw, gh)
		draw.NoTexture()
	end

	-- всё внутри карточки обрезается по её границам
	local sx, sy = self:LocalToScreen(x, y)

	render.SetScissorRect(sx, sy, sx + cw, sy + ch, true)

	-- 1) картинка с параллаксом
	local img = card.image

	if (img) then
		local iw, ih = math.max(img:Width(), 1), math.max(img:Height(), 1)
		local over = CFG.imageOverscan + 0.06 * hv + 0.012 * math.sin(now * 0.8 + i)
		local sc = math.max(cw / iw, ch / ih) * over
		local dw, dh = iw * sc, ih * sc
		local ix = x + cw * 0.5 - dw * 0.5 - math.Clamp(px, -1, 1) * (dw - cw) * 0.5
		local iy = y + ch * 0.5 - dh * 0.5 - math.Clamp(py, -1, 1) * (dh - ch) * 0.5

		render.PushFilterMag(TEXFILTER.ANISOTROPIC)
		render.PushFilterMin(TEXFILTER.ANISOTROPIC)
			surface.SetMaterial(img)
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(math.floor(ix), math.floor(iy), math.ceil(dw), math.ceil(dh))
		render.PopFilterMin()
		render.PopFilterMag()

		draw.NoTexture()
	else
		self:DrawFallbackArt(c, x, y, cw, ch, hv, now, px, py)
	end

	-- 2) затемнение: лёгкое сверху, плотное только под текстом внизу; картинка остаётся яркой
	GradV(x, y, cw, math.floor(ch * 0.16), 0, 0, 0, 95, 0, 10)
	GradV(x, y + math.floor(ch * 0.42), cw, math.ceil(ch * 0.58), 0, 0, 0, 0, CFG.cardShade, 22)

	surface.SetDrawColor(0, 0, 0, (1 - hv) * CFG.cardDim + (avail and 0 or CFG.cardLockedDim))
	surface.DrawRect(x, y, cw, ch)

	if (not avail) then
		surface.SetDrawColor(50, 54, 66, 45)
		surface.DrawRect(x, y, cw, ch)
	end

	-- цветной отсвет снизу при наведении
	if (hv > 0.02 and avail) then
		GradV(x, y + math.floor(ch * 0.55), cw, math.ceil(ch * 0.45), r, g, b, 0, 70 * hv, 16)
	end

	-- строки развёртки
	if (CFG.scanlines) then
		surface.SetDrawColor(0, 0, 0, 38)

		for ly = y + ((now * 8) % 4), y + ch, 4 do
			surface.DrawRect(x, math.floor(ly), cw, 1)
		end
	end

	-- блик при наведении
	local st = (now - c.shine) * 1.5

	if (hv > 0.05 and avail and st < 1) then
		local bx = math.floor(x - 60 + (cw + 120) * EaseOutCubic(st))

		for k = 0, 9 do
			surface.SetDrawColor(255, 255, 255, 34 * math.sin((k + 0.5) / 10 * math.pi) * hv)
			surface.DrawRect(bx + k * 7, y, 7, ch)
		end
	end

	-- 3) замок
	if (not avail) then
		local pulse = 0.5 + 0.5 * math.sin(now * 2 + i)

		DrawLock(x + cw * 0.5 - px * 12, y + ch * 0.3 - py * 8, math.min(cw * 0.2, ch * 0.09), 220, 224, 235, 120 + 70 * pulse)
	end

	-- 4) текст (слои: номер глубже всего, остальное — слегка против курсора)
	local padX = math.max(math.floor(cw * 0.075), 16)
	local innerW = cw - padX * 2
	local tx = x + padX + math.floor(-px * 6)
	local bottom = y + ch - math.floor(ch * 0.03)
	local ctaH = math.max(math.floor(ch * 0.075), 34)
	local ctaY = bottom - ctaH
	local br, bg, bb = Lerp(0.45, r, 255), Lerp(0.45, g, 255), Lerp(0.45, b, 255)
	local ka = avail and 1 or 0.55

	-- большой номер
	DrawSpaced(string.format("%02d", i), "ixFCIndex", x + padX + math.floor(-px * 16), y + math.floor(ch * 0.075), 255, 255, 255, (22 + 60 * hv) * ka, TEXT_ALIGN_LEFT, 2)

	-- нижняя строка: призыв или «нет вайтлиста»
	draw.NoTexture()
	surface.SetDrawColor(255, 255, 255, 30)
	surface.DrawRect(x + padX, ctaY, innerW, 1)

	if (avail) then
		surface.SetDrawColor(r, g, b, 230 * hv)
		surface.DrawRect(x + padX, ctaY, math.floor(innerW * hv), 1)

		local cta = CFG.chooseText

		if (SpacedWidth(cta, "ixFCCta", 3) > innerW - 40) then
			cta = "ВЫБРАТЬ"
		end

		DrawSpaced(cta, "ixFCCta", tx + math.floor(8 * hv), ctaY + ctaH * 0.5, 255, 255, 255, 120 + 135 * hv, TEXT_ALIGN_LEFT, 3)

		local ax = x + cw - padX - 14 + math.floor(6 * hv)
		local acy = ctaY + ctaH * 0.5

		SmoothLine(ax, acy - 6, ax + 6, acy, 1.6, r, g, b, 140 + 115 * hv)
		SmoothLine(ax + 6, acy, ax, acy + 6, 1.6, r, g, b, 140 + 115 * hv)
	else
		local lt = CFG.lockedText

		if (SpacedWidth(lt, "ixFCCta", 3) > innerW) then
			lt = "ЗАКРЫТО"
		end

		DrawSpaced(lt, "ixFCCta", tx, ctaY + ctaH * 0.5, 225, 110, 110, 215, TEXT_ALIGN_LEFT, SpacedWidth(lt, "ixFCCta", 3) > innerW and 1 or 3)
	end

	-- девиз (виден всегда)
	surface.SetFont("ixFCSlogan")

	local slh = select(2, surface.GetTextSize("A")) + 2

	if (not c.sloganLines or c.sloganW ~= innerW) then
		c.sloganLines = card.slogan ~= "" and WrapText(card.slogan, "ixFCSlogan", innerW) or {}
		c.sloganW = innerW
	end

	local sH = #c.sloganLines * slh
	local sTop = ctaY - 14 - sH

	for k, line in ipairs(c.sloganLines) do
		DrawSpaced(line, "ixFCSlogan", tx, sTop + (k - 0.5) * slh, br, bg, bb, (150 + 105 * hv) * ka, TEXT_ALIGN_LEFT, 1)
	end

	-- описание: раскрывается при наведении (высота плавно растёт)
	surface.SetFont("ixFCBody")

	local dlh = select(2, surface.GetTextSize("A")) + 3

	if (not c.descLines or c.descW ~= innerW) then
		c.descLines = card.desc ~= "" and WrapText(card.desc, "ixFCBody", innerW) or {}
		c.descW = innerW
	end

	local dH = #c.descLines > 0 and (#c.descLines * dlh + 12) or 0
	local dTop = sTop - dH * hv

	if (dH > 0 and hv > 0.05) then
		local total = 0

		for _, line in ipairs(c.descLines) do
			total = total + (utf8.len(line) or #line)
		end

		local shown = math.floor(total * math.Clamp((now - c.hoverStart - 0.1) / 0.7, 0, 1))

		for k, line in ipairs(c.descLines) do
			local len = utf8.len(line) or #line
			local part = math.Clamp(shown / math.max(len, 1), 0, 1)

			shown = math.max(shown - len, 0)

			surface.SetFont("ixFCBody")
			surface.SetTextColor(255, 255, 255, 200 * hv * hv)
			surface.SetTextPos(tx, math.floor(dTop + 4 + (k - 1) * dlh))
			surface.DrawText(TypeText(line, part))
		end
	end

	-- название: подбирается по ширине карточки
	if (not c.nameFont or c.nameW ~= innerW) then
		c.nameFont, c.nameLines, c.nameH = FitName(card.name, innerW)
		c.nameW = innerW
	end

	local nTop = dTop - 12 - #c.nameLines * c.nameH

	for k, line in ipairs(c.nameLines) do
		DrawSpaced(line, c.nameFont, tx, nTop + (k - 0.5) * c.nameH, 255, 255, 255, 250 * ka, TEXT_ALIGN_LEFT, 1, true)
	end

	-- метка над названием (с переносом, не больше двух строк)
	if (not c.tagLines or c.tagW ~= innerW) then
		c.tagLines = WrapText(card.tag, "ixFCTag", math.max(innerW - 40, 20))
		c.tagW = innerW
	end

	surface.SetFont("ixFCTag")

	local tlh = select(2, surface.GetTextSize("A")) + 2
	local tagLines = math.min(#c.tagLines, 2)
	local tagTop = nTop - 10 - tagLines * tlh

	draw.NoTexture()
	surface.SetDrawColor(r, g, b, 255 * ka)
	surface.DrawRect(tx, math.floor(tagTop + tlh * 0.5 - 3), 6, 6)

	for k = 1, tagLines do
		DrawSpaced(c.tagLines[k], "ixFCTag", tx + 16, tagTop + (k - 0.5) * tlh, br, bg, bb, 210 * ka, TEXT_ALIGN_LEFT, 1)
	end

	-- вспышка выбора
	if (self.pick == i) then
		local p = (now - self.pickStart) / 0.7

		if (p < 1) then
			surface.SetDrawColor(Lerp(0.6, r, 255), Lerp(0.6, g, 255), Lerp(0.6, b, 255), 170 * (1 - p) ^ 2)
			surface.DrawRect(x, y, cw, ch)
		end
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	-- 5) рамка, верхняя полоса, скобки
	draw.NoTexture()

	if (avail) then
		surface.SetDrawColor(Lerp(hv, 255, r), Lerp(hv, 255, g), Lerp(hv, 255, b), 26 + 170 * hv)
	else
		surface.SetDrawColor(255, 255, 255, 22)
	end

	surface.DrawOutlinedRect(x, y, cw, ch, 1)

	surface.SetDrawColor(avail and r or 120, avail and g or 124, avail and b or 135, 220)
	surface.DrawRect(x, y, math.floor(cw * (0.22 + 0.78 * hv)), 3)

	if (avail and hv > 0.02) then
		DrawBrackets(x - 4, y - 4, cw + 8, ch + 8, 10 + math.floor(14 * hv), 255, 255, 255, 230 * hv)
	end

	surface.SetAlphaMultiplier(old)
end

function SEL:Paint(w, h)
	local now = RealTime()
	local since = now - self.shownAt
	local master = 1

	if (self.closing) then
		master = 1 - math.Clamp((now - self.closeStart) / 0.35, 0, 1)
	end

	local old = surface.GetAlphaMultiplier()

	surface.SetAlphaMultiplier(old * master)

	self:LayoutCards(w, h)
	self:PaintBackground(w, h, now)
	self:PaintHeading(w, h, now, since)

	-- сначала обычные карточки, наведённая рисуется поверх соседей
	for i, c in ipairs(self.cards) do
		if (i ~= self.hoverIdx and i ~= self.pick) then
			self:DrawCard(i, c, now, since)
		end
	end

	for _, i in ipairs({self.hoverIdx, self.pick}) do
		if (i ~= 0 and self.cards[i]) then
			self:DrawCard(i, self.cards[i], now, since)
		end
	end

	-- виньетка
	GradV(0, 0, w, math.floor(h * 0.2), 0, 0, 0, 170, 0, 16)
	GradV(0, h - math.floor(h * 0.2), w, math.floor(h * 0.2), 0, 0, 0, 0, 190, 16)
	GradH(0, 0, math.floor(w * 0.12), h, 0, 0, 0, 160, 0, 16)
	GradH(w - math.floor(w * 0.12), 0, math.floor(w * 0.12), h, 0, 0, 0, 0, 160, 16)

	-- вспышка при подтверждении выбора
	if (self.pick ~= 0) then
		local p = math.Clamp((now - self.pickStart) / CFG.pickDelay, 0, 1)
		local ac = self.accent

		if (p > 0.55) then
			surface.SetDrawColor(Lerp(0.7, ac.r, 255), Lerp(0.7, ac.g, 255), Lerp(0.7, ac.b, 255), 235 * ((p - 0.55) / 0.45) ^ 2)
			surface.DrawRect(0, 0, w, h)
		end
	end

	surface.SetAlphaMultiplier(old)
end

vgui.Register("ixCharFactionSelect", SEL, "EditablePanel")

--[[
	ПАНЕЛЬ СОЗДАНИЯ ПЕРСОНАЖА (подменяет ixCharMenuNew из Helix)
	Этапы: faction (карточки) → description → attributes. Всё остальное — как в Helix.
]]
DEFINE_BASECLASS("ixCharMenuPanel")
local PANEL = {}

local FORM_PAD = 36
local EMPTY_CARD = {name = "", tag = "", slogan = "", desc = "", color = CFG.defaultColor}

function PANEL:Init()
	local parent = self:GetParent()
	local halfWidth = parent:GetWide() * 0.5 - (padding * 2)
	local halfHeight = parent:GetTall() * 0.5 - (padding * 2)
	local modelFOV = (ScrW() > ScrH() * 1.8) and 100 or 78

	self:ResetPayload(true)

	self.factionEntries = {}
	self.factionButtons = {}
	self.repopulatePanels = {}
	self.currentPage = ""
	self.pmx, self.pmy = 0, 0

	-- главное меню (cl_character) под экраном создания не нужно: прячем его, когда открывается создание,
	-- и показываем снова, когда его возвращают (Undim)
	local main = parent.mainPanel

	if (IsValid(main) and not main.ixCreateHooked) then
		local baseUndim = main.OnUndim

		main.ixCreateHooked = true
		main.OnUndim = function(this, ...)
			this:SetVisible(true)

			-- возвращаемся в главное меню — HUD снова нужен
			parent.ixHideHud = false

			if (baseUndim) then
				return baseUndim(this, ...)
			end
		end
	end

	-- HUD и атмосфера cl_character на время создания персонажа
	HookMenuDraw(parent, "DrawForeground", function() return CFG.hideMenuHud end)
	HookMenuDraw(parent, "DrawAtmosphere", function() return CFG.hideMenuAtmosphere end)

	self.curAccent = Color(CFG.defaultColor.r, CFG.defaultColor.g, CFG.defaultColor.b)
	self.accentTarget = CFG.defaultColor

	-- этап выбора фракции
	self.factionPanel = self:AddSubpanel("faction", true)
	self.factionPanel:SetTitle("chooseFaction")
	self.factionPanel.OnSetActive = function()
		self.currentPage = "faction"

		-- единственная фракция — выбирать нечего, сразу к описанию
		if (#self.factionEntries == 1) then
			self:ShowFactionPage(false)
			self:SetActiveSubpanel("description", 0)

			return
		end

		self:ShowFactionPage(true)
		self:LayoutFaction()
	end

	-- стандартный заголовок здесь не нужен: у экрана свой
	for _, child in ipairs(self.factionPanel:GetChildren()) do
		if (IsValid(child)) then
			child:SetVisible(false)
		end
	end

	-- экран карточек кладём прямо на панель создания, а не в подпанель: у подпанели есть отступ (padding),
	-- из-за которого экран обрезался и не растягивался на весь экран
	self.factionSelect = self:Add("ixCharFactionSelect")
	self.factionSelect:SetPos(0, 0)
	self.factionSelect:SetSize(parent:GetWide(), parent:GetTall())
	self.factionSelect.OnHover = function(this, entry)
		if (entry and entry.available) then
			self.accentTarget = entry.card.color
		end
	end
	self.factionSelect.OnSelect = function(this, entry)
		self:SelectFaction(entry.faction)
	end
	self.factionSelect.OnProceed = function(this, entry)
		self.progress:IncrementProgress()

		self:Populate()
		self:SetActiveSubpanel("description")
		self:ShowFactionPage(false, true)
	end

	local factionBack = self:Add("ixMenuButton")
	factionBack:SetText("return")
	factionBack:SizeToContents()
	factionBack:SetSize(math.floor(math.max(factionBack:GetWide(), ScrW() * 0.12)), factionBack:GetTall())
	factionBack:MoveToFront()
	StyleButton(factionBack, function() return self.curAccent end)
	factionBack.DoClick = function()
		if (self.factionSelect:IsBusy()) then
			return
		end

		self.progress:DecrementProgress()

		self:SetActiveSubpanel("faction", 0)
		self:SlideDown()

		parent.mainPanel:Undim()
	end

	self.factionBack = factionBack

	-- этап описания персонажа
	self.description = self:AddSubpanel("description")
	self.description:SetTitle("chooseDescription")
	self.description.OnSetActive = function()
		self.currentPage = "description"
		self:ShowFactionPage(false, true)
	end

	local descriptionModelList = self.description:Add("Panel")
	descriptionModelList:Dock(LEFT)
	descriptionModelList:SetSize(halfWidth, halfHeight)
	self:StyleModelFrame(descriptionModelList)

	local descriptionBack = descriptionModelList:Add("ixMenuButton")
	descriptionBack:SetText("return")
	descriptionBack:SetContentAlignment(4)
	descriptionBack:SizeToContents()
	descriptionBack:Dock(BOTTOM)
	self:StyleNav(descriptionBack, halfWidth, false)
	descriptionModelList.navH = descriptionBack:GetTall()
	descriptionBack.DoClick = function()
		self.progress:DecrementProgress()

		if (#self.factionEntries == 1) then
			factionBack:DoClick()
		else
			self:SetActiveSubpanel("faction")
		end
	end

	self.descriptionModel = descriptionModelList:Add("ixModelPanel")
	self.descriptionModel:Dock(FILL)
	self.descriptionModel:SetModel(CFG.fallbackModel)
	self.descriptionModel:SetFOV(modelFOV - 13)
	self.descriptionModel.PaintModel = self.descriptionModel.Paint

	self.descriptionPanel = self.description:Add("Panel")
	self.descriptionPanel:SetWide(halfWidth + padding * 2)
	self.descriptionPanel:Dock(RIGHT)
	self:StyleFormPanel(self.descriptionPanel, "description")

	local descriptionProceed = self.descriptionPanel:Add("ixMenuButton")
	descriptionProceed:SetText("proceed")
	descriptionProceed:SetContentAlignment(6)
	descriptionProceed:SizeToContents()
	descriptionProceed:Dock(BOTTOM)
	self:StyleNav(descriptionProceed, halfWidth + padding * 2 - FORM_PAD * 2, true)
	descriptionProceed.DoClick = function()
		if (self:VerifyProgression("description")) then
			-- на этапе навыков, кроме кнопки создания, ничего нет — создаём персонажа сразу
			if (#self.attributesPanel:GetChildren() < 2) then
				self:SendPayload()

				return
			end

			self.progress:IncrementProgress()
			self:SetActiveSubpanel("attributes")
		end
	end

	-- этап навыков
	self.attributes = self:AddSubpanel("attributes")
	self.attributes:SetTitle("chooseSkills")
	self.attributes.OnSetActive = function()
		self.currentPage = "attributes"
		self:ShowFactionPage(false, true)
	end

	local attributesModelList = self.attributes:Add("Panel")
	attributesModelList:Dock(LEFT)
	attributesModelList:SetSize(halfWidth, halfHeight)
	self:StyleModelFrame(attributesModelList)

	local attributesBack = attributesModelList:Add("ixMenuButton")
	attributesBack:SetText("return")
	attributesBack:SetContentAlignment(4)
	attributesBack:SizeToContents()
	attributesBack:Dock(BOTTOM)
	self:StyleNav(attributesBack, halfWidth, false)
	attributesModelList.navH = attributesBack:GetTall()
	attributesBack.DoClick = function()
		self.progress:DecrementProgress()
		self:SetActiveSubpanel("description")
	end

	self.attributesModel = attributesModelList:Add("ixModelPanel")
	self.attributesModel:Dock(FILL)
	self.attributesModel:SetModel(CFG.fallbackModel)
	self.attributesModel:SetFOV(modelFOV - 13)
	self.attributesModel.PaintModel = self.attributesModel.Paint

	self.attributesPanel = self.attributes:Add("Panel")
	self.attributesPanel:SetWide(halfWidth + padding * 2)
	self.attributesPanel:Dock(RIGHT)
	self:StyleFormPanel(self.attributesPanel, "attributes")

	local create = self.attributesPanel:Add("ixMenuButton")
	create:SetText("finish")
	create:SetContentAlignment(6)
	create:SizeToContents()
	create:Dock(BOTTOM)
	self:StyleNav(create, halfWidth + padding * 2 - FORM_PAD * 2, true)
	create.DoClick = function()
		self:SendPayload()
	end

	-- полоса прогресса создания
	self.progress = self:Add("ixSegmentedProgress")
	self.progress:SetBarColor(self.curAccent)
	self.progress:SetSize(parent:GetWide(), 0)
	self.progress:SizeToContents()
	self.progress:SetPos(0, parent:GetTall() - self.progress:GetTall())

	self:LayoutFaction()

	-- модель превью следует за выбранной моделью фракции
	self:AddPayloadHook("model", function(value)
		local faction = ix.faction.indices[self.payload.faction]

		if (faction) then
			local model = faction:GetModels(LocalPlayer())[value]

			-- если у фракции нет такой модели — берём модель из карточки
			if (model == nil) then
				model = self:GetCardData().model or CFG.fallbackModel
			end

			-- bodygroups
			if (istable(model)) then
				self.descriptionModel:SetModel(model[1], model[2] or 0, model[3])
				self.attributesModel:SetModel(model[1], model[2] or 0, model[3])
			else
				self.descriptionModel:SetModel(model)
				self.attributesModel:SetModel(model)
			end
		end
	end)

	-- ответы сервера на создание
	net.Receive("ixCharacterAuthed", function()
		timer.Remove("ixCharacterCreateTimeout")
		self.awaitingResponse = false

		local id = net.ReadUInt(32)
		local indices = net.ReadUInt(6)
		local charList = {}

		for _ = 1, indices do
			charList[#charList + 1] = net.ReadUInt(32)
		end

		ix.characters = charList

		self:SlideDown()

		if (not IsValid(self) or not IsValid(parent)) then
			return
		end

		if (LocalPlayer():GetCharacter()) then
			parent.mainPanel:Undim()
			parent:ShowNotice(2, L("charCreated"))
		elseif (id) then
			self.bMenuShouldClose = true

			net.Start("ixCharacterChoose")
				net.WriteUInt(id, 32)
			net.SendToServer()
		else
			self:SlideDown()
		end
	end)

	net.Receive("ixCharacterAuthFailed", function()
		timer.Remove("ixCharacterCreateTimeout")
		self.awaitingResponse = false

		local fault = net.ReadString()
		local args = net.ReadTable()

		self:SlideDown()

		parent.mainPanel:Undim()
		parent:ShowNotice(3, L(fault, unpack(args)))
	end)
end

-- кнопка навигации в стиле меню: уменьшаем растянутую докингом кнопку до нормальной ширины
function PANEL:StyleNav(button, containerWidth, bRight)
	local bw = math.floor(math.max(button:GetWide(), ScrW() * 0.13))
	local margin = math.max(containerWidth - bw, 0)

	if (bRight) then
		button:DockMargin(margin, 0, 0, 0)
	else
		button:DockMargin(0, 0, margin, 0)
	end

	StyleButton(button, function() return self.curAccent end)
end

-- шаги создания: всего и номер текущего
function PANEL:GetStepInfo(key)
	local hasFaction = #self.factionEntries > 1
	local hasAttributes = IsValid(self.attributesPanel) and #self.attributesPanel:GetChildren() > 1
	local total = (hasFaction and 1 or 0) + 1 + (hasAttributes and 1 or 0)
	local step = (hasFaction and 1 or 0) + 1 + (key == "attributes" and 1 or 0)

	return total, step
end

-- правая колонка с полями: стеклянная плашка, заголовок этапа и полоска шагов
function PANEL:StyleFormPanel(panel, key)
	local owner = self
	local top = math.floor(ScrH() * 0.15)

	panel:DockPadding(FORM_PAD, top, FORM_PAD, 12)

	panel.Paint = function(this, w, h)
		local c = owner.curAccent
		local total, step = owner:GetStepInfo(key)

		draw.NoTexture()
		surface.SetDrawColor(5, 8, 13, 205)
		surface.DrawRect(0, 0, w, h)
		GradV(0, 0, w, math.floor(h * 0.35), c.r, c.g, c.b, 28, 0, 14)

		surface.SetDrawColor(c.r, c.g, c.b, 90)
		surface.DrawRect(0, 0, 2, h)
		surface.SetDrawColor(c.r, c.g, c.b, 255)
		surface.DrawRect(0, 0, 2, 76)

		DrawSpaced(string.format("ЭТАП %02d / %02d", step, total), "ixFCStep", FORM_PAD, 36, c.r, c.g, c.b, 235, TEXT_ALIGN_LEFT, 5)
		DrawSpaced(CFG.pageTitles[key] or "", "ixFCTitle", FORM_PAD, 36 + math.floor(ScrH() * 0.047), 255, 255, 255, 245, TEXT_ALIGN_LEFT, 4, true)

		local sy = top - 18
		local gap = 6
		local sw = math.floor((w - FORM_PAD * 2 - (total - 1) * gap) / total)

		for i = 1, total do
			local on = i <= step

			surface.SetDrawColor(on and c.r or 255, on and c.g or 255, on and c.b or 255, on and 235 or 30)
			surface.DrawRect(FORM_PAD + (i - 1) * (sw + gap), sy, sw, 3)
		end

		surface.SetDrawColor(255, 255, 255, 16)
		surface.DrawRect(FORM_PAD, sy + 14, w - FORM_PAD * 2, 1)
	end
end

-- поле ввода: минималистичное, с подчёркиванием, которое «заливается» цветом фракции при фокусе
function PANEL:StyleField(panel)
	if (not (panel.SetUpdateOnType or panel.textEntry)) then
		return
	end

	local owner = self

	panel.Paint = function(this, w, h)
		local c = owner.curAccent
		local entry = this.textEntry
		local focus = (entry and entry:HasFocus()) or this:HasFocus()

		this.fFocus = Lerp(math.min(RealFrameTime() * 10, 1), this.fFocus or 0, focus and 1 or 0)

		local f = this.fFocus

		draw.NoTexture()
		surface.SetDrawColor(255, 255, 255, 9 + 14 * f)
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(255, 255, 255, 38)
		surface.DrawRect(0, h - 1, w, 1)

		surface.SetDrawColor(c.r, c.g, c.b, 255)
		surface.DrawRect(0, h - 2, math.floor(w * f), 2)

		surface.SetDrawColor(c.r, c.g, c.b, 90 + 165 * f)
		surface.DrawRect(0, 0, 3, h)
	end
end

-- рамка превью модели: картинка фракции с параллаксом, огромное название-«водяной знак», кольца на полу
function PANEL:StyleModelFrame(container)
	local owner = self

	container.Paint = function(panel, w, h)
		local c = owner.curAccent
		local card = owner:GetCardData()
		local now = RealTime()
		local mh = math.max(h - (panel.navH or 0) - 6, 10)
		local pp = CFG.parallaxPower
		local px, py = owner.pmx * pp, owner.pmy * pp
		local sx, sy = panel:LocalToScreen(0, 0)
		local img = card.image

		render.SetScissorRect(sx, sy, sx + w, sy + mh, true)

		if (img) then
			local iw, ih = math.max(img:Width(), 1), math.max(img:Height(), 1)
			local sc = math.max(w / iw, mh / ih) * 1.12
			local dw, dh = iw * sc, ih * sc

			render.PushFilterMag(TEXFILTER.ANISOTROPIC)
			render.PushFilterMin(TEXFILTER.ANISOTROPIC)
				surface.SetMaterial(img)
				surface.SetDrawColor(255, 255, 255, 255)
				surface.DrawTexturedRect(
					math.floor(w * 0.5 - dw * 0.5 - px * (dw - w) * 0.5),
					math.floor(mh * 0.5 - dh * 0.5 - py * (dh - mh) * 0.5),
					math.ceil(dw), math.ceil(dh)
				)
			render.PopFilterMin()
			render.PopFilterMag()

			draw.NoTexture()
			surface.SetDrawColor(0, 0, 0, 110)
			surface.DrawRect(0, 0, w, mh)
		else
			draw.NoTexture()
			surface.SetDrawColor(5 + c.r * 0.06, 7 + c.g * 0.06, 11 + c.b * 0.06, 255)
			surface.DrawRect(0, 0, w, mh)
			GradV(0, 0, w, mh * 0.8, c.r, c.g, c.b, 60, 0, 20)
		end

		-- огромное название фракции позади модели
		draw.SimpleText(card.name, "ixFCWater", w * 0.5 - px * 46, mh * 0.46 - py * 24, Color(255, 255, 255, 16), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		-- свечение за моделью
		local breathe = 0.5 + 0.5 * math.sin(now * 1.4)
		local gs = math.min(w, mh) * 1.3

		surface.SetMaterial(glowMat)
		surface.SetDrawColor(c.r, c.g, c.b, 38 + 10 * breathe)
		surface.DrawTexturedRect(w * 0.5 - gs * 0.5, mh * 0.48 - gs * 0.5, gs, gs)
		draw.NoTexture()

		-- затемнение к низу и бокам, чтобы модель читалась
		GradV(0, mh * 0.5, w, mh * 0.5, 0, 0, 0, 0, 210, 20)
		GradH(0, 0, math.floor(w * 0.18), mh, 0, 0, 0, 120, 0, 14)
		GradH(w - math.floor(w * 0.18), 0, math.floor(w * 0.18), mh, 0, 0, 0, 0, 120, 14)

		-- кольца на полу
		local fy = mh * 0.88
		local rx = w * 0.3

		SmoothArc(w * 0.5, fy, rx, 0, 360, 2, 80, c.r, c.g, c.b, 130, 0.2)
		SmoothArc(w * 0.5, fy, rx * 0.7, 0, 360, 1, 60, 255, 255, 255, 50, 0.2)

		for k = 0, 3 do
			local s = now * 35 + k * 90

			SmoothArc(w * 0.5, fy, rx * 1.12, s, s + 24, 3, 10, 255, 255, 255, 150, 0.2)
		end

		-- вертикальный луч с затухающим следом
		local bx = ((now * 0.12) % 1) * w

		draw.NoTexture()

		for j = 0, 9 do
			surface.SetDrawColor(c.r, c.g, c.b, 14 * (1 - j / 10))
			surface.DrawRect(bx - j * 4, 0, 4, mh)
		end

		surface.SetDrawColor(c.r, c.g, c.b, 60)
		surface.DrawRect(bx, 0, 1, mh)

		render.SetScissorRect(0, 0, 0, 0, false)
	end

	container.PaintOver = function(panel, w, h)
		local c = owner.curAccent
		local mh = math.max(h - (panel.navH or 0) - 6, 10)
		local card = owner:GetCardData()

		draw.NoTexture()
		DrawBrackets(0, 0, w, mh, 24, c.r, c.g, c.b, 200)

		surface.SetDrawColor(c.r, c.g, c.b, 255)
		surface.DrawRect(16, 16, 6, 6)
		DrawSpaced(CFG.previewText .. "   //   " .. card.name, "ixFCStep", 32, 19, 255, 255, 255, 190, TEXT_ALIGN_LEFT, 3)

		-- метка и девиз внизу кадра
		if (card.tag ~= "") then
			DrawSpaced(card.tag, "ixFCTag", 24, mh - 54, c.r, c.g, c.b, 220, TEXT_ALIGN_LEFT, 3)
		end

		if (card.slogan ~= "") then
			DrawSpaced(card.slogan, "ixFCSlogan", 24, mh - 30, 255, 255, 255, 170, TEXT_ALIGN_LEFT, 1)
		end
	end
end

-- экран карточек живёт не в подпанели, поэтому показываем/прячем его вручную
function PANEL:ShowFactionPage(bShow, bFade)
	local sel, back = self.factionSelect, self.factionBack

	if (not IsValid(sel)) then
		return
	end

	if (bShow) then
		sel:Reset()
		sel:SetVisible(true)

		if (IsValid(back)) then
			back:SetVisible(true)
		end
	else
		if (IsValid(back)) then
			back:SetVisible(false)
		end

		if (bFade) then
			sel:FadeOut()
		else
			sel:SetVisible(false)
		end
	end
end

function PANEL:LayoutFaction()
	-- кнопка «назад» — в левом верхнем углу
	if (IsValid(self.factionBack)) then
		self.factionBack:SetPos(40, CFG.hideMenuHud and 40 or 84)
	end
end

-- карточка и запись выбранной фракции
function PANEL:GetCardData()
	local index = self.payload and self.payload.faction

	for _, entry in ipairs(self.factionEntries) do
		if (entry.faction == index) then
			return entry.card, entry
		end
	end

	local first = self.factionEntries[1]

	if (first) then
		return first.card, first
	end

	return EMPTY_CARD
end

function PANEL:UpdateAccent()
	local card = self:GetCardData()

	self.accentTarget = card.color

	if (IsValid(self.progress)) then
		self.progress:SetBarColor(card.color)
	end
end

function PANEL:SelectFaction(index)
	local faction = ix.faction.indices[index]

	if (not faction) then
		return
	end

	local models = faction:GetModels(LocalPlayer())

	self.lastFaction = index

	self.payload:Set("faction", index)
	self.payload:Set("model", math.random(1, math.max(#models, 1)))

	self:UpdateAccent()
end

function PANEL:SendPayload()
	if (self.awaitingResponse or not self:VerifyProgression()) then
		return
	end

	self.awaitingResponse = true

	timer.Create("ixCharacterCreateTimeout", 10, 1, function()
		if (IsValid(self) and self.awaitingResponse) then
			local parent = self:GetParent()

			self.awaitingResponse = false
			self:SlideDown()

			parent.mainPanel:Undim()
			parent:ShowNotice(3, L("unknownError"))
		end
	end)

	self.payload:Prepare()

	net.Start("ixCharacterCreate")
	net.WriteUInt(table.Count(self.payload), 8)

	for k, v in pairs(self.payload) do
		net.WriteString(k)
		net.WriteType(v)
	end

	net.SendToServer()
end

function PANEL:OnSlideUp()
	-- главное меню исчезает, пока открыто создание персонажа
	local menu = self:GetParent()
	local main = menu.mainPanel

	if (IsValid(main)) then
		main:SetVisible(false)
	end

	menu.ixHideHud = true

	self:ResetPayload()
	self:RefreshFactions()
	self:Populate()
	self.progress:SetProgress(1)
	self.factionSelect:Reset()

	-- подпанель выбора фракции сама перескочит дальше, если фракция единственная
	self:SetActiveSubpanel("faction", 0)
end

function PANEL:OnSlideDown()
	local menu = self:GetParent()

	if (IsValid(menu)) then
		menu.ixHideHud = false
	end
end

function PANEL:ResetPayload(bWithHooks)
	if (bWithHooks) then
		self.hooks = {}
	end

	self.payload = {}

	-- TODO: eh..
	function self.payload.Set(payload, key, value)
		self:SetPayload(key, value)
	end

	function self.payload.AddHook(payload, key, callback)
		self:AddPayloadHook(key, callback)
	end

	function self.payload.Prepare(payload)
		self.payload.Set = nil
		self.payload.AddHook = nil
		self.payload.Prepare = nil
	end
end

function PANEL:SetPayload(key, value)
	self.payload[key] = value
	self:RunPayloadHook(key, value)
end

function PANEL:AddPayloadHook(key, callback)
	if (not self.hooks[key]) then
		self.hooks[key] = {}
	end

	self.hooks[key][#self.hooks[key] + 1] = callback
end

function PANEL:RunPayloadHook(key, value)
	local hooks = self.hooks[key] or {}

	for _, v in ipairs(hooks) do
		v(value)
	end
end

function PANEL:GetContainerPanel(name)
	-- TODO: yuck
	if (name == "description") then
		return self.descriptionPanel
	elseif (name == "attributes") then
		return self.attributesPanel
	end

	return self.descriptionPanel
end

function PANEL:AttachCleanup(panel)
	self.repopulatePanels[#self.repopulatePanels + 1] = panel
end

-- собирает список фракций для карточек: все фракции сервера; закрытые (без вайтлиста) помечаются available = false
function PANEL:RefreshFactions()
	self.factionEntries = {}
	self.factionButtons = {}

	local order = 0

	for _, faction in SortedPairs(ix.faction.indices) do
		if (not IsHiddenFaction(faction)) then
			local bAvailable = ix.faction.HasWhitelist(faction.index) and true or false

			if (bAvailable or CFG.showLocked) then
				order = order + 1

				local entry = {faction = faction.index, name = L(faction.name), card = ResolveCard(faction, order), available = bAvailable}

				self.factionEntries[order] = entry

				if (bAvailable) then
					self.factionButtons[#self.factionButtons + 1] = entry
				end
			end
		end
	end

	if (IsValid(self.factionSelect)) then
		self.factionSelect:SetEntries(self.factionEntries)
	end
end

function PANEL:Populate()
	-- remove panels created for character vars
	for i = 1, #self.repopulatePanels do
		if (IsValid(self.repopulatePanels[i])) then
			self.repopulatePanels[i]:Remove()
		end
	end

	self.repopulatePanels = {}

	-- payload is empty (fresh creation or we attempted to send it) - preselect a faction so the character vars can be built.
	-- the player confirms the real choice on the card screen, after which we populate again
	if (not self.payload.faction and #self.factionButtons > 0) then
		local pick

		for _, entry in ipairs(self.factionButtons) do
			if (entry.faction == self.lastFaction) then
				pick = entry

				break
			end
		end

		if (not pick) then
			for _, entry in ipairs(self.factionButtons) do
				if (ix.faction.indices[entry.faction].isDefault) then
					pick = entry

					break
				end
			end
		end

		pick = pick or self.factionButtons[1]

		self:SelectFaction(pick.faction)
	end

	local zPos = 1
	local counts = {}

	-- set up character vars
	for k, v in SortedPairsByMemberValue(ix.char.vars, "index") do
		if (not v.bNoDisplay and k ~= "__SortedIndex") then
			local container = self:GetContainerPanel(v.category or "description")
			local bSkip = v.ShouldDisplay and v:ShouldDisplay(container, self.payload) == false

			if (not bSkip) then
				local panel

				-- if the var has a custom way of displaying, we'll use that instead
				if (v.OnDisplay) then
					panel = v:OnDisplay(container, self.payload)
				elseif (isstring(v.default)) then
					panel = container:Add("ixTextEntry")
					panel:Dock(TOP)
					panel:SetFont("ixMenuButtonHugeFont")
					panel:SetUpdateOnType(true)
					panel.OnValueChange = function(this, text)
						self.payload:Set(k, text)
					end
				end

				if (IsValid(panel)) then
					-- add label for entry
					local label = container:Add("DLabel")
					counts[container] = (counts[container] or 0) + 1

					label:SetFont("ixFCLabel")
					label:SetTextColor(Color(255, 255, 255, 175))
					label:SetText(string.format("%02d   //   %s", counts[container], L(k):utf8upper()))
					label:SizeToContents()
					label:DockMargin(0, 22, 0, 7)
					label:Dock(TOP)

					self:StyleField(panel)

					-- we need to set the docking order so the label is above the panel
					label:SetZPos(zPos - 1)
					panel:SetZPos(zPos)

					self:AttachCleanup(label)
					self:AttachCleanup(panel)

					if (v.OnPostSetup) then
						v:OnPostSetup(panel, self.payload)
					end

					zPos = zPos + 2
				end
			end
		end
	end

	if (not self.bInitialPopulate) then
		-- setup progress bar segments
		if (#self.factionEntries > 1) then
			self.progress:AddSegment("@faction")
		end

		self.progress:AddSegment("@description")

		if (#self.attributesPanel:GetChildren() > 1) then
			self.progress:AddSegment("@skills")
		end

		-- we don't need to show the progress bar if there's only one segment
		if (#self.progress:GetSegments() == 1) then
			self.progress:SetVisible(false)
		end

		self:LayoutFaction()
	end

	self.bInitialPopulate = true
end

function PANEL:VerifyProgression(name)
	for k, v in SortedPairsByMemberValue(ix.char.vars, "index") do
		if (name == nil or (v.category or "description") == name) then
			local value = self.payload[k]

			if (not v.bNoDisplay or v.OnValidate) then
				if (v.OnValidate) then
					local result = {v:OnValidate(value, self.payload, LocalPlayer())}

					if (result[1] == false) then
						self:GetParent():ShowNotice(3, L(unpack(result, 2)))

						return false
					end
				end

				self.payload[k] = value
			end
		end
	end

	return true
end

-- фон этапов описания/навыков: картинка выбранной фракции с мягким параллаксом, сильно затемнённая
function PANEL:DrawBackdrop(width, height, c)
	local card = self:GetCardData()
	local now = RealTime()
	local dt = RealFrameTime()
	local pp = CFG.parallaxPower
	local mx, my = 0, 0

	if (CFG.parallax) then
		mx = math.Clamp((gui.MouseX() / math.max(ScrW(), 1) - 0.5) * 2, -1, 1)
		my = math.Clamp((gui.MouseY() / math.max(ScrH(), 1) - 0.5) * 2, -1, 1)
	end

	self.pmx = Lerp(math.min(dt * 3, 1), self.pmx, mx)
	self.pmy = Lerp(math.min(dt * 3, 1), self.pmy, my)

	local img = CFG.pageBackdrop and card.image

	if (img) then
		local iw, ih = math.max(img:Width(), 1), math.max(img:Height(), 1)
		local sc = math.max(width / iw, height / ih) * 1.14
		local dw, dh = iw * sc, ih * sc

		render.PushFilterMag(TEXFILTER.ANISOTROPIC)
		render.PushFilterMin(TEXFILTER.ANISOTROPIC)
			surface.SetMaterial(img)
			surface.SetDrawColor(255, 255, 255, 255)
			surface.DrawTexturedRect(
				math.floor(width * 0.5 - dw * 0.5 - self.pmx * (dw - width) * 0.5 * pp),
				math.floor(height * 0.5 - dh * 0.5 - self.pmy * (dh - height) * 0.5 * pp),
				math.ceil(dw), math.ceil(dh)
			)
		render.PopFilterMin()
		render.PopFilterMag()

		draw.NoTexture()
		surface.SetDrawColor(3, 5, 9, CFG.pageBackdropDim)
		surface.DrawRect(0, 0, width, height)

		-- цветной оттенок фракции
		GradV(0, 0, width, height, c.r, c.g, c.b, 0, 38, 16)
	else
		-- запасной фон: свечение за моделью и дрейфующие кольца
		local gs = height * 1.6

		surface.SetMaterial(glowMat)
		surface.SetDrawColor(c.r, c.g, c.b, 26)
		surface.DrawTexturedRect(width * 0.25 - gs * 0.5 - self.pmx * 30, height * 0.5 - gs * 0.5 - self.pmy * 16, gs, gs)
		draw.NoTexture()

		SmoothArc(width * 0.25 - self.pmx * 50, height * 0.5 - self.pmy * 26, height * 0.55, 0, 360, 1.5, 110, c.r, c.g, c.b, 22)
	end

	-- виньетка по краям
	GradH(0, 0, math.floor(width * 0.14), height, 0, 0, 0, 170, 0, 16)
	GradH(width - math.floor(width * 0.14), 0, math.floor(width * 0.14), height, 0, 0, 0, 0, 170, 16)
end

function PANEL:Paint(width, height)
	-- плавная смена акцентного цвета под выбранную фракцию
	local t, c = self.accentTarget, self.curAccent
	local k = math.min(RealFrameTime() * 6, 1)

	c.r = Lerp(k, c.r, t.r)
	c.g = Lerp(k, c.g, t.g)
	c.b = Lerp(k, c.b, t.b)

	surface.SetDrawColor(5, 7, 11, 255)
	surface.DrawRect(0, 0, width, height)

	-- на экране карточек всё рисует сам экран
	if (self.currentPage ~= "faction") then
		self:DrawBackdrop(width, height, c)

		-- тактическая сетка
		local step = math.max(math.floor(height / 12), 48)

		for gx = 0, width, step do
			local major = (gx / step) % 4 == 0

			surface.SetDrawColor(c.r, c.g, c.b, (major and 6 or 2.5) * CFG.gridAlpha)
			surface.DrawRect(gx, 0, 1, height)
		end

		for gy = 0, height, step do
			local major = (gy / step) % 4 == 0

			surface.SetDrawColor(c.r, c.g, c.b, (major and 6 or 2.5) * CFG.gridAlpha)
			surface.DrawRect(0, gy, width, 1)
		end

		-- угловые скобки и верхняя линия
		local m, l = 28, 42

		surface.SetDrawColor(c.r, c.g, c.b, 200)
		surface.DrawRect(m, m, l, 2)
		surface.DrawRect(m, m, 2, l)
		surface.DrawRect(width - m - l, m, l, 2)
		surface.DrawRect(width - m - 2, m, 2, l)
		surface.DrawRect(m, height - m - 2, l, 2)
		surface.DrawRect(m, height - m - l, 2, l)
		surface.DrawRect(width - m - l, height - m - 2, l, 2)
		surface.DrawRect(width - m - 2, height - m - l, 2, l)

		surface.SetDrawColor(c.r, c.g, c.b, 60)
		surface.DrawRect(m + l + 8, m, width - (m + l + 8) * 2, 1)
	end

	BaseClass.Paint(self, width, height)
end

function PANEL:PaintOver(width, height)
	if (self.currentPage ~= "description" and self.currentPage ~= "attributes") then
		return
	end

	local card = self:GetCardData()
	local c = self.curAccent
	local text = CFG.sideLabel .. "  //  " .. card.name
	local m = 28
	local now = RealTime()

	surface.SetFont("ixFCSmall")

	local tw = surface.GetTextSize(text)
	local x = width - m - 12 - tw
	local logo = GetLogo(card)

	if (logo) then
		local lh = 34
		local lw = lh * logo:Width() / math.max(logo:Height(), 1)

		DrawLogo(logo, x - 34 - lw * 0.5, m + 18, lh, c, 230)
	end

	draw.NoTexture()
	surface.SetDrawColor(255, 255, 255, 120 + 110 * (0.5 + 0.5 * math.sin(now * 3.2)))
	surface.DrawRect(x - 16, m + 14, 7, 7)
	surface.SetDrawColor(c.r, c.g, c.b, 90)
	surface.DrawRect(x - 16, m + 34, tw + 16, 1)

	draw.SimpleText(text, "ixFCSmall", x, m + 8, Color(255, 255, 255, 170), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
end

vgui.Register("ixCharMenuNew", PANEL, "ixCharMenuPanel")