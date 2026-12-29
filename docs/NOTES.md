# Disorder - Probe: notes

## Agreed (user, 2026-12-22)

- One host addon with a large window, a tab per probe on the left. Each probe has its own space and saved data.
- Its own window, not a page in the game's Options, so it can stay open beside the map.
- Every probe has a switch, off by default, applied on `/reload`. The game blames a blocked action on an addon, not a
  file, so an off probe must have no events or hooks.
- A probe's error shows in its own tab and doesn't stop the others.
- Item Manager keeps its own debug addon.

## Adding a probe

1. Add `Probes/Name.lua` and a line for it in the `.toc`. A `/reload` picks up both.
2. In it, `local _, ns = ...` and `ns.Register({ id, title, start, build, refresh, maxLog })`. Only `id`, `title` and
   `start` are needed. `id` is its key in the save, so don't change it later.
3. The file runs even when the probe is off: events and hooks go in `start(probe)`, never at the top level.

What a probe gets:

- `probe.db`: its own saved table. `probe.db.log` holds the logs.
- `probe:Log(kind, entry)`: adds the time, the character and whether you're in combat. Each kind keeps its newest 300, or `maxLog`.
- `probe:On(event, handler)`, `probe:After(seconds, f)`: errors are caught. Wrap hooks in `probe:Guard(f, ...)`.
- `build(probe, panel)` once, when the tab is first opened; `refresh(probe)` to draw; `probe:Refresh()` asks for a draw.
- `ns.Table(parent, columns)`: a scrolling table.

Saved data is written on `/reload` or logout, to `SavedVariables/Disorder_Probe.lua`: `probes.<id>.log.<kind>`.

## Quests

For a planned quest log that groups quests by destination and shows a quest when you click its map pin.

1. **Can a pin click be tied to its quest without touching Blizzard's map?** `GLOBAL_MOUSE_DOWN` and `GetMouseFoci`
   give the pin under the cursor, with no hooks. Kind `click`, with who owns the icon, Blizzard or Questie. The clicked
   quest lights up in the tab, as it would in the real panel. If this doesn't work, the next thing to try is
   `HookScript("OnMouseUp")` on the pins; the map sets their scripts only once, when a pin is created.
2. **Is any action blocked?** Kind `blocked`, from any addon.
3. **Where is each quest placed?** `GetQuestUiMapID(id)` is the next stop, `GetQuestUiMapID(id, true)` skips stops along
   the way. Kind `changed` when either moves or the quest is finished.
4. **Does a finished quest's place match its turn-in zone?** Kind `turnin` has the last known place and where you stood.

Results, first session (2026-12-23, probe 0.1.0):

- 27 clicks on Blizzard pins, all out of combat, all tied to the right quest: the game's focus changed to match each
  time. So the no-hook way works out of combat. In combat is still untested.
- No blocked actions.
- 21 turn-ins, all in Mount Hyjal. The 20 with a known place matched, but none of those quests changed zone when
  finished, so a turn-in in another zone is still untested. The other was turned in before the probe had read it.
- A quest can have several places: The Love Potion flipped between Ashenvale and Tanaris four times in ten seconds,
  while the map was being clicked through. Perhaps it follows the map on show; `changed` now records that map. A quest log
  grouped by this must hold a quest still, not move it on every read.
- Next stop and destination were the same in every logged entry.

Results, second session (2026-12-23, probe 0.1.1, with OpenMap 0.8.19.2 and Questie on):

- Two clicks in combat, both on Blizzard pins, both tied to the right quest, no blocked actions. The user says it
  didn't work well, so this isn't a clean result.
- OpenMap, from its source: in a fight it covers Blizzard's map with its own view (`Map/OwnView.lua`) and draws your
  quests as its own icons (`Map/Quests.lua`). Out of combat it does the same for quests outside the zone Blizzard's map
  is on. A click zooms to the quest, and focuses it only if it's tracked, or if "Highlight quest in log on click" is
  on; off by default. The probe doesn't recognise these icons yet.
- The Love Potion's place does follow the map on show: Tanaris with Tanaris open, Ashenvale with Kalimdor open.

Results, third session (2026-12-23, OpenMap off, Questie on):

- 13 clicks in combat on Blizzard pins, across six zone maps, all tied to the right quest; focus followed each time.
  No blocked actions. So the no-hook way works in combat, and OpenMap is the likely cause of the trouble before.
- 5 clicks in combat landed on Questie icons, on the world map, four of them on one turn-in icon. The probe gets the
  quest from those too, but Questie doesn't focus it.
- Still open: a finished quest whose turn-in is in another zone.

Wanted workflow (user, 2026-12-23): click a quest pin and its quest text opens, the other pins stay visible, and the
clicked pin is brighter. Today it takes a click on the pin, then on the log entry, then Back to see the other pins.

- `/console scrollToLogQuest 1` turns on Blizzard's own scroll to a quest when its pin is pointed at. Works (user).
- Blizzard's quest details can't do this: showing them sets the map's focused quest, and `QuestDataProviderMixin:
  ShouldShowQuest` then hides every other quest's pin. So clicking the log entry for the user, as Questie's tracker
  button does, isn't enough. It needs a panel of our own.

Known before this probe, from Blizzard's source (Gethe/wow-ui-source, branch `forever`) and QuestSortProbe's save:

- Clicking a quest pin only focuses the quest (`POIButtonMixin:OnClick`).
- `QuestMapFrame_OpenToQuestDetails` called from an addon taints the map, per comments in Questie 12.22.0
  (`TrackerUtils.lua`). Not tested by us.
- 43 quests seen in November: 38 had a place, 13 of those at some point outside their log header.
