# Iron Meridian: design

Status: awaiting approval. "Iron Meridian" is a working title.

## Intent

A single-player, modern-warfare real-time strategy game for desktop. The user
remembers the fun of Generals as **building your units: soldiers, tanks and
aircraft**. Production is therefore the centre of the game, and everything else
supports it.

This is an original game. It uses the genre, not another game's content: names,
commanders, unit designs, building designs, interface, map, sounds and music are
all made for this project. No assets, text or data come from Command & Conquer.

## What the user decided

- Two sides: USA and China. One map. User vs AI.
- Reduced feature set, two-day limit.
- Building soldiers, tanks and aircraft is the fun part.
- Godot, with models made in Blender.

Everything else here is the builder's proposal.

## Goals

1. Production is satisfying to watch: units physically leave their building.
2. The two sides play differently.
3. A full match, from first building to victory or defeat, takes 15-25 minutes.
4. The AI builds a base, fields a mixed army and can beat a passive player.
5. 60 fps at 1080p on the user's RTX 4070 laptop with 150 units alive.

## Non-goals

Multiplayer, campaign, saving mid-match, naval units, garrisoning, veterancy,
commander skill trees, superweapons, map editor, controller or touch support.

## Anti-goals

- Long waits with nothing to build.
- Units that get stuck, jam in doorways or ignore orders.
- Two sides that differ only in colour.
- Anything recognisable as a copy of a specific existing game's unit or screen.

## Approaches considered

| Approach | Trade-off |
|---|---|
| **Godot + Blender (chosen by the user)** | Navigation, animation, particles, audio and scene editing are built in. Players must download it. |
| Browser with Three.js + Blender | Easy to share by link, but more systems to write and less time for units. |
| Godot with shapes made in code | No model pipeline, but weaker looks. Dropped once Blender was available. |

## Match flow

Main menu -> choose side and difficulty (Easy, Normal) -> match -> result screen
with time, units built and units lost -> menu.

Each side starts with a Headquarters, one Engineer Truck, one Hauler and 5,000
credits. A side loses when all its buildings are destroyed.

## Economy

- **Credits:** Haulers drive to alloy deposits, load, and return to a Refinery.
  Each Refinery comes with one Hauler. Deposits are finite but large; two
  contested deposits near the middle are richer.
- **Power:** Power Plants supply it and other buildings use it. When short,
  production runs at half speed and defence turrets stop.

## Buildings (both sides, different models)

| Building | Purpose | Needs |
|---|---|---|
| Headquarters | Builds Engineer Trucks | - |
| Power Plant | Power | Headquarters |
| Refinery | Credits, builds Haulers | Power Plant |
| Barracks | Infantry | Power Plant |
| Vehicle Factory | Vehicles | Refinery |
| Airfield | Aircraft, four parking pads | Vehicle Factory |
| Tech Lab | Upgrades, unlocks top units | Vehicle Factory |
| Defence Turret | Shoots ground and air | Barracks |

Engineer Trucks construct buildings on site and repair them. Placement shows a
green or red footprint and is refused on slopes, deposits, units and other
buildings. Buildings can be sold for half their cost.

## Units

### USA: few, precise, strong in the air

Commander: Gen. Dana Whitlock (fictional).

| Unit | Class | Role |
|---|---|---|
| Vanguard | Infantry | Rifle soldier, long sight |
| Pike | Infantry | Guided missile; hits vehicles and aircraft |
| Coyote | Vehicle | Fast scout car with autocannon |
| Bison | Vehicle | Main tank, accurate at long range |
| Skylance | Vehicle | Anti-aircraft missiles |
| Heron | Aircraft | Cheap drone, circles and marks targets: marked units take 15% more damage |
| Dragonfly | Aircraft | Gunship helicopter, strong against vehicles |
| Shrike | Aircraft | Strike jet, heavy bomb run, then returns to rearm (Tech Lab) |

### China: numerous, armoured, strong on the ground

Commander: Gen. Shen Rulan (fictional).

| Unit | Class | Role |
|---|---|---|
| Rampart | Infantry | Rifle soldiers, trained three at a time |
| Breaker | Infantry | Unguided rocket, high damage to vehicles and buildings |
| Ox | Vehicle | Cheap light tank |
| Cicada | Vehicle | Rapid-fire anti-aircraft gun, also hurts infantry |
| Monsoon | Vehicle | Rocket artillery, outranges turrets, weak up close |
| Basalt | Vehicle | Slow siege tank on four track units (Tech Lab) |
| Swift | Aircraft | Fighter jet, best against aircraft |
| Crane | Aircraft | Armoured helicopter with rocket pods |

