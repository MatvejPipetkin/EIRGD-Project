local PLUGIN = PLUGIN

PLUGIN.name = "Служебный планшет"
PLUGIN.author = "-"
PLUGIN.description = "Служебный планшет для фракций: логин/пароль, состав, звания, выговоры, записки и карта."

ix.tablet = ix.tablet or {}

-- Клавиша открытия планшета (английская M). Нужен предмет "tablet" в инвентаре.
ix.tablet.key = KEY_M

-- RP-описание устройства. Показывается на экране входа и во вкладке «Профиль → Устройство».
ix.tablet.description = "Именной служебный планшет, выданный при зачислении в состав. "
	.. "Закреплён за одним бойцом и привязан к его личной учётной записи: войти с другого устройства нельзя. "
	.. "Доступ — только по логину и паролю владельца. "
	.. "Передача планшета посторонним запрещена, о потере немедленно докладывать командованию."

-- Типы меток на карте (порядок важен — на него завязаны иконки в интерфейсе).
ix.tablet.markerKinds = {"Цель", "Опасность", "Сбор", "База", "Заметка"}

-- Ранги SAM, которым доступно управление составом (повышение/понижение/выговоры).
ix.tablet.commandGroups = {
	["deputy"] = true,
	["commander"] = true,
	["superadmin"] = true
}

-- ----- Командование: инструменты лидеров («Ставка») -----
-- Лидер фракции — боец со званием не ниже leaderFrom (см. ix.tablet.factions ниже; у каждой
-- фракции оно своё, обычно два верхних звания). Лидерам открывается вкладка «Ставка»:
--   * уровень боевой готовности фракции (баннер и индикатор на экране у всех бойцов в сети);
--   * сигнал сбора (маячок на экране каждого бойца и на карте планшета);
--   * грифы секретности на приказах и приказы «с подтверждением» (кто принял к исполнению);
--   * приостановка допуска бойца к планшету (потерян планшет, расследование).
-- Лидер автоматически получает и права командования (приказы, звания, выговоры, метки),
-- даже если у него нет группы SAM из commandGroups.
-- У фракции без leaderFrom этих функций нет (достаточно убрать leaderFrom и clearances).

-- Уровни боевой готовности (по возрастанию). color = {r, g, b}.
ix.tablet.alertLevels = {
	{name = "Мирное время", short = "МИР", color = {96, 200, 120}},
	{name = "Повышенная готовность", short = "ГОТОВНОСТЬ", color = {232, 180, 60}},
	{name = "Боевая тревога", short = "ТРЕВОГА", color = {236, 120, 56}},
	{name = "Полная мобилизация", short = "МОБИЛИЗАЦИЯ", color = {224, 84, 72}}
}

-- Варианты длительности сигнала сбора (минуты). Лидер выбирает один из них в диалоге на карте.
ix.tablet.beaconDurations = {5, 10, 30}

function ix.tablet.AlertColor(level)
	local lv = ix.tablet.alertLevels[level or 1] or ix.tablet.alertLevels[1]

	return Color(lv.color[1], lv.color[2], lv.color[3])
end

---
ix.tablet.payInterval = 300 -- секунды между выплатами (поставьте то же, что у вас в настройке salaryInterval)

-- ----- Значки званий -----
-- Для каждого звания в таблице icons (в том же порядке, что и ranks) задаётся значок,
-- который рисуется в клиенте кодом (картинки не нужны). Типы значков:
--   {type = "dot"}                          - точка (рядовой без знаков различия)
--   {type = "bar", n = 1}                   - n горизонтальных полосок (лычки)
--   {type = "chev", n = 2}                  - n нашивок-шевронов; bar = true добавляет планку снизу
--   {type = "pogon", stars = 2, gaps = 1}   - погон со звёздами (1-4); gaps: 1 - простой (младшие офицеры),
--                                              2 - с двумя линиями (старшие), 0 - залитый с крупными звёздами (генералы, 1-4)
--                                              stripe = true - погон прапорщика (поперечная планка и 1-2 звезды)
--   {type = "star5", ring = true}           - большая пятиконечная звезда; ring = true обводит её кольцом (маршал)
--   {type = "ring"}                         - кольцо
--   {type = "cross"}                        - скрещённые ножи (X)
--   {type = "arrow"}                        - стрела / торпеда
--   {type = "diamond", inner = true}        - ромб; inner = true добавляет вложенный ромб
--   {type = "star8", ring = true}           - восьмиконечная звезда; ring = true обвЫодит её кольцом
--   {type = "crown"}                        - корона
-- Если для звания значок не задан, в клиенте рисуются обычные шевроны.

