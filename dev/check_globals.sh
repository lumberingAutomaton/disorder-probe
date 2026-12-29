#!/bin/sh
# Fail if any addon file reads or writes a global that isn't a known WoW API, Lua library or the addon's own.
# Catches a local declared below the function that uses it. Usage: sh dev/check_globals.sh (from the addon folder).
# Add new legitimate names to ALLOWED.
ALLOWED="ipairs type tostring math table time date xpcall setmetatable debugstack CreateFrame UIParent C_Timer
InCombatLockdown UnitGUID SlashCmdList SLASH_DISORDERPROBE1 Disorder_ProbeDB C_QuestLog C_Map C_SuperTrack GetQuestUiMapID
GetMouseFoci GetRealZoneText WorldMapFrame"
status=0
for f in *.lua Probes/*.lua; do
	luac -p "$f" || { status=1; continue; }
	for name in $(luac -p -l "$f" | grep -E '(GET|SET)TABUP.*_ENV' | grep -oE '"[A-Za-z_][A-Za-z_0-9]*"' | tr -d '"' | sort -u); do
		case " $(echo $ALLOWED) " in
			*" $name "*) ;;
			*) echo "$f: unexpected global '$name'"; status=1 ;;
		esac
	done
done
[ $status -eq 0 ] && echo "globals OK"
exit $status
