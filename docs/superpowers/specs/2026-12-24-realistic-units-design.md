# Realistic units: design

Status: approved 2026-12-24. Look chosen by the user: option 1 of `~/Projects/unit_catalog/round2.html`.

## Why
The units look like simple blocks with flat colours. The user wants them much more realistic, but rejected the first five looks because units lost visibility in the game view. Being easy to see at normal zoom (52) comes before close-up detail.

## Goals
- All 25 units get new detailed models and baked textures (colour, normal, roughness/metal).
- USA: charcoal grey. China: dark woodland camouflage. Large team-colour areas. Medium wear, little dust.
- Calmer sand: the dark speckles in the ground shader are softened.
- Vehicles, aircraft and ships are drawn 30% bigger, soldiers 60% bigger.
- China has its own shapes, not repainted USA models.
- Large battles stay smooth: 60 frames per second with 80 units per side on this computer.

## Not included
- Buildings, terrain models, rocks, effects and sounds.
- Changes to cost, damage, health, speed or range.

## Must not happen
- Units that blend into the ground, or two sides that look alike.
- Moving parts that stop working: Turret, Rotor, Rotor2, LegL/LegR, Cargo, Door, Up_* upgrade parts.

## Ways to make the models
1. **Our own Blender scripts (chosen by Claude, open to correction).** Same method as the samples and today's `tools/build_models.py`. One consistent style, no licence questions, easy to change later. Soldiers are the hardest to do well.
2. Ready-made downloaded models. Can look better up close, but styles differ, licences must be checked for the public repo, and parts often need rework to move.
3. Mix: own vehicles, downloaded soldiers. Fallback if our soldiers are not good enough in step 1.

## How it fits the game
- `tools/build_models.py` stays the one place that builds models, and gains the textures and bake step. Names and part names stay the same, so `Visuals` and `Player` keep working.
- Team colour stays a separate material named `Team`.
- Engineer, Hauler and Pelican are used by both sides, so each needs two paint versions.
- Bigger units need more space: the `radius` values, spawn spacing and selection circles are adjusted and checked with AI matches, because spacing can affect balance.

## Starting limits (Claude's call, adjusted by the speed test)
- Vehicles, aircraft, ships: up to 12,000 triangles, 1024 px textures. Soldiers: up to 5,000 triangles, 512 px. The samples have 23,000 to 69,000 triangles and 2048 px.

## Order
1. **First group in the real game:** Bison, Vanguard, Dragonfly, Ox, Rampart, Crane, plus the calmer sand and new sizes. Measure frame rate with 80 units per side against the current version. The user plays it and decides whether to continue.
2. Remaining ground units.
3. Remaining aircraft, then ships. Check visibility on water on Twin Bridges.

## Done when
- Each unit is checked in a game screenshot at normal zoom on the ground or water it uses.
- Moving parts and upgrades are seen working.
- With 80 units per side the game holds 60 frames per second on this computer, and the full test suite passes with AI win rates close to today's.
