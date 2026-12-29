# Disorder - Probe

A WoW: Forever addon for development: one home for probes, small tests of what the game does. Each probe is a file with
its own tab, switch, logs and saved data. Lua, no build step: the game loads this folder as
`Interface/AddOns/Disorder_Probe`. One of the Disorder family of addons.

## Read first

- `docs/NOTES.md`: the design, how to add a probe, and what each probe asks.
- `docs/TODO.md`: what's next, and the backlog of probes to move here.

## How we work

1. Build or change something only on a clear yes to that proposal. A "yes" may be answering a different question, and
   "thoughts?" means discuss.
2. Agree on the design first and build in a later turn. After any disagreement, check we're aligned before asking to
   build.
3. The user judges look, feel and behaviour. On technical choices, recommend one with a short reason.
4. Only the game confirms a change: the user tries it after a `/reload`, which picks up everything, new files included.
   Never say a restart is needed.
5. Look before asking: the user's screenshots are the newest files in the game's `Screenshots/` folder, and saves are in
   `WTF/Account/<account>/SavedVariables/`, written on `/reload` or logout. Both are beside `Interface/`, in
   `~/Games/World of Warcraft/_forever_/`.
6. Text in the addon says only what was agreed: no parentheticals, no extra detail, and no advice on what players should
   do with their things unless the user asked for it.
7. Say only what you've seen or run. A test of new behaviour must fail without the change.
8. Commit and push only when the user says so. Nothing committed names the user's characters or account.
9. Findings and decisions go in the notes and open items in the to-do list, as part of the work.

## Checks

Run from this folder after every change: `sh dev/check_globals.sh`, `lua dev/host_check.lua`.
