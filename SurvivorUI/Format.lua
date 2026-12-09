-- Survivor UI - Copyright (C) 2026 morderous - GPL-3.0 - github.com/morderous/survivor-ui
-- Survivor UI: small helpers many files share, each file keeping its own local
-- of the same name (local Field = SurvivorUI_Field).

if SurvivorUI_Standby then return end

function SurvivorUI_DB()
	SurvivorUIDB = SurvivorUIDB or {}
	return SurvivorUIDB
end

function SurvivorUI_Num(value)
	return tonumber(value) or 0
end

-- A list entry's field, by name or by place.
function SurvivorUI_Field(entry, name, index)
	if entry[name] ~= nil then
		return entry[name]
	end
	return entry[index]
end

-- A big number as the whole addon writes it (SurvivorUI_Abbrev): 4.9k, 1.11M, 9.27B.
function SurvivorUI_Short(value)
	if SurvivorUI_Abbrev then
		return SurvivorUI_Abbrev(value)
	end
	return tostring(math.floor((tonumber(value) or 0) + 0.5))
end

-- Unlike SurvivorUI_Short, rounds the number itself when SurvivorUI_Abbrev
-- returns nil or false too.
function SurvivorUI_ShortOrRound(value)
	return SurvivorUI_Abbrev and SurvivorUI_Abbrev(value) or tostring(math.floor(SurvivorUI_Num(value) + 0.5))
end
