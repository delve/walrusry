# walrusry

A party-based RPG with mixed turn-based and real-time combat, inspired by the
systems of Wizardry 8. Right now it is a tech demo with plain shapes: ten separate
rooms, each built to show some of the rules.

**[docs/rules.md](docs/rules.md) documents every rule.**
[docs/design-notes.md](docs/design-notes.md) explains the reasons behind them.
[docs/proposals/](docs/proposals/) holds designs that aren't approved yet.
[docs/plan.md](docs/plan.md) has the goals and the steps to get there.

## Play

Open the folder in [Godot 4.8](https://godotengine.org/download) and press F5.

| Key | Does |
| --- | --- |
| W A S D, Q E, Shift | Move, turn, run |
| Right mouse drag | Turn, or look around while the clock is stopped |
| Space | The main button: attack first, play the round, interrupt, or finish moving |
| 1 to 8 | Choose a character |
| Click an enemy, F, G, C | Attack it, attack the best target, defend, use a power |
| While aiming a cone or line | Move the mouse to turn, click to choose, right click or Esc to cancel |
| [ and ] | Spend fewer or more turns on moving the party |
| R | Rolling combat: rounds don't stop for orders |
| T, Tab, mouse wheel | Playback speed, overhead view, overhead zoom |

### The rooms

You start in a hub with ten teleporters. Step onto one to enter its room, and onto
the one behind you there to come back. The rooms are separate places, so nothing
you do in one reaches another.

| On the left | Shows | On the right | Shows |
| --- | --- | --- | --- |
| Sneaking | Noise, sight cones, attacks from behind | Practice range | Weapon ranges, cover, zones, area powers |
| Cover | Low walls and pillars | Quiet hunters | Ambushes around corners and from behind |
| Luring | Bunching a pack for a blast | Deafened | A shriek that hides footsteps |
| Flankers | Facing and zones | Unseen | Invisible creatures and Scan |
| Guards | Calling for help, leashes, healing | Apex | A hunter that never gives up |

Each room is 60 x 60 m. Except on the practice range, you arrive at least 28 m from
the nearest enemy. That leaves space to walk in and out of ranges as long as 20 m.

Coming back to the hub resets every room and your party, as "Reset all rooms" does. `data/arena.json` holds the rooms.

## Code

- `data/`: characters, weapons, powers, creatures, the rooms and every
  tunable number. Changing the genre or the balance starts here.
- `core/`: the rules and the simulation. It never touches the scene tree.
  `battle.gd` is the place to start, `room.gd` is one separate place, `senses.gd` decides who sees and hears
  whom, and `targeting.gd` decides who enemies go for.
- `ui/`: drawing, input and the HUD.
- `tests/`: rule checks that run without a window:

```
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
godot --headless --path . --script tests/run_tests.gd -- lured
```
