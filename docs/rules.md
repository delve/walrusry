# Rules

This is the reference for how the game plays. When a rule changes, change it
here in the same commit. Numbers are starting points for tuning. They live in
`data/`, mostly in `data/rules.json`, under the names shown in `code style`.

**Contents:** [Time](#time) · [Moving](#moving) · [Rooms](#rooms-and-teleporters) · [Formation](#formation-and-facing) ·
[Range](#range) · [Attacks](#attacks) · [Cover](#cover) · [Powers](#powers) ·
[Sight and sound](#sight-and-sound) · [Starting and ending combat](#starting-and-ending-combat) ·
[Ambushes](#ambushes) · [Target acquisition](#target-acquisition) ·
[Creatures](#creatures) · [Not built yet](#decided-not-built-yet) ·
[Later](#set-aside-for-later)

## Time

- Exploring happens in real time. Combat happens in rounds, in the same space:
  nobody is moved when it starts or ends.
- At the start of a round the clock stops. You give each character an order and
  may give the party a move.
- Turns then play out by initiative, fastest first. Initiative is speed plus a
  roll of 1 to 10 (`initiative_die`), rolled every round.
- **Interrupt.** Once per round, after half the party has gone
  (`interrupt_after`), you can interrupt. Enemies next in line still act. Play
  then stops at the next character's turn, and you can change the orders of
  everyone still to act. Orders you leave alone stand.
- **Rolling combat.** You can switch this on or off at any time. Rounds follow
  each other without stopping, and characters repeat their attacks until you
  give them other orders.

## Moving

- The party moves like one person. Only a small footprint, 0.8 m wide
  (`party_footprint`, a radius), touches walls, and it slides along walls,
  corners and creatures.
- Enemies are kept outside the full formation, a circle 3 m wide
  (`party_radius`), so they can surround you and block your way.
- In combat the party gets one move per round, up to 15 m (`full_move`). Its
  place in the turn order is the average initiative of the standing characters.
- No character acts before the party has moved. Those faster than the move take
  their turns right after it. Enemies that are faster still go first.
- Moving costs turns. A full move costs every character their turn, and a
  shorter one costs proportionally fewer, slowest characters first.
- You choose the greatest distance when giving orders and steer when the party's
  turn comes. Steering isn't timed and turning is free. The party turns to
  where the camera looks as soon as it starts to move. If you stop short,
  the characters whose turns weren't needed get them back.
- In rolling combat you steer live, and characters lose turns as the distance
  adds up. There is no separate move, so characters may already have acted.

## Rooms and teleporters

- Each test room is a separate place with its own walls and creatures. Only the
  room the party is in is played. Sight, sound, calls for help, lures and scents
  never reach another room, whatever their range.
- Stepping onto a teleporter takes the party to another room at once. It has to
  step off a teleporter and back on to use it again.
- Teleporters only work while exploring, so they are no way out of a fight. They
  do shake off hunters who haven't caught up yet.
- Going back to the hub is a full reset, the same as "Reset all rooms". Every
  creature is alive and at its post, and the party is unhurt, rested, free of
  effects and in its starting formation.
- Clearing a room ends the fight at once.

## Formation and facing

- There are five zones: front, left, right, rear and center. Each holds up to
  three characters (`zone_capacity`), which caps the party at 15.
- Which zone faces an enemy depends on where the enemy stands and which way the
  party is turned.
- Near a wall the characters squeeze closer together.
- Changing zones in combat uses the character's turn. Swapping with someone in a
  full zone uses both turns. It is free while exploring.

## Range

Range is measured by zone: everyone in a zone is equally far from a target. The
zone nearest the target counts as closest, its two neighbours and the center as
one step back, and the far side as two. If everyone in a zone is down, it no
longer shields the zones behind it.

| Range | Reaches | Against an enemy pressed against the front |
| --- | --- | --- |
| Close | 1.5 m | Front only |
| Reach | 3 m | Front, sides and center |
| Thrown | 15 m | Any zone |
| Long | 40 m | Any zone |

Creatures follow the same rules when they attack the party.

## Attacks

- Chance to hit is 50 + accuracy − defence, plus the modifiers below, and always
  between 5% and 95%.
- Hitting a creature from behind gives +20 (`behind_bonus`). Attacking a
  defending target gives −20 (`defend_bonus`). Cover also lowers the chance.
- Damage is the weapon's roll minus armour, and at least 1.
- A character whose target is out of reach waits, and attacks if it comes within
  reach later in the round. Otherwise they defend.
- A character at 0 health is down. Anyone down gets up with 1 health when combat
  ends. Health and energy recover while exploring.

## Cover

The game checks whether the target's head, chest and legs can be seen.

| Points in view | Chance to hit | Damage from a blast |
| --- | --- | --- |
| 3 | No change | Full |
| 2 | −20 | 80% |
| 1 | −40 | 60% |
| 0 | Can't be attacked | None |

Lines are drawn from and to each zone, so part of the party can be exposed at a
corner while the rest is safe.

## Powers

- Powers cost energy, which only recovers while exploring.
- **Blast** hits a circle around a point, **cone** spreads out from the
  character, and **line** hits everything along a straight path. The area is
  shown before you confirm. It goes off on the character's turn, so creatures
  may have moved by then.
- Cones and lines are aimed with the camera, straight down its middle. Blasts go
  exactly where you point. Neither snaps to targets: everyone who would be hit is
  highlighted, except creatures the party can't see.
- Walls stop area damage and partial cover reduces it.
- **Friendly fire.** Your own blasts hurt the party at 80% strength
  (`friendly_fire`). Cones and lines never hurt the party.
  This is a game option and may become part of difficulty.
- Healing and Scan also work while exploring.

## Sight and sound

The party is always sensed as **one person** standing where the camera is, never
as the characters at its edges.

**Creatures sensing the party**

- They see in a 120 degree cone, up to their own sight distance, with a clear
  line. While hunting they look all around, and half as far again
  (`hunting_sight`).
- They hear the party within the distances below.

| The party is | In the open | Through a wall |
| --- | --- | --- |
| Standing still | 2 m | 1 m |
| Walking | 5 m | 2.5 m |
| Running | 11 m | 5.5 m |
| Fighting | 13 m | 6.5 m |

**The party sensing creatures**

- It sees what is ahead, in a 100 degree view (`party_view_degrees`), with a
  clear line.
- It hears creatures that are moving, up to each kind's `noise` distance: the
  full distance while they hunt and half otherwise. The map marks creatures you
  can only hear with a yellow ring.

**What changes this**

- **Walls** halve how far sound carries (`wall_muffling`), in both directions.
  Low cover doesn't.
- **Quiet** creatures (`quiet`) are never heard.
- **Invisible** creatures (`invisible`) can't be seen or attacked directly unless
  a special effect such as Scan reveals them. Area damage still hits them.
- **Deafened.** Some skills deafen the party for a while. Every creature then
  counts as silent.

Effects on the whole party run in seconds, and a round counts as 6
(`seconds_per_round`).

## Starting and ending combat

- A creature that notices the party, or is attacked, hunts it in real time and
  alerts its group within 14 m (`alert_radius`). The "!" over it never shows
  through walls.
- Combat starts when:
  - the party sees a creature that is hunting it;
  - a hunter it can't see gets within striking distance with a clear line: 6 m
    (`ambush_distance`), or 12 m for ranged creatures;
  - you choose to attack first.
- Combat ends at once when no enemy is left in the fight.
- If all that are left are on their way home, it ends after they have been leaving
  for two full rounds (`calm_rounds`). If one of them hunts the party again, the
  count starts over.
- So the end of combat always means that nothing is hunting the party.

## Ambushes

Combat starts with an ambush when a hunter gets to the party undetected:

1. **From out of sight.** It is within striking distance, the party can't see it
   because it is outside the view or invisible, and the party hasn't heard it in
   the last 2 seconds (`party_memory_seconds`).
2. **At close range.** It is silent and comes into view within 6 m
   (`discovery_distance`), for example around a corner. It doesn't count if you
   saw it in the last 2 seconds.

A creature is silent if it is quiet, or if the party is deafened.

In an ambush the fastest half of the hunting enemies (`ambush_share`), rounded
up, each take a free turn before round 1. At least three do (`ambush_minimum`),
or all of them if there are fewer. Nobody in the party can act or move until the
free turns are over.

## Target acquisition

One module, `core/targeting.gd`, decides who or what each enemy goes for. The
behaviours below (`rush`, `flank`, `shoot`) only decide how it gets there. Nothing
else picks targets for creatures.

**Draws.** Anything that pulls enemies toward it is a draw. The strongest one
that affects an enemy wins.

| Draw | Strength | Pulls toward | Lasts | Affects |
| --- | --- | --- | --- | --- |
| Challenge | Strongest | The challenger | One round: each enemy's next turn | Hunters within 8 m when it is made |
| Pheromone lure | Middle | The spot where it landed | 3 rounds, not counting the one it is thrown in | Living hunters within 12 m |
| Scent | Weakest | The zone of whoever has it | Always, while that character stands | Living hunters that rush |

Strengths, durations and distances are under `draws` in `data/rules.json`. Nothing
in the game makes a draw yet: Challenge comes with the classes, and lures and
scent with the Fenn. Creatures count as living unless `living` is false.

**Choosing.** An enemy that is hunting and knows where the party is looks again
at the start of each round and of its own turn. It takes the first of these that
applies:

1. **The strongest draw that affects it.** Of several equally strong ones it goes
   for the closest, and stays with it. It only compares them again when a new one
   appears or the one it chose is gone.
2. **Its last challenger,** if that character is still standing. When a Challenge ends
   and nothing else draws the enemy, it stays on the challenger.
3. **Its current target,** as long as it can still attack it. So it only changes when
   the target goes down or gets out of reach, or when a draw takes over.
4. **Its usual choice:** a random character it can attack. Without a ranged attack it
   only picks from the nearest zone.

An enemy whose Challenge ends while a lure or a scent is active goes to that
instead, and forgets the challenger. The same happens when a lure runs out near
someone with a scent.

**Acting on it**

- An enemy walks round the formation to reach its target's zone. If something
  blocks the way, it gets as close as it can.
- If it can't attack a draw or its last challenger this turn, it attacks someone it
  can reach, and keeps going for the same target next turn.
- An enemy drawn to a lure goes to that spot and stays there. It drops its old
  target, attacks the closest character in range from there, even if it is a
  ranged enemy, and then keeps to that one. A lure thrown far away keeps enemies
  that fight up close off you, but not ranged ones.
- Enemies that are searching or going home ignore draws.

**What the module gives back** is the target and what draws the enemy, if
anything. While the rules are being tested, pointing at an enemy shows both.
Anything that predicts enemies, such as the Avel, should ask the same module.

## Creatures

Creatures take up space and can't overlap, so narrow places bunch them up.

**Behaviour in a fight**

| `behaviour` | What it does |
| --- | --- |
| `rush` | Takes the shortest way to the party |
| `flank` | Circles to the side or rear, then stays and fights once in reach |
| `shoot` | Keeps its distance and looks for a clear line |
| `still` | A practice target: never notices or moves |

**Hunting together.** While any hunting member of a group can see or hear the
party, all of its hunters know where it is. When they all lose it, they go to
where it was last sensed and search on from there, first in the direction it was
going.

**Chasing** (`pursuit`)

| Setting | What it does |
| --- | --- |
| `search_rounds` | How long it searches once it reaches the place where the party was last sensed. It gets there first, taking up to 5 rounds (`longest_chase`). While exploring, 4 seconds count as a round. |
| `leash` | Turns back this far from its post, but never alone (see below) |
| `tracks` | Follows your real position while it searches |
| `never_gives_up` | Always knows where you are |

**Turning back together.** Leashed creatures stay as long as any hunter in their
group is still within its leash or within 6 m of the party
(`engaged_distance`). When none is, they all turn back at once.

A creature that gives up goes home and ignores the party on the way, unless it
or a member of its group nearby is attacked. It heals quickly: a quarter of its health per round, or 12% per second
outside combat. Wearing a group down by hitting and running doesn't work, but
luring one away and finishing it does.

**Kinds**

Guards are the first to give up, because their job is to guard. Only the Apex
hunts at any distance. Searches are kept short, because waiting for enemies to
give up feels slow when you're trying to get away.

| Kind | Fights by | Chases | Searches | Special |
| --- | --- | --- | --- | --- |
| Guard | Rushing | 26 m | 2 rounds | Tough |
| Rusher | Rushing | 50 m | 3 rounds | |
| Shooter | Shooting | 50 m | 3 rounds | |
| Howler | Shooting | 50 m | 3 rounds | Keen hearing. Shrieks when it notices you, through walls too: deafens the party for 30 seconds and wakes its group. |
| Flanker | Flanking | 50 m | 3 rounds | Knows your real position while it searches |
| Prowler | Flanking | 50 m | 3 rounds | Quiet |
| Phantom | Flanking | 50 m | 3 rounds | Quiet and invisible |
| Apex | Rushing | Any distance | Never gives up | |

While the rules are being tested, each guard shows its distance from home and its
limit over its head, such as "18/26 m". Set `show_leash` in `data/creatures.json`
to show it for another kind that has a limit, or remove it to hide it.

## Decided, not built yet

These rules are settled, but the game doesn't follow them yet. When one is built,
move it to its own section above. All numbers must be tunable in `data/`.

- **Unconscious and dead are different.** A character is unconscious at 0% health
  or below, and dead at 15% of maximum health below zero. Common healing brings
  back the unconscious. Death should be hard to recover from. This replaces being
  "down".
- **One-shot protection threshold.** The percentage of maximum health that a
  player character's current health must be above for one-shot protection to
  apply, for example 5% or 10%. Tunable by difficulty.
- **One-shot protection.** Keeps a single hit from killing a player character
  whose health is above the one-shot protection threshold when it lands. The
  damage is clamped so that the hit leaves the character no lower than a set
  health: from 0% down to 10% of maximum health below zero, tunable by
  difficulty. Harder settings let a hit go further towards death. At or below the
  threshold a hit does its full damage. NPCs never have this protection. Spells
  and equipment may change how it works later.
- **Unconscious characters are stable.** They don't get worse by themselves, but
  effects on them continue, so damage over time can still kill them. Healing the
  effect stabilizes them.
- **Levy act during party moves.** During a party move of any distance, a Levy can
  make one plain weapon attack or take a simple action, such as using a potion or
  a thrown weapon. This uses its full turn. The player orders it as the party
  passes an enemy, and it happens immediately. If the move uses up the Levy's turn
  and it did nothing during the move, it takes the same limited turn right after
  the move.
- **Seeing the invisible.** A Vesh sees invisible creatures. The party then knows
  that one is there, but only the Vesh can target it directly. Area damage still
  hits it.
- **Damage breaks invisibility,** for most effects that cause it.
- **An unconscious Fenn still draws enemies** by its scent, and they can kill it. A
  dead one doesn't. The scent in [Target acquisition](#target-acquisition)
  currently stops as soon as the character is down.
- **A Thole's effect on magic never stops.** It goes on destroying spells and
  suppressing enchanted items near it while it is unconscious, and after it dies.

## Set aside for later

- Character abilities that prevent ambushes.
- Ground that makes you louder or quieter, and other stealth rules. They belong
  in `core/senses.gd`.
- Friendly fire as part of the difficulty setting.
- Creatures that spread out to avoid area damage.
- Races, classes and skills.