-- ----- Фракции и звания -----
-- Ключ = uniqueID фракции (имя файла без "sh_"): sh_mpf.lua -> "mpf", sh_dark_knights.lua -> "dark_knights".
-- У каждой фракции своё:
--   ranks      - звания от младшего (1) к старшему;
--   icons      - значок на каждое звание (в том же порядке, что и ranks);
--   pay        - зарплата за одну выплату на каждое звание (в том же порядке);
--   leaderFrom - с какого номера звания боец считается лидером (вкладка «Ставка», права командования);
--   clearances - грифы секретности приказов для лидеров, min = номер звания, с которого приказ виден;
--   specs      - (необязательно) список специализаций: боец может иметь одну, её назначает командование
--                во вкладке «Состав» (или админ: /TabletSetSpec). Не к званию, а отдельный атрибут.
--                Каждой специализации соответствует класс Helix этой же фракции с ТАКИМ ЖЕ названием
--                (CLASS.name, см. classes/sh_sd_*.lua): планшет выставляет класс сам. Нет такого класса —
--                специализация всё равно работает, просто как отметка в планшете;
--   specIcons  - значок каждой специализации в том же порядке, что и specs:
--                {type = "cross|gear|signal|hazard|scope|shield|eye", color = "ok|warn|info|danger|text|accent|dim" или {r, g, b}};
--   theme      - (необязательно) цветовая схема интерфейса: accent = {r, g, b} — главный цвет,
--                фон и рамки подстраиваются под его оттенок; tint (0..1) — насколько они «окрашены».
--                Без theme остаётся стандартная зелёная схема.
-- ВАЖНО: в базе у бойцов хранится НОМЕР звания, поэтому при смене списка званий
-- уже существующие бойцы сохранят свой номер. При необходимости поправьте через /TabletSetRank.
ix.tablet.factions = {
	-- ===== Командование Альянса (8 званий) =====
	["cmb_cmd"] = {
		theme = {accent = {238, 78, 78}}, -- красный
		ranks = {
			"Оператор связи", "Аналитик", "Старший аналитик", "Координатор",
			"Куратор сектора", "Окружной куратор", "Администратор", "Верховный администратор"
		},
		icons = {
			{type = "dot"},                                -- 1 Оператор связи
			{type = "bar", n = 1},                         -- 2 Аналитик
			{type = "bar", n = 2},                         -- 3 Старший аналитик
			{type = "pogon", stars = 1, gaps = 1},         -- 4 Координатор
			{type = "pogon", stars = 2, gaps = 1},         -- 5 Куратор сектора
			{type = "pogon", stars = 3, gaps = 2},         -- 6 Окружной куратор
			{type = "pogon", stars = 2, gaps = 0},         -- 7 Администратор
			{type = "star5", ring = true}                  -- 8 Верховный администратор
		},
		pay = {100, 120, 140, 170, 210, 260, 330, 420},
		leaderFrom = 7, -- «Администратор» и «Верховный администратор» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Аналитики и выше", min = 2},
			{name = "Кураторы и выше", min = 5},
			{name = "Только лидеры", min = 7}
		}
	},

	-- ===== Гражданский Союз Рабочих (8 званий) =====
	["cwu"] = {
		theme = {accent = {235, 205, 50}}, -- жёлтый
		ranks = {
			"Подсобник", "Рабочий", "Старший рабочий", "Бригадир",
			"Мастер смены", "Начальник участка", "Управляющий", "Директор"
		},
		icons = {
			{type = "dot"},                                -- 1 Подсобник
			{type = "bar", n = 1},                         -- 2 Рабочий
			{type = "bar", n = 2},                         -- 3 Старший рабочий
			{type = "bar", n = 3},                         -- 4 Бригадир
			{type = "chev", n = 1},                        -- 5 Мастер смены
			{type = "chev", n = 2},                        -- 6 Начальник участка
			{type = "diamond"},                            -- 7 Управляющий
			{type = "diamond", inner = true}               -- 8 Директор
		},
		pay = {30, 35, 40, 50, 60, 75, 95, 120},
		leaderFrom = 7, -- «Управляющий» и «Директор» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Бригадиры и выше", min = 4},
			{name = "Руководство", min = 6},
			{name = "Только лидеры", min = 7}
		}
	},

	-- ===== Гражданская Оборона [MPF] (10 званий, классическая лестница MPF) =====
	["mpf"] = {
		theme = {accent = {80, 190, 255}}, -- голубой
		ranks = {
			"Рекрут [RCT]", "Юнит-05", "Юнит-04", "Юнит-03", "Юнит-02", "Юнит-01",
			"Элитный юнит [EpU]", "Офицер [OfC]", "Лидер дивизиона [DvL]", "Командир сектора [SeC]"
		},
		icons = {
			{type = "dot"},                                -- 1  Рекрут
			{type = "bar", n = 1},                         -- 2  Юнит-05
			{type = "bar", n = 2},                         -- 3  Юнит-04
			{type = "chev", n = 1},                        -- 4  Юнит-03
			{type = "chev", n = 2},                        -- 5  Юнит-02
			{type = "chev", n = 3},                        -- 6  Юнит-01
			{type = "chev", n = 3, bar = true},            -- 7  Элитный юнит
			{type = "pogon", stars = 1, gaps = 1},         -- 8  Офицер
			{type = "pogon", stars = 2, gaps = 2},         -- 9  Лидер дивизиона
			{type = "pogon", stars = 3, gaps = 0}          -- 10 Командир сектора
		},
		pay = {40, 50, 60, 70, 80, 90, 110, 140, 180, 230},
		leaderFrom = 9, -- «Лидер дивизиона» и «Командир сектора» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Юнит-03 и выше", min = 4},
			{name = "Элита и выше", min = 7},
			{name = "Офицеры и выше", min = 8},
			{name = "Только лидеры", min = 9}
		}
	},

	-- ===== Гражданская Оборона [SD] — Special Division (10 званий, как у MPF + специализации) =====
	["sd"] = {
		theme = {accent = {72, 122, 255}}, -- синий
		ranks = {
			"Рекрут [RCT]", "Юнит-05", "Юнит-04", "Юнит-03", "Юнит-02", "Юнит-01",
			"Элитный юнит [EpU]", "Офицер [OfC]", "Лидер дивизиона [DvL]", "Командир сектора [SeC]"
		},
		icons = {
			{type = "dot"},                                -- 1  Рекрут
			{type = "bar", n = 1},                         -- 2  Юнит-05
			{type = "bar", n = 2},                         -- 3  Юнит-04
			{type = "chev", n = 1},                        -- 4  Юнит-03
			{type = "chev", n = 2},                        -- 5  Юнит-02
			{type = "chev", n = 3},                        -- 6  Юнит-01
			{type = "chev", n = 3, bar = true},            -- 7  Элитный юнит
			{type = "pogon", stars = 1, gaps = 1},         -- 8  Офицер
			{type = "pogon", stars = 2, gaps = 2},         -- 9  Лидер дивизиона
			{type = "pogon", stars = 3, gaps = 0}          -- 10 Командир сектора
		},
		pay = {40, 50, 60, 70, 80, 90, 110, 140, 180, 230},
		leaderFrom = 9, -- «Лидер дивизиона» и «Командир сектора» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Юнит-03 и выше", min = 4},
			{name = "Элита и выше", min = 7},
			{name = "Офицеры и выше", min = 8},
			{name = "Только лидеры", min = 9}
		},
		-- Специализации SD: назначаются отдельно от звания (вкладка «Состав» или /TabletSetSpec).
		specs = {"Медик", "Инженер", "Связист", "Сапёр", "Снайпер", "Штурмовик", "Разведчик"},
		specIcons = {
			{type = "cross", color = "ok"},                 -- Медик
			{type = "gear", color = "warn"},                -- Инженер
			{type = "signal", color = "info"},              -- Связист
			{type = "hazard", color = "danger"},            -- Сапёр
			{type = "scope", color = "text"},               -- Снайпер
			{type = "shield", color = "accent"},            -- Штурмовик
			{type = "eye", color = {176, 130, 255}}         -- Разведчик
		}
	},

	-- ===== Сверхчеловеческий отдел патруля [OTA] (7 званий) =====
	["ota"] = {
		theme = {accent = {165, 105, 255}}, -- фиолетовый
		ranks = {
			"Солдат", "Старший солдат", "Элитный солдат", "Сержант",
			"Старший сержант", "Командир отряда", "Командующий OTA"
		},
		icons = {
			{type = "arrow"},                              -- 1 Солдат
			{type = "cross"},                              -- 2 Старший солдат
			{type = "diamond"},                            -- 3 Элитный солдат
			{type = "diamond", inner = true},              -- 4 Сержант
			{type = "star8"},                              -- 5 Старший сержант
			{type = "star8", ring = true},                 -- 6 Командир отряда
			{type = "star5", ring = true}                  -- 7 Командующий OTA
		},
		pay = {120, 140, 170, 200, 240, 300, 380},
		leaderFrom = 6, -- «Командир отряда» и «Командующий OTA» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Элита и выше", min = 3},
			{name = "Сержанты и выше", min = 4},
			{name = "Только лидеры", min = 6}
		}
	},

	-- ===== Тёмный отряд (7 званий) =====
	["dark_knights"] = {
		theme = {accent = {190, 196, 206}, tint = 0.25}, -- серебристо-серый
		ranks = {
			"Оруженосец", "Рыцарь", "Старший рыцарь", "Тёмный рыцарь",
			"Капитан отряда", "Командор", "Великий магистр"
		},
		icons = {
			{type = "ring"},                               -- 1 Оруженосец
			{type = "chev", n = 1},                        -- 2 Рыцарь
			{type = "chev", n = 2},                        -- 3 Старший рыцарь
			{type = "chev", n = 3},                        -- 4 Тёмный рыцарь
			{type = "star8"},                              -- 5 Капитан отряда
			{type = "star8", ring = true},                 -- 6 Командор
			{type = "crown"}                               -- 7 Великий магистр
		},
		pay = {60, 70, 85, 100, 130, 170, 220},
		leaderFrom = 6, -- «Командор» и «Великий магистр» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Тёмные рыцари и выше", min = 4},
			{name = "Командный состав", min = 5},
			{name = "Только лидеры", min = 6}
		}
	},

	-- ===== Сопротивление (8 званий) =====
	["rebels"] = {
		theme = {accent = {255, 150, 30}}, -- оранжевый
		ranks = {
			"Новичок", "Повстанец", "Боец", "Опытный боец",
			"Старший боец", "Командир группы", "Полевой командир", "Лидер Сопротивления"
		},
		icons = {
			{type = "dot"},                                -- 1 Новичок
			{type = "bar", n = 1},                         -- 2 Повстанец
			{type = "bar", n = 2},                         -- 3 Боец
			{type = "chev", n = 1},                        -- 4 Опытный боец
			{type = "chev", n = 2},                        -- 5 Старший боец
			{type = "chev", n = 3},                        -- 6 Командир группы
			{type = "star5"},                              -- 7 Полевой командир
			{type = "star5", ring = true}                  -- 8 Лидер Сопротивления
		},
		pay = {20, 25, 30, 40, 50, 65, 85, 110},
		leaderFrom = 7, -- «Полевой командир» и «Лидер Сопротивления» — лидеры
		clearances = {
			{name = "Для всех", min = 1},
			{name = "Опытные бойцы и выше", min = 4},
			{name = "Командиры", min = 6},
			{name = "Только лидеры", min = 7}
		}
	}
}

