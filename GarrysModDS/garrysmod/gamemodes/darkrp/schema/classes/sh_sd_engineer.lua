CLASS.name = "Инженер"
CLASS.description = "Технический специалист. Обслуживает оборудование, возводит и укрепляет позиции."
CLASS.faction = FACTION_SD
CLASS.isDefault = false

-- Специализация назначается только через планшет (вкладка «Состав») или админом (/TabletSetSpec, /CharSetClass),
-- поэтому самостоятельно перейти в этот класс из меню нельзя.
function CLASS:CanSwitchTo(client)
	return false
end

CLASS_SD_ENGINEER = CLASS.index
