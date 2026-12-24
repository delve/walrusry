# walrusry

A party-based RPG with mixed turn-based and real-time combat, inspired by the
systems of Wizardry 8. Right now it is a tech demo with plain shapes: ten rooms
off a central hallway, each built to show some of the rules.

**[docs/rules.md](docs/rules.md) documents every rule.**

## Play

Open the folder in [Godot 4.8](https://godotengine.org/download) and press F5.

| Key | Does |
| --- | --- |
| W A S D, Q E, Shift | Move, turn, run |
| Right mouse drag | Turn, or look around while the clock is stopped |
| Space | The main button: attack first, play the round, interrupt, or finish moving |
| 1 to 8 | Choose a character |
| K | Characters: spend points while exploring |
| V | Widen the next area power (Channelers from level 4) |
| Click an enemy, F, G, C | Attack it, attack the best target, defend, use a power |
| While aiming a cone or line | Move the mouse to turn, click to choose, right click or Esc to cancel |
| [ and ] | Spend fewer or more turns on moving the party |
| R | Rolling combat: rounds don't stop for orders |
| T, Tab, mouse wheel | Playback speed, overhead view, overhead zoom |

You start by making a party: pick a ready-made one and a level, change anyone you
like, and press Start. Try the wall and the hunters in the Luring room to see how
differently two parties play the same fight.

### The rooms

From the start, with the hall ahead of you:

| On the left | Shows | On the right | Shows |
| --- | --- | --- | --- |
| Sneaking | Noise, sight cones, attacks from behind | Practice range | Weapon ranges, cover, zones, area powers |
| Cover | Low walls and pillars | Quiet hunters | Ambushes around corners and from behind |
| Luring | Bunching a pack for a blast | Deafened | A shriek that hides footsteps |
| Flankers | Facing and zones | Unseen | Invisible creatures and Scan |
| Guards | Calling for help, leashes, healing | Apex | A hunter that never gives up |

"Reset all rooms" puts everything back. `data/arena.json` holds the map.

## Code

- `data/`: origins, classes, skills, ready-made parties, weapons, powers, creatures, the map and every
  tunable number. Changing the genre or the balance starts here.
- `core/`: the rules and the simulation. It never touches the scene tree.
  `battle.gd` is the place to start, and `senses.gd` decides who sees and hears
  whom. `character.gd` is the character sheet, and `member.gd` is that character
  in the field.
- `ui/`: drawing, input and the HUD.
- `tests/`: rule checks that run without a window:

```
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
godot --headless --path . --script tests/run_tests.gd -- lured
```