-- ----- Перенос номеров званий -----
-- В базе у бойцов хранится НОМЕР звания. Если вы потом меняете порядок/количество званий у фракции,
-- чтобы никого не понизило, задайте новую метку в rankLadder и таблицу переноса для этой фракции:
-- индекс = старый номер, значение = новый номер. Сработает один раз (метка хранится в базе планшета).
-- Сейчас переносить нечего: фракции новые.
ix.tablet.rankLadder = "factions_v2"

ix.tablet.rankMigration = {}

-- Карты. Картинка — вид сверху (север = верх изображения, т.е. +Y мира).
-- Положите файл в materials/tablet/maps/<карта>.png
-- mins/maxs — мировые координаты {x, y} левого-нижнего и правого-верхнего углов картинки.
-- Они посчитаны по двум известным точкам (макушка маяка и мост), масштаб около 23.96 ед. на пиксель.
-- Если mins/maxs убрать, границы возьмутся из размеров мира (game.GetWorld()), но у этой карты
-- картинка покрывает мир иначе, и маркеры уезжают.
ix.tablet.maps = {
	["rp_eirgd_map"] = {
		material = "tablet/maps/map.png",
		mins = {-15533, -12133},   -- левый нижний угол картинки (x, y)
		maxs = {15542, 13718}      -- правый верхний угол картинки (x, y)
	}
}

