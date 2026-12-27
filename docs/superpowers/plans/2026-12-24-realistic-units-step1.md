# Realistic units, step 1: Implementation Plan

**Goal:** Six realistic units, calmer sand and the new sizes in the real game, ready for the user to play and judge.
**Spec:** docs/superpowers/specs/2026-12-24-realistic-units-design.md (Order, step 1)
**Approach:** Bring the approved sample's shapes and bake (`~/Projects/unit_catalog/source`) into `tools/`, cut to the triangle limits and split into the parts the game moves. `Visuals` and `Player` keep their part names.

## Requirements
- R1: Bison, Vanguard, Dragonfly, Ox, Rampart, Crane have new baked models. China has its own shapes.
- R2: USA charcoal, China dark woodland, large `Team` areas.
- R3: Calmer sand.
- R4: Every unit is drawn 1.3 times bigger, soldiers 1.6. `radius` and spacing follow.
- R5: Turret, Rotor, Rotor2, LegL/LegR, Torso and Up_* parts work.
- R6: 60 fps or more with 80 units per side.
- R7: The full suite passes, with win rates close to 9 of 12 for the USA on each map.

## Constraints
- Vehicles and aircraft: 12,000 triangles, 1024 px. Soldiers: 5,000 triangles, 512 px.
- No changes to cost, damage, health, speed or range.

## Decisions
- Shared kit in `tools/model_kit.py`, new units in `tools/realistic_units.py`; `tools/build_models.py` stays the command to run. Replaced simple versions are deleted.
- Upgrade parts are baked away from the body, so they leave no dark marks on it before the upgrade is bought.
- Images stay inside the GLB as JPEG, compressed on import, to keep the public repository small.
- Sizes are applied in `Visuals.unit`, so units not yet remade grow too.

## Left Out
- Two paint versions of shared units, remaining units, ships on water: steps 2 and 3.

## Review Focus
- Bigger units in doorways, on airfield pads and in the portrait -> no obvious clipping or cropping (Task 3)

### Task 1: Model kit and six units
**Meets:** R1, R2, R5
**Verify:** build prints triangle counts within limits; part names equal the old models'.

### Task 2: Sand, sizes and spacing
**Meets:** R3, R4
**Files:** `scripts/map.gd`, `scripts/visuals.gd`, `scripts/data.gd`, `scripts/world.gd`, `scripts/portrait.gd`

### Task 3: Proof in the game
**Meets:** R5, R6, R7
**Files:** `tests/bench.gd`
**Verify:** screenshots at zoom 52 and 32, `tests/bench.gd`, `tests/ui_test.gd`, `tests/run.sh 12`
