# Rules

This is the reference for how the game plays. When a rule changes, change it
here in the same commit. Numbers are starting points for tuning. They live in
`data/`, mostly in `data/rules.json`, under the names shown in `code style`.

**Contents:** [Time](#time) · [Moving](#moving) · [Formation](#formation-and-facing) ·
[Range](#range) · [Attacks](#attacks) · [Cover](#cover) · [Powers](#powers) ·
[Sight and sound](#sight-and-sound) · [Starting and ending combat](#starting-and-ending-combat) ·
[Ambushes](#ambushes) · [Creatures](#creatures) ·
[Characters](#characters) · [Later](#set-aside-for-later)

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
- Damage is the weapon's roll plus any bonus from Might, minus armour, and at
  least 1.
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
- Healing, Scan and Decoy also work while exploring.
- Skills unlock powers and make them stronger. See [Characters](#characters).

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

A creature is silent if it is quiet, or if the party is deafened. With a Vesh
standing, quiet creatures within 8 m aren't silent and can't ambush the party,
unless it is deafened.

In an ambush the fastest half of the hunting enemies (`ambush_share`), rounded
up, each take a free turn before round 1. At least three do (`ambush_minimum`),
or all of them if there are fewer. Nobody in the party can act or move until the
free turns are over.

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

## Characters

A character is an origin, a class, five attributes and nine skills. Origins,
classes, skills, powers and ready-made parties are data files, and the numbers
below are in `data/progression.json`. Data can rename, rebalance and recombine
all of these. A new kind of trait or technique needs code.

**Attributes** start at 5, with 4 points to spend and a range of 3 to 10. The
origin's changes come on top, still up to 10. Each level raises that limit by 1.

| Attribute | Sets |
| --- | --- |
| Might | Damage with close and reach weapons: +1 for every 2 points above 5 |
| Toughness | Health: 4 per point, plus the class's own |
| Agility | Speed: 5 + Agility. Also adds to defence. |
| Aim | Accuracy: Aim + half the weapon skill |
| Focus | Energy: 2 per point |

**Skills.** Class skills start at 30 and go up to 100. Others start at 5 and stop
at 50. There are 20 points to spend at the start.

| Skill | Does |
| --- | --- |
| Close, Reach, Thrown and Long weapons | Accuracy with weapons of that range |
| Guard | A quarter of it adds to defence, against close and reach attacks only |
| Evasion | A quarter of it adds to defence, against every attack. The better of Guard and Evasion counts. |
| Force | Unlocks Flame burst at 20, Frag charge at 30 and Arc lance at 45. +1% damage for every 2 points. |
| Mending | Unlocks Patch up at 15. +1% healing for every 2 points. |
| Senses | Unlocks Scan at 20. +1% duration for every 2 points. |

Anyone who has the skill can use the power, whatever their class.

**Origins**

| Origin | Attributes | Trait |
| --- | --- | --- |
| Human | No change | Adaptable: skills outside the class go up to 75 |
| Korr | +2 Might, +2 Toughness, −2 Agility, −1 Focus | Living cover: −20 on ranged attacks at anyone else, when a Korr stands in the zone nearest the shooter |
| Vesh | +2 Agility, +1 Aim, −2 Toughness, −1 Might | Keen ears: the party hears quiet creatures within 8 m and they can't ambush it. Deafness cancels this. |

**Classes**

| Class | Health | Armour | Class skills | Trait |
| --- | --- | --- | --- | --- |
| Bulwark | 30 | 3 | Close, Reach, Guard | Shelter: while defending, takes the first hit each round meant for someone in its own or a neighbouring zone. Not from blasts. |
| Skirmisher | 24 | 2 | Close, Reach, Thrown, Evasion | Light feet: keeps its turn when the party moves up to 12 m, and can attack after changing zone |
| Marksman | 18 | 1 | Long, Thrown, Evasion, Senses | Steady: ignores one step of cover while the party hasn't moved this round |
| Channeler | 14 | 1 | Force, Mending, Senses, Thrown | Shaping: its blasts spare one zone of the party, the one where they would hit the most characters |

The center counts as a neighbour of every zone.

**Techniques** cost energy, and each class learns one at level 2 and one at level 4.

| Technique | Level | Energy | Does |
| --- | --- | --- | --- |
| Challenge (Bulwark) | 2 | 3 | Hunters within 8 m go for the Bulwark on their next turn if they can, walking round to its zone |
| Shove (Bulwark) | 4 | 2 | Pushes an enemy within 3 m up to 4 m away. Always works, except on an Apex. |
| Lunge (Skirmisher) | 2 | 2 | An attack that reaches 1.5 m farther, which is one zone |
| Opportunist (Skirmisher) | 4 | 3 | Double damage from behind |
| Overwatch (Marksman) | 2 | 2 | Until its next turn, shoots the first hunter that walks into its view, at +20 to hit. The hunter keeps coming if it survives. |
| Pin (Marksman) | 4 | 2 | An attack. If it hits, the enemy's next move is half as long. |
| Decoy (Channeler) | 2 | 3 | A noise that carries 14 m, less through walls. Creatures whose group doesn't sense the party go to look, idle ones too. Flankers and the Apex aren't fooled. |
| Widen (Channeler) | 4 | +3 | A blast, cone or line covers half as much area again |

If Lunge, Opportunist, Pin or Shove can't be used when the turn comes, the
character attacks whoever it can instead and keeps the energy.

**Experience**

- A creature that goes down gives its `xp` to every character, including those
  who are down.
- Levels come when combat ends, at 60, 140, 250 and 380 experience
  (`level_xp`). Five is the highest for now.
- A level gives 4 health, 1 attribute point and 10 skill points, to spend while
  exploring.
- **Skills also grow by use**: 1 point each time, up to 2 points per skill per
  fight (`skill_gains_per_fight`), and only against enemies that are hunting the
  party. Guard or Evasion, whichever is higher, grows when the character is
  attacked. A skill can't pass its limit this way.

"Reset all rooms" keeps the characters and what they have learned.

**Ready-made parties**

| Party | Made of | Plays by |
| --- | --- | --- |
| The mixed party | 3 Bulwarks, 2 Skirmishers, 1 Marksman, 2 Channelers | A bit of everything. No Vesh, so quiet creatures can ambush it. |
| The wall | 3 Bulwarks, 2 Marksmen, 3 Channelers | Holding a corner and blasting whatever bunches up |
| The hunters | 4 Skirmishers, 3 Marksmen, 1 Channeler | Moving, pinning and attacking from behind |

## Set aside for later

- Ground that makes you louder or quieter, and other stealth rules. They belong
  in `core/senses.gd`.
- Friendly fire as part of the difficulty setting.
- Creatures that spread out to avoid area damage.
- Changing class, equipment beyond a weapon, and saving.
