# Design notes

Why the rules are the way they are. [rules.md](rules.md) says how the game
plays, and it is right wherever the two differ. The rules are original, inspired
by Wizardry 8, and don't copy its formulas.

## Principles

- **Ambushes should hurt.**
- **A race's gimmick supports a way to play.** Different races should invite
  different actions or styles.
- **Races needn't be equally good everywhere.** Not every one has to be equally
  playable in every style or situation.
- **Nothing relies on hitting your own party.** Friendly fire is a risk to manage,
  never a tactic that a race or class is built on.
- **Maps are large.** A playable map is usually much larger than 50 m, so judge
  sight, hearing, scent and lure distances against that.

## Four choices that shape combat

Delve made these on 2026-12-23, before the first version was built.

### 1. When you give orders

**Chosen:** everyone at the start of the round, plus one interrupt per round that
the player triggers. It becomes available once half the party has gone, and that
share is configurable. It is there to allow some flexibility.

After an interrupt, enemies next in line still act, and play pauses at the next
character's turn. The player can give new orders to any or all of the characters
still to act, and unchanged orders stand. Enemies then work out their moves
again as usual.

**Turned down:**

- Orders only at the start of the round. This rewards planning and plays out
  quickly, but leaves no way to react.
- Orders as each character's turn comes. This gives more control, but is slower
  with eight characters.

### 2. Damage from your own blasts

**Chosen:** configurable, starting with friendly fire at 80% strength. It is a game
option for now and may later become part of the difficulty setting.

**Turned down** as the fixed rule:

- Full damage to the party, which makes positioning and luring matter most.
- Damage to enemies only, which is more forgiving.
- Half damage to the party.

### 3. Formation

**Chosen:** five zones, with fixed positions inside each. Every position in a zone
counts as the same range from a target. Any zone holds up to three characters.

That puts a hard cap on party size, which is fine. It might be rethought later,
but too big a party becomes a different kind of problem.

**Turned down:**

- Free placement on a small grid, which is more tactical but more to manage.
- Preset formations only, which is the simplest.

Range and cover are measured by zone, not from the middle of the party, so
formation matters without special rules for it.

### 4. Creatures leaving combat

**Chosen:** all three options, depending on the kind of creature:

- Search for a while, then go home.
- Chase until the trail is completely lost.
- Never give up.

A guard might give up quickly to return to its post, while a local apex predator
chases you to the edge of the map.

Creatures that give up heal quickly, so that chipping away at them by hitting and
running doesn't work. Isolating a target and taking it down, the way wolves hunt,
should be a very viable tactic.

**Turned down:** using any one of the three for every creature.

## Two choices that shape characters

Delve made these on 2026-12-24, before the first version of the character system
was built.

### 1. What a class is

**Chosen:** a job in the formation. Each class changes how the party uses space,
such as holding a zone, fighting on the move, controlling sight lines or bunching
enemies up.

**Turned down:**

- Traditional archetypes, such as soldier, scout, healer and caster.
- No classes, only skills.

### 2. How skills grow

**Chosen:** by use, plus points to spend at each level. Wizardry 8 does this too.
To stop grinding, use only counts against enemies that are hunting the party, and
there is a limit on how much a skill can gain that way in one fight.

Skills belong to the character rather than the class, which leaves room for
changing class later.

**Turned down:**

- Points only.
- Use only.

## What each zone is typically for

| Zone | Typical use |
| --- | --- |
| Front | Tough close fighters |
| Left and right | Guarding the flanks |
| Rear | Guarding against being surrounded |
| Center | Fragile characters with longer-range attacks |

## What the test arena has to prove

- Switching between exploring, turn-based and rolling combat feels smooth and
  never moves anyone.
- Steering eight characters as one unit is easy, even in tight spaces.
- Luring a group around a corner into one blast is reliable enough to plan and
  satisfying to pull off.
- Cover and facing change what you decide to do, not only the numbers.
- A flanker reaching the rear is a real threat that you can see coming.

The first three kinds of creature were each made to test part of this:

| Kind | Tests |
| --- | --- |
| Rusher | Luring and area damage. It ignores the risk of area damage on purpose. Smarter creatures that spread out can come later as a counter. |
| Shooter | Cover |
| Flanker | Formation and facing |

## Show the odds

Every attack is one percentage roll, and the game shows the chance before you
confirm.

## Why one-shot protection has a threshold

[One-shot protection](rules.md#decided-not-built-yet) stops at the one-shot
protection threshold so that staying at low health remains a real risk. Some
players like high risks, and there should be classes or effects that reward them.

Always use the terms "one-shot protection" and "one-shot protection threshold" for
this. Spells and equipment may change how it works, so the wording has to stay
consistent.

## Keep names generic in the code

The rules and the code use neutral words such as "power", "accuracy" and "armour".
A genre supplies the names, weapons and creatures as data, so it can be swapped
without changing the rules.
