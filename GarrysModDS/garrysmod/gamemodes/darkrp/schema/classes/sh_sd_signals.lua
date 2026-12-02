CLASS.name = "Связист"
CLASS.description = "Специалист по связи. Поддерживает каналы связи подразделения и работает с аппаратурой."
CLASS.faction = FACTION_SD
CLASS.isDefault = false

-- Специализация назначается только через планшет (вкладка «Состав») или админом (/TabletSetSpec, /CharSetClass),
-- поэтому самостоятельно перейти в этот класс из меню нельзя.
function CLASS:CanSwitchTo(client)
	return false
end

CLASS_SD_SIGNALS = CLASS.index