function ix.tablet.IsCommand(client)
	local group = client.sam_getrank and client:sam_getrank() or client:GetUserGroup()

	return ix.tablet.commandGroups[string.lower(tostring(group or ""))] == true
end

-- Лидер ли боец с таким званием во фракции fid (нужен leaderFrom в ix.tablet.factions[fid]).
function ix.tablet.IsLeader(fid, rank)
	local cfg = ix.tablet.factions[fid]

	if (!cfg or !cfg.leaderFrom) then return false end

	return (tonumber(rank) or 0) >= cfg.leaderFrom
end

-- Класс Helix, который соответствует специализации: класс этой же фракции с таким же названием
-- (CLASS.name). Возвращает таблицу класса или nil.
function ix.tablet.SpecClass(fid, spec)
	local faction = ix.faction.teams[fid]

	if (!faction or !spec) then return end

	for _, class in ipairs(ix.class.list) do
		if (class.faction == faction.index and class.name == spec) then
			return class
		end
	end
end

-- Обратное: название специализации по классу Helix (nil, если класс не из специализаций фракции).
function ix.tablet.ClassSpec(fid, class)
	local cfg = ix.tablet.factions[fid]
	local faction = ix.faction.teams[fid]

	if (cfg and cfg.specs and faction and class and class.faction == faction.index
	and table.HasValue(cfg.specs, class.name)) then
		return class.name
	end
