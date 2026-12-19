# Movement prototype

A blank gray map for working on movement alone: the snappy first-person movement from
project-serotonin before its "calm feel" pass, paired with the grappling hook, and a timed ring course.

## Run it

```powershell
& "E:\Godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "E:\GitHub\cyberced21\movement-proto"
```

Or open `project.godot` in Godot 4.7 and press F5.

## Controls

| Key | Does |
| --- | --- |
| WASD, mouse | move, look |
| Shift | sprint; in the air, dash (once per jump) |
| Space | jump; at a ledge while pushing forward, mantle; on a wall, kick off |
| Ctrl / C | crouch; while sprinting, slide (jump out of it to keep the speed) |
| Right mouse / G | grappling hook: hold to reel, let go to fly on, Space to kick off the rope |
| 1 / 2 / 3 | Proving Lane / Gauntlet / ring course |
| R | start the current place over |
| F | back to the last checkpoint |
| H | hide / show the help |
| Esc | free the mouse (click to capture) |

The crosshair turns orange when the hook can reach what you're looking at (25 m).

## The Proving Grounds (you start here)

An original training course over a pit. Blue walls are for running on and orange blocks are for hooking.

- **1: the Proving Lane.** Seven bays teach one move each, with a sign: jump, mantle, slide,
  wall-run, wall to wall, air dash, the hook (up a wall, then a swing). Fall and you're back at
  the start of the furthest bay you reached.
- **2: the Gauntlet.** Every move in one timed run through 10 rings, best time kept.
- **3: the ring course** below.

## The ring course

Twelve rings, timed from ring 1 to the finish. The best time is kept in `user://best.cfg`.
The route goes up the stairs, hooks up the tower, swings under the floating blocks, lands on the
big pillar and slides down the ramp. Then it runs the wall corridor (rings high on alternate walls),
dashes over the gap, swings under the long beam and finishes by the start. Around it are 70
random blocks, towers, wall pairs, floating blocks and ramps for free play.

## Where the code came from

- `scripts/player.gd`: project-serotonin `scripts/player.gd` at `ca9d2e0` (2026-10-27, just
  before "Calm feel 1"). It has walk 4.5, sprint 7, near-instant start and stop, bunny hops,
  slide cancels, air dash, wall run and mantle. Everything that isn't moving is cut: tools,
  gathering, fishing, water, saves and settings. The changes are hook support (no heavier fall on
  the rope, rope steering, the rope's 28 m/s speed cap, no wall run or dash while hooked) and a
  plain camera instead of the game's ShakeCamera.
- `scripts/grapple.gd`: project-serotonin `scripts/grapple.gd` at `3fb3f87`, without its sound
  calls (they used the game's Sfx and fishing stand-ins), on from the start.
- `audio/`: the old wind, slide and mantle sounds; `shaders/speed_lines.gdshader`, the old speed lines.
- `scripts/main.gd` (map, HUD, inputs, areas), `scripts/course.gd` (rings, timer),
  `scripts/proving.gd` (the Proving Grounds): new.

## Test

```powershell
& "E:\Godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "E:\GitHub\cyberced21\movement-proto" -s res://tools/smoke_test.gd
```

Tuning lives in the `@export` values at the top of `scripts/player.gd` and the constants at the
top of `scripts/grapple.gd`.
