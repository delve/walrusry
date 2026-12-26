# Plan

## What this is

A homage to the systems of Wizardry 8: classes, races, skills and above all
combat. It is built with its own ideas and isn't a clone. It doesn't reuse any
lore, story, art or other assets.

The first version succeeds if it is a short dungeon on top of a system that can
support more content.

## What makes the combat worth recreating

- Creatures and the party shift through the same space.
- Play switches between real time and turn-based.
- A party of eight or more moves as a single unit.
- The landscape works as cover.
- Enemies can be lured into clumps for area attacks.
- Facing and weapon range matter.

## Choices so far

- **Engine:** Godot 4.8. No licensed engine, and no engine built from scratch
  unless strictly necessary.
- **Setting:** pure high fantasy, with technology up to basic steam power. The
  rules stay neutral enough for other genres (see
  [design notes](design-notes.md#keep-names-generic-in-the-code)).
- **Party size:** planned around eight, but flexible.

## Steps

| Step | Done when | Status |
| --- | --- | --- |
| 1. Combat rules | The rules are approved | Done. They are in [rules.md](rules.md). |
| 2. Combat arena: plain shapes, a party of eight, a few enemies and terrain | Luring a group into one blast is fun | Built and playtested. Enemy pursuit may still need tweaks. |
| 3. Character system, defined in data files | Two different parties play the same fight differently | In progress. A first version is in [PR 2](https://github.com/delve/walrusry/pull/2), and a reworked design is in [proposals/classes.md](proposals/classes.md), not yet approved. |
| 4. A short dungeon | It can be played from start to finish | Not started |
