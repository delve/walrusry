# Classes and stats proposal

> **Not approved and not built.** This is a copy, taken 2026-12-26, of a
> [Claude document](https://claude.ai/artifact/41hwi9K2a4xYNTsRqM1XGg) that is
> still being edited. Edit it there, not here. The rules in force are in
> [rules.md](../rules.md).

Dec 25, 2026 · @Delve

There are nine base classes and six proposed hybrids. Healing and summoning each belong to one class. Characters have eight attributes on a 100-point scale, one energy bar and resistances to six damage types. Nothing here is built yet, and all numbers are starting guesses.

## Decided

- Eight attributes, each with an expert skill. The other skills get designed while we plan.
- Damage types and resistances are in.
- There is no stamina. Each character has one energy bar, based on the primary and secondary attributes of its class.
- The nine classes are a good start. They get more theme, and hybrids are added.

## Still to decide

| Question | Recommended | Alternatives |
| --- | --- | --- |
| How do summons take orders? | A standing order: hold, follow or attack | A full order every round, like a ninth character; or they act on their own |
| What gets built first? | The new stats, the Skirmisher, the Mender and the Summoner | All nine base classes at once |
| Which hybrids stay? | Footpad, Boilerwright and Rimewright first | Any of the six, or your own pairings |
| Are there guns? | No. Bows, crossbows and slings, with steam kept for engines and traps. | Rare Thole-made steam guns |
| Do Humans have a trait? | Yes, Adaptable: skills outside their class go up to 75 | None, as in the races document, where they are the plain baseline |
| How loud is a Beacon? | As strong a draw as a Fenn’s lure, and it works on machines, which have no nose | Weaker than a lure |
| Do hexes beat a Challenge? | Yes. A confused or panicking enemy ignores everything that draws it. | Challenge always wins |

## Classes

Each class has a trait from the start and learns techniques at levels 2 and 5.

### Themes

Magic strong enough for combat is uncommon, so the magical classes are unusual people. A Thole nearby weakens everything marked as magic, including healing.

| Class | Theme | Energy from | Magic |
| --- | --- | --- | --- |
| **Bulwark** | Bridge and gate keepers, paid to stand where nobody gets past | Might, Toughness | No |
| **Skirmisher** | Couriers who carry messages through places that eat couriers | Agility, Speed | No |
| **Marksman** | Hunters and tower watchers, who wait longer than anyone thinks reasonable | Precision, Awareness | No |
| **Channeler** | Purifies mana to a single element and lets it go all at once | Intellect, Will | Yes |
| **Mender** | Gathers the mana that living things leak and puts it back where it’s needed | Will, Awareness | Yes |
| **Summoner** | Presses mana into a shape and talks it into staying | Will, Intellect | Yes |
| **Trapper** | Springs, steam and wire. Learned the trade from Thole engineers, or by stepping on their work. | Intellect, Precision | No |
| **Marshal** | Teaches the drills the Levy were born knowing | Awareness, Will | No |
| **Disruptor** | Stirs the mana inside somebody else’s head | Intellect, Awareness | Yes |

### Abilities

| Class | Job | Trait | Level 2 | Level 5 |
| --- | --- | --- | --- | --- |
| **Bulwark** | Holds a zone | **Shelter:** while defending, takes the first hit each round meant for someone in its own or a neighbouring zone | **Challenge:** enemies within 8 m go for the Bulwark for one round | **Shove:** pushes an enemy back 4 m |
| **Skirmisher** | Fights on the move | **Light feet:** keeps its turn on party moves up to 12 m, and can attack after changing zone. **Momentum:** +1 damage for every 2 m the party moved this round, up to +6. | **Hit and fade:** attacks, then moves to any zone in the same turn | **Follow through:** if its attack drops an enemy, it attacks another one in reach |
| **Marksman** | Controls sight lines | **Steady:** ignores one step of cover if the party hasn’t moved this round | **Overwatch:** shoots the first enemy to come into view | **Pin:** a hit halves the enemy’s next move |
| **Channeler** | Uses area powers | **Shaping:** its blasts spare one zone of the party | **Decoy:** a noise that draws enemies who don’t sense the party | **Widen:** an area power covers half as much area again |
| **Mender** | Keeps people standing | **Triage:** heals half as much again in its own and neighbouring zones | **Ward:** the next 15 damage to one zone is absorbed | **Renewal:** everyone in one zone heals a little each round for 3 rounds |
| **Summoner** | Puts bodies on the field | **Bond:** its summon acts as well as the Summoner, not instead | **Recall:** brings the summon back beside the party and heals a quarter of its health | **Burst:** the summon explodes in a blast |
| **Trapper** | Prepares the ground | **Groundwork:** sets traps while exploring, before a fight | **Smoke:** a cloud that blocks sight both ways for 2 rounds | **Trigger:** sets off its mines when it chooses |
| **Marshal** | Runs the formation | **Drill:** moving the party costs one character fewer their turn | **Urge:** an ally who has already acted takes another turn | **Re-form:** everyone can change zone at once, for free |
| **Disruptor** | Breaks up groups | **Lingering:** its hexes last a round longer | **Confuse:** an enemy attacks whoever is nearest, friend or foe | **Panic:** enemies within 5 m of a point run away for a round |

Attacks from behind keep their +20 to hit, which rewards sneaking up on enemies that haven’t noticed you. No class depends on them.

## Hybrid classes

A hybrid has the class skills of both its parents, but they stop at 75 instead of 100. It has its own trait and techniques instead of theirs. No hybrid heals or summons.

| Hybrid | Parents | Theme | Energy from | Magic |
| --- | --- | --- | --- | --- |
| **Footpad** | Skirmisher, Trapper | A thief, and the natural trade for a Fenn | Agility, Awareness | No |
| **Boilerwright** | Bulwark, Trapper | Walks into battle wearing a steam engine | Toughness, Intellect | No |
| **Rimewright** | Channeler, Trapper | Builds with ice, quickly, and not to last | Intellect, Precision | Yes |
| **Emberhand** | Skirmisher, Channeler | Runs raw mana down a blade because it was too impatient to learn it properly | Speed, Intellect | Yes |
| **Outrider** | Marksman, Marshal | Leads a hunt by pointing at things with arrows | Precision, Speed | No |
| **Dreadguard** | Bulwark, Disruptor | Carries a curse and has learned to make it everybody’s problem | Toughness, Will | Yes |

| Hybrid | Trait | Level 2 | Level 5 |
| --- | --- | --- | --- |
| **Footpad** | **Soft step:** the party is heard from half as far when it walks, and a Fenn Footpad can mask its scent | **Vanish:** enemies can’t target it until its next turn, and its next hit is critical | **Turn the tables:** if the party starts a fight unnoticed, its fastest half gets a free turn |
| **Boilerwright** | **Pressure:** each hit it takes stores pressure, up to 5 | **Vent:** a cone of steam, stronger for each point of pressure | **Bulkhead:** puts down a barrier that works as low cover for 3 rounds |
| **Rimewright** | **Slick:** its area powers leave ice that slows enemies for a round | **Ice wall:** blocks a doorway or corridor for 2 rounds | **Shatter:** breaks the wall into a cone of shards |
| **Emberhand** | **Charged blade:** chooses an element for its weapon each round | **Discharge:** after a hit, a short cone behind the target | **Wake:** the party’s move leaves a line of fire that burns enemies for a round |
| **Outrider** | **Call the shot:** everyone gets +10 to hit the enemy it last hit | **Crossfire:** an ally with a thrown or long weapon shoots the same target at once | **Fall back:** the party moves up to 5 m at the end of the round, for free |
| **Dreadguard** | **Presence:** enemies near its zone get −10 to hit anyone else | **Rebuke:** the next enemy to hit it loses its next turn | **Grudge:** for one round, enemies are hurt when they attack anyone else |

## Healing

Only Menders can train Mending. Their powers unlock with the skill: Patch up from the start, Purge (removes deafness, slowing and hexes) at 40, and Revive (gets a fallen character up during a fight) at 55. A party without a Mender can win, but it only recovers between fights, as it does now.

Healing is magic, so a Thole weakens it. A Mender and a Thole do best on opposite sides of the formation.

## Summoning

A summon stands on the field outside the formation, so it can block a doorway, hold a flank or be bait.

| Summon | Strength | Good for |
| --- | --- | --- |
| **Sentinel** | Tough and slow | Blocking a doorway or corridor |
| **Stalker** | Fast, hits hard, fragile | Reaching shooters the party can’t |
| **Beacon** | Can’t fight, very loud | Pulling a group into one place, then Burst or a blast |

- One summon at a time for each Summoner. It reserves 6 of the Summoner’s energy while it stands.
- Enemies pick between it and the party by the same rules as everything else, under Target acquisition in the combat rules ([PR 3](https://github.com/delve/walrusry/pull/3)). They can surround it like anyone else.
- The party can walk through its own summons, but enemies can’t.
- Your own blasts hurt it. Cones and lines don’t.
- It vanishes when the Summoner goes down or the fight ends.
- The Summoning skill unlocks the three kinds and raises their health and damage.

## Attributes

Wizardry 8 has [seven attributes, each unlocking a special skill at 100](https://www.zimlab.com/wizardry/recovered/flamestryke/wizardry8/charinfow8/attributes.html). This has eight, also on a scale to 100. They start at 50, plus race changes and 40 points to spend. Each level gives 6 more. An attribute that reaches 80 unlocks its expert skill.

| Attribute | Sets | Expert skill at 80 |
| --- | --- | --- |
| Might | Damage with close and reach weapons | Attacks ignore 2 armour |
| Toughness | Health | The first time it would go down in a fight, it stays up with 1 health |
| Agility | Defence, against every attack | The first attack on it each fight misses |
| Speed | Turn order | Acts before every enemy in round 1 |
| Precision | Accuracy with every weapon | The 95% limit on its chance to hit is lifted |
| Intellect | Strength of area powers, traps and hexes | Powers cost 1 less energy |
| Will | Strength of healing and summons | Can’t be deafened, slowed or hexed |
| Awareness | Chance of critical hits, length of Scan and Overwatch bonus | Its first hit each fight is critical |

**Energy** is a tenth of the class’s primary attribute plus a tenth of its secondary one, so an average character has 10. It pays for techniques and powers, and comes back while exploring. Moving the party costs no energy.

**Races** shift the starting attributes. The changes add up to zero, and each race’s own ability is in [Setting and races](https://claude.ai/artifact/LgzGUwc9vNCK7xoSWx8WHo).

| Race | Changes |
| --- | --- |
| Human | None |
| Thole | +10 Might, +10 Toughness, −10 Agility, −10 Will |
| Vesh | +15 Awareness, +5 Will, −10 Toughness, −10 Might |
| Levy | +15 Toughness, +5 Agility, −10 Intellect, −10 Precision |
| Korr | +15 Toughness, +5 Might, −10 Speed, −10 Agility |
| Avel | +10 Intellect, +10 Will, −10 Awareness, −10 Agility |
| Fenn | +20 Speed, +5 Agility, −15 Might, −10 Toughness |
| Hodd | +10 Will, +10 Toughness, −20 Speed |
| Skerry | +10 Speed, +10 Awareness, −10 Might, −10 Toughness |
| Emmer | +15 Speed, +5 Agility, −10 Toughness, −10 Will |

## Damage types and resistances

Every attack has one of six types. Weapons deal the physical three. Magic deals the elemental three, because mana can be separated and purified by element.

| Type | Comes from |
| --- | --- |
| Cutting | Blades, glaives, claws |
| Piercing | Arrows, bolts, spines, fangs |
| Crushing | Clubs, hammers, shoves into walls |
| Fire | Flame burst, steam, burning ground |
| Frost | Frost burst, ice |
| Lightning | Arc lance |

- A resistance is a percentage taken off after armour. It runs from −50% (weak to it) to 75%.
- Creatures are where it matters most: a machine shrugs off cutting but not lightning, for example.
- Characters get resistances from their armour. A Korr’s come from its shell, so different shells suit different fights.
- A Thole’s weakening of magic is separate, and comes before resistances.
- Hexes have no damage type. Resolve is the defence against those.

## Skills

This is a working list, to be designed further as we plan.

| Group | Skill | Does | Class skill for |
| --- | --- | --- | --- |
| Weapons | Close | Accuracy | Bulwark, Skirmisher, Mender |
|  | Reach | Accuracy | Bulwark, Skirmisher, Marshal |
|  | Thrown | Accuracy | Skirmisher, Channeler, Summoner, Trapper, Disruptor |
|  | Long | Accuracy | Marksman, Trapper, Marshal |
|  | Critical hits | Chance of double damage | Skirmisher, Marksman |
| Defence | Guard | Defence against close and reach attacks | Bulwark, Marshal |
|  | Evasion | Defence against every attack | Skirmisher, Marksman, Trapper |
|  | Resolve | Shorter deafness, slowing and hexes | Bulwark, Channeler, Mender, Summoner, Disruptor |
| Field | Footwork | Defence in a round when the party moved | Skirmisher, Marshal |
|  | Tactics | Turn order for the whole party. Only the best counts. | Marshal |
|  | Senses | Scan | Marksman, Channeler, Trapper |
| Powers | Force | Area powers | Channeler |
|  | Hexes | Daze (skips a turn), Blind (loses track of the party) | Disruptor |
|  | Devices | Snare (slows), Mine (a blast when stepped on) | Trapper |
|  | Mending | Healing | Mender only |
|  | Summoning | Summons | Summoner only |

Other classes can still train Force, Hexes and Devices up to 50. Skills keep growing by use, plus points each level.

Levels go up to 10, to leave room for the bigger numbers.

## Building it

1. **First:** the new attributes, energy, damage types and skills, the changed Skirmisher and Channeler, the Mender and the Summoner. Summons are the largest part, because enemies need to learn to deal with something other than the party.
2. **Then:** the Trapper, Marshal and Disruptor, once the first set feels right. Hybrids come last, because they build on their parents.

The test stays the same: two different parties play the same fight differently. This time one will be built around a Summoner’s bait and the other around a Skirmisher’s momentum.