end

ix.command.Add("TabletIssue", {
	description = "Выдать персонажу новый именной планшет (старый перестанет работать).",
	adminOnly = true,
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		local ok, err = PLUGIN:IssueTablet(target)

		if (ok) then
			return "Планшет выдан: " .. target:GetName() .. "."
		end

		return "Не удалось выдать планшет: " .. tostring(err or "нет места в инвентаре") .. "."
	end
})

-- ----- Админские команды: боец ищется по нику (можно часть ника, регистр не важен). -----
-- Ник идёт последним аргументом, поэтому кавычки при пробелах не нужны.

ix.command.Add("TabletResetAccount", {
	description = "Удалить аккаунт планшета (логин и пароль) у бойца по нику. Использование: /TabletResetAccount <ник>",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		local _, msg = PLUGIN:AdminResetAccount(client, id, entry)

		return msg
	end
})

ix.command.Add("TabletRemove", {
	description = "ПОЛНОСТЬЮ удалить бойца из планшета: аккаунт, звание, выговоры, поощрения, сообщения и записки. Использование: /TabletRemove <ник>",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		local _, msg = PLUGIN:AdminRemove(client, id, entry)

		return msg
	end
})

ix.command.Add("TabletRestore", {
	description = "Вернуть исключённого бойца в состав планшета (начнёт со звания 1). Использование: /TabletRestore <ник персонажа на сервере>",
	adminOnly = true,
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		local _, msg = PLUGIN:AdminRestore(client, target)

		return msg
	end
})

ix.command.Add("TabletSetRank", {
	description = "Установить звание бойцу (номером или названием). Использование: /TabletSetRank <звание> <ник>",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.text},
	OnRun = function(self, client, rank, name)
		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		local _, msg = PLUGIN:AdminSetRank(client, id, entry, rank)

		return msg
	end
})

ix.command.Add("TabletSetSpec", {
	description = "Назначить специализацию бойцу (номером или названием; 0 / нет — снять). Использование: /TabletSetSpec <специализация> <ник>",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.text},
	OnRun = function(self, client, spec, name)
		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		local _, msg = PLUGIN:AdminSetSpec(client, id, entry, spec)

		return msg
	end
})

local CLEAR_KINDS = {
	rep = "rep", reprimands = "rep", ["выговоры"] = "rep", ["выговор"] = "rep",
	com = "com", commends = "com", ["поощрения"] = "com", ["поощрение"] = "com",
	all = "all", ["все"] = "all"
}

ix.command.Add("TabletClearRecords", {
	description = "Очистить записи бойца: rep (выговоры), com (поощрения) или all. Использование: /TabletClearRecords <rep|com|all> <ник>",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.text},
	OnRun = function(self, client, kind, name)
		local mode = CLEAR_KINDS[string.lower(kind)]

		if (!mode) then
			return "Укажите, что очистить: rep (выговоры), com (поощрения) или all."
		end

		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		local _, msg = PLUGIN:AdminClearRecords(client, id, entry, mode)

		return msg
	end
})

ix.command.Add("TabletInfo", {
	description = "Показать данные бойца в планшете: звание, аккаунт, устройство, записи. Использование: /TabletInfo <ник>",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		local id, entry, err = PLUGIN:FindRosterByName(name, client)

		if (!id) then return err end

		for _, line in ipairs(PLUGIN:AdminInfoLines(id, entry)) do
			client:ChatPrint(line)
		end
	end
})

ix.util.Include("sv_tablet.lua")
ix.util.Include("sv_migrate.lua")
ix.util.Include("sv_payroll.lua")
ix.util.Include("sv_staff.lua")
ix.util.Include("cl_tabletnet.lua")
ix.util.Include("cl_tabletstaff.lua")

-- ВАЖНО: порядок загрузки плагина в Helix - libs/ -> items/ -> derma/ -> и только ПОТОМ sh_plugin.lua.
-- Поэтому библиотека интерфейса лежит в libs/cl_tabletui.lua (она должна быть готова до derma/cl_tablet.lua),
-- а панели - в derma/. Helix подключает их сам, вручную include'ить их здесь не нужно.