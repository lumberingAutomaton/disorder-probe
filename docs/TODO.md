# Disorder - Probe: TODO

As of v0.1.1, 2026-12-23. 0.1.0 worked in game; results are in `NOTES.md`.

## Quests probe, to do in game

- Finish a quest whose turn-in is in another zone, and turn it in.
- Open the map with a quest that's far away, to see next stop against destination.

## Backlog: checklist window

Agreed (user, 2026-12-22). Build after the first Quests test, before the next probe.

- A small floating window, separate from the main one, movable, remembers its position. Lists the steps to do in game
  for each probe that's on.
- Steps are declared in the probe's file. Only the user ticks them, never the probe: comparing ticks with the log
  shows whether a step was skipped or the probe missed it.
- A tick saves with its time, in the probe's saved data, and can be unticked. Ticks survive `/reload`; a step whose
  wording changes comes back unticked.
- Each step has a note box, for what the log can't see. Notes save with the tick.
- Probe steps only. Each addon's own to-do list stays in its `docs/TODO.md`.

## Backlog: probes to move here

- **IOU's `Probe.lua`** (`../disorder-iou`): records trades, mail and auction postings. Still running and saving to
  `Disorder_IOUDB.probe`; the next parts of IOU, trades and mail with anyone, are to be designed on it. It borrows
  IOU's `ns.PlayerName`, so it needs its own. Take it out of IOU's `.toc` and save when it moves.
- **QuestSortProbe** (`../QuestSortProbe`): records quest tracker order, quest events and zones, for Quest Tracker.
  Unhooked since 2026-11-26, no git. Its findings are in Quest Tracker's `NOTES.md`. Move it only if one of the open
  items there needs it, otherwise delete it along with its save.

Not moving: Item Manager's debug addon, which is its own thing.
