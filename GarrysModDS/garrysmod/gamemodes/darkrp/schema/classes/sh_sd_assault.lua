CLASS.name = "Штурмовик"
CLASS.description = "Боец ближнего боя. Ведёт штурм укреплений и зачистку зданий."
CLASS.faction = FACTION_SD
CLASS.isDefault = false

-- Специализация назначается только через планшет (вкладка «Состав») или админом (/TabletSetSpec, /CharSetClass),
-- поэтому самостоятельно перейти в этот класс из меню нельзя.
function CLASS:CanSwitchTo(client)
	return false
end

CLASS_SD_ASSAULT = CLASS.index
