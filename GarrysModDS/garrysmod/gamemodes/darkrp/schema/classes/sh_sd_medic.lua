CLASS.name = "Медик"
CLASS.description = "Боец медицинской поддержки. Оказывает помощь раненым и выводит их из-под огня."
CLASS.faction = FACTION_SD
CLASS.isDefault = false

-- Специализация назначается только через планшет (вкладка «Состав») или админом (/TabletSetSpec, /CharSetClass),
-- поэтому самостоятельно перейти в этот класс из меню нельзя.
function CLASS:CanSwitchTo(client)
	return false
end

CLASS_SD_MEDIC = CLASS.index
