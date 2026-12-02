CLASS.name = "Разведчик"
CLASS.description = "Боец разведки. Скрытно наблюдает за противником и собирает сведения."
CLASS.faction = FACTION_SD
CLASS.isDefault = false

-- Специализация назначается только через планшет (вкладка «Состав») или админом (/TabletSetSpec, /CharSetClass),
-- поэтому самостоятельно перейти в этот класс из меню нельзя.
function CLASS:CanSwitchTo(client)
	return false
end

CLASS_SD_RECON = CLASS.index
