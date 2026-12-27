# Changelog

Newest version first. Each version has its own folder in `build/`.

## 0.5.1 (2026-12-28)

### Visuals
- The game has a logo. It is the app icon, and it shows while the game starts and in the main menu.

### Known issues
- The computer can sometimes stop attacking, so a match may not end by itself.
- The game can log a script error when a selected unit dies. It keeps running.

## 0.5.0 (2026-12-28)

### Superpowers
- Each side can build one superpower after a Tech Lab, for $5,000. Press T, then click the target.
- **Dark Eagle (USA):** a hypersonic missile, ready every 3 minutes. One deadly hit in a small circle.
- **Sky Swarm (China):** 45 attack drones, ready every 4 minutes. They dive on a wide circle for 15 seconds.
- Both sides see the countdown. The target area is visible during the strike, then the fog slowly closes.
- The computer opponent builds and fires them too.

### Economy
- Units cost about 2.5 times as much.
- New building: the Bank, which slowly earns money.

### Visuals
- New detailed models for the Bison, Vanguard, Dragonfly, Ox, Rampart and Crane.
- All units are drawn bigger, and the desert sand is calmer, so units are easier to see.

### Known issues
- The computer can sometimes run out of money and stop attacking.
- The game can log a script error when a selected unit dies. It keeps running.

## 0.4.0 (2026-12-24)

### Game mechanics
- Matches no longer start with a Hauler. Your first one arrives with your first Refinery.
- Both sides start with $5,000 and no longer get automatic income. Money only comes from Haulers, selling buildings and refunds.
- The computer builds its Refinery before its Barracks, and keeps buying Haulers late in the match.
- The computer sells a building if it has no Hauler and cannot afford one, and saves up for its first ships.

## 0.3.0 (2026-12-24)

### Game mechanics
- **Guard:** select units, press G or the Guard button, then left click an area. They spread out, attack enemies that come near and return to their posts.
- Click your own unit or building to guard that instead. Guards follow a moving unit.
- Guarding jets fly back to rearm when out of ammo, then return to the same area until you give another order.

### Interface
- Money is shown as `$` in a tab at the top middle of the bottom bar.

## 0.2.1 (2026-12-24)

### Maps
- Brighter maps: sandy ground with dry grass, and warmer light.
- Unexplored land is dimmed instead of black, also on the minimap. Enemies and ore there stay hidden.
- The land or sea continues past the map edge instead of ending in black.

## 0.2.0 (2026-12-24)

### Maps
- New map: **Twin Bridges**. Two home islands and a middle island, joined by two bridges.
- You choose the map in the start menu.

### Units
Ships are only on Twin Bridges.

| Ship | Side | Cost | What it does |
|---|---|---|---|
| Marlin | USA | 600 | Fast patrol boat, also shoots aircraft |
| Orca | USA | 1400 | Missile destroyer |
| Leviathan | USA | 2400 | Big gun ship that shells the land, needs a Tech Lab |
| Egret | China | 600 | Fast missile boat, good against warships |
| Mantis | China | 1300 | Armoured gun frigate |
| Typhoon | China | 2200 | Big rocket ship that shells the land, needs a Tech Lab |
| Pelican | Both | 700 | Carries 9 soldiers or 3 vehicles, has no weapons |

### Buildings
- **Shipyard** (1500): builds ships. Needs a Vehicle Factory. Place it mostly on water, near a shore.

### Game mechanics
- Land units cross the sea by bridge or in a Pelican. Aircraft fly over it.
- Ships can sail under the bridges. Nothing can be built on a bridge.
- Ships and land units can shoot each other when in range.
- To load a Pelican, select land units and right click the ship.
- To unload it, right click land, or press U for the nearest shore.
- If a Pelican sinks, everyone aboard is lost.

### Computer opponent
- Builds a shipyard and attacks with warships. It does not use the Pelican.

### Interface
- Ship pictures share one scale, so big ships look big.

### Known limits
- Ship prices and strengths are not balanced yet.

## 0.1.0 (2026-12-23)

First playable version. Its build is in `build/linux` and `build/windows`.

- **Sides:** USA and China, you against the computer, Easy or Normal.
- **Map:** Saltpan Crossing.
- **Units:** soldiers, vehicles, helicopters and jets, with upgrades.
- **Game mechanics:** collect ore, supply power, build a base. You lose when all your buildings are gone.
- **Jets:** taxi, take off, land and rearm at the airfield.
