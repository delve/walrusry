# walrusry

A party-based RPG with mixed turn-based and real-time combat, inspired by the
systems of Wizardry 8. Right now it is a combat arena: plain shapes, a party of
eight and four kinds of creature, built to find out whether the combat is fun.

## Play

Open the folder in [Godot 4.8](https://godotengine.org/download) and press F5.

| Key | Does |
| --- | --- |
| W A S D, Q E, Shift | Move, turn, run |
| Right mouse drag | Turn, or look around while the clock is stopped |
| Space | The main button: attack first, play the round, interrupt, or finish moving |
| 1 to 8 | Choose a character |
| Click an enemy, F, G, C | Attack it, attack the best target, defend, use a power |
| [ and ] | Spend fewer or more turns on moving the party |
| R | Rolling combat: rounds don't stop for orders |
| T, Tab, mouse wheel | Playback speed, overhead view, overhead zoom |

## Code

- `data/`: characters, weapons, powers, creatures, the arena map and every
  tunable number. Changing the genre or the balance starts here.
- `core/`: the rules and the simulation. It never touches the scene tree.
  `battle.gd` is the place to start.
- `ui/`: drawing, input and the HUD.
- `tests/`: rule checks that run without a window:

```
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
```