Balance rule: rifle beats rocket infantry, rocket infantry beats vehicles,
vehicles beat rifles, anti-air beats aircraft, aircraft beat vehicles without
anti-air cover. Damage uses four types (bullet, shell, missile, blast) against
four armour classes (infantry, light, heavy, structure).

### Upgrades (Tech Lab, each visibly changes the model)

- USA: Bison long barrel (+range); Dragonfly extra missile racks (+damage).
- China: Ox add-on armour plates (+health); Monsoon incendiary rockets (leave
  burning ground).

## Production, the centrepiece

- Each producing building has its own queue of up to nine, with progress shown
  on the unit's button and above the building.
- Cost is taken when an item starts. Cancelling refunds it in full.
- Infantry walk out of the Barracks door. Vehicles roll out of the Factory as
  its door opens. Helicopters lift from a pad. Jets taxi, take off, land and
  park, and need a free pad to be built.
- Each producer has a rally point.
- Hotkeys for every unit; Shift-click queues five.
- A unit card shows a rendered portrait, cost, role, and what it is strong and
  weak against.

First soldier within about 60 seconds, first tank within about 3 minutes.

## Controls

Left click or drag selects; double-click selects that type on screen; right
click moves, attacks or harvests by context. A = attack-move, S = stop,
Ctrl+1-9 and 1-9 = control groups. Camera: WASD conflicts with orders, so
arrow keys, screen edges and middle-drag pan; wheel zooms; Q and E rotate.
Esc cancels placement or opens the pause menu.

## Interface

Bottom bar: minimap on the left, selection details in the centre, build and
order grid on the right. Credits and power sit at the top right. Flat dark
panels with one accent per side: teal for USA, amber for China.

```
+----------------------------------------------------------+
|                                   Credits 3,250  Power OK |
|                       battlefield                        |
+-----------+-------------------------+--------------------+
|  minimap  | Bison x6   health       | [Q] [W] [E] [R]    |
|           | strong/weak             | queue: ### 62%     |
+-----------+-------------------------+--------------------+
```

Build-grid hotkeys apply only while a building or Engineer Truck is selected;
in that state Q and E do not rotate the camera.

## Map: "Saltpan Crossing"

An original dry-lake battlefield, about 256 x 256 metres. Bases sit in opposite
corners on raised ground, each with two entrances. A broken highway crosses the
middle past the two rich deposits. A rocky side route allows flanking. Fog of
war hides unexplored ground, and explored areas out of sight show terrain only.

## AI

One AI playing whichever side the user did not pick, by the same rules and with
the same fog of war. It has three layers:

1. **Economy and build order:** a scripted opening, then builds what it lacks.
2. **Army:** picks unit mixes by weights, adjusted to what it has seen (more
   anti-air after seeing aircraft).
3. **Attacks:** gathers waves, attacks, retreats when clearly losing and
   defends its base first.

First real attack: about 7 minutes on Easy, 5 on Normal. Easy also gathers 25%
slower. Normal has no bonuses.

## Look and sound

Stylised low-poly models with clean bevels, built by Blender Python scripts and
exported as glTF. Turrets, barrels, rotors, wheels and doors are separate parts
so Godot can move them. Infantry use a small shared rig with idle, walk, fire
and death. Sound effects and one ambient music loop are synthesised by script,
so everything is original. Units acknowledge orders with short tones, not
recorded voices.

## Technical shape

- Godot 4.8, GDScript, Forward+ renderer. Linux and Windows exports.
- Unit, building, weapon and upgrade values live in data resources, so balance
  changes need no code.
- One command path: the player's interface and the AI issue the same orders,
  which are validated in one place.
- Ground units use Godot's navigation with avoidance. Placed buildings cut
  into the navigation mesh. Aircraft ignore it.
- Simulation runs on the fixed physics tick, separate from visuals.

## Verification

- Automated headless tests: economy, production and refunds, damage table,
  placement rules, prerequisites, win condition.
- Headless AI-vs-AI matches in fast time: no errors, a winner within 40 minutes,
  neither side winning more than 65% of 20 matches.
- A 150-unit stress scene measured for frame rate.
- Screenshots reviewed for every model and screen.
- The user plays it; fun and feel can only be judged that way.

## Build order

Each step ends with something runnable.

1. Map, camera, selection and movement with placeholder shapes.
2. Economy, construction, power and production.
3. Combat, fog of war, minimap and win condition.
4. AI. **First playable match.**
5. Blender models, animation, effects and sound.
6. Aircraft polish, upgrades, balance and exports.

If time runs short, cut in this order: burning ground, Heron marking, Easy
difficulty, jet taxiing (jets would launch straight from the pad).

## Left to the builder

Exact costs, health, damage and speeds; model details; effects; sound design;
file layout.
