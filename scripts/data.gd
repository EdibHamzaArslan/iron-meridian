class_name Data
## All balance values. Times in seconds, distances in metres.

const UNIT_CAP := 80 ## per side, including units in production

const FACTIONS := {
	"usa": {"name": "USA", "commander": "Gen. Dana Whitlock", "color": Color("2fb5a8")},
	"china": {"name": "China", "commander": "Gen. Shen Rulan", "color": Color("e0a030")},
}

const DAMAGE := {
	"bullet": {"infantry": 1.0, "light": 0.5, "heavy": 0.2, "structure": 0.15},
	"shell": {"infantry": 0.6, "light": 1.0, "heavy": 0.8, "structure": 0.8},
	"missile": {"infantry": 0.25, "light": 1.1, "heavy": 1.2, "structure": 0.7},
	"blast": {"infantry": 1.2, "light": 0.8, "heavy": 0.6, "structure": 1.3},
}

## power: positive supplies, negative uses. size is in 2 m map cells.
const BUILDINGS := {
	"hq": {"name": "Headquarters", "cost": 3000, "time": 45.0, "hp": 3000, "size": Vector2i(6, 6), "power": 20, "needs": "", "sight": 30.0, "makes": ["engineer"]},
	"power": {"name": "Power Plant", "cost": 600, "time": 10.0, "hp": 900, "size": Vector2i(4, 4), "power": 100, "needs": "hq", "sight": 18.0, "makes": []},
	"refinery": {"name": "Refinery", "cost": 1200, "time": 18.0, "hp": 1400, "size": Vector2i(5, 5), "power": -20, "needs": "power", "sight": 20.0, "makes": ["hauler"]},
	"bank": {"name": "Bank", "cost": 2000, "time": 30.0, "hp": 1000, "size": Vector2i(5, 5), "power": -20, "needs": "refinery", "sight": 18.0, "makes": [],
		"pays": 200, "pay_time": 15.0, "role": "Slowly earns money. You can build several"},
	"barracks": {"name": "Barracks", "cost": 500, "time": 12.0, "hp": 1100, "size": Vector2i(4, 5), "power": -10, "needs": "power", "sight": 20.0, "makes": ["vanguard", "pike", "rampart", "breaker"]},
	"factory": {"name": "Vehicle Factory", "cost": 1500, "time": 25.0, "hp": 1800, "size": Vector2i(6, 6), "power": -30, "needs": "refinery", "sight": 20.0, "makes": ["coyote", "bison", "skylance", "ox", "cicada", "monsoon", "basalt"]},
	"airfield": {"name": "Airfield", "cost": 1200, "time": 25.0, "hp": 1300, "size": Vector2i(9, 7), "power": -30, "needs": "factory", "sight": 24.0, "makes": ["heron", "dragonfly", "shrike", "swift", "crane"]},
	"tech": {"name": "Tech Lab", "cost": 1800, "time": 30.0, "hp": 1200, "size": Vector2i(5, 4), "power": -40, "needs": "factory", "sight": 20.0, "makes": ["long_barrel", "missile_racks", "add_plates", "incendiary"]},
	"shipyard": {"name": "Shipyard", "cost": 1500, "time": 25.0, "hp": 1600, "size": Vector2i(6, 6), "power": -30, "needs": "factory", "sight": 26.0, "naval": true, "makes": ["marlin", "orca", "leviathan", "egret", "mantis", "typhoon", "pelican"],
		"role": "Builds ships. Place it in the water near a shore"},
	"turret": {"name": "Defence Turret", "cost": 800, "time": 14.0, "hp": 1000, "size": Vector2i(2, 2), "power": -15, "needs": "barracks", "sight": 28.0, "makes": [],
		"range": 23.0, "dmg": 45.0, "cd": 1.1, "dtype": "shell", "hits": "ga", "shot": 70.0},
	# Superpowers, one per side. strike.dmg is "blast" damage: a healthy Headquarters just survives either of them.
	"dark_eagle": {"name": "Dark Eagle", "side": "usa", "single": true, "cost": 5000, "time": 45.0, "hp": 1800, "size": Vector2i(6, 6), "power": -50, "needs": "tech", "sight": 20.0, "makes": [],
		"role": "Superpower. A hypersonic missile: one deadly hit in a small circle",
		"strike": {"name": "Dark Eagle", "charge": 180.0, "radius": 11.0, "delay": 5.0, "dmg": 1950.0}},
	"sky_swarm": {"name": "Sky Swarm", "side": "china", "single": true, "cost": 5000, "time": 45.0, "hp": 1800, "size": Vector2i(6, 6), "power": -50, "needs": "tech", "sight": 20.0, "makes": [],
		"role": "Superpower. A swarm of drones dives on everything in a wide circle",
		"strike": {"name": "Sky Swarm", "charge": 240.0, "radius": 22.0, "delay": 6.0, "lasts": 15.0, "dives": 45, "dmg": 280.0, "max_hits": 8}},
}
const BUILD_MENU := ["power", "refinery", "barracks", "factory", "airfield", "tech", "turret", "hq", "bank"]

## hits: g = ground, a = air. shot: projectile speed, 0 = instant.
const UNITS := {
	"engineer": {"name": "Engineer Truck", "side": "", "kind": "veh", "cost": 700, "time": 10.0, "hp": 350, "armor": "light", "speed": 9.0, "radius": 1.4, "sight": 20.0, "role": "Constructs and repairs buildings", "strong": "-", "weak": "Everything"},
	"hauler": {"name": "Hauler", "side": "", "kind": "veh", "cost": 600, "time": 12.0, "hp": 600, "armor": "heavy", "speed": 8.0, "radius": 1.6, "sight": 16.0, "role": "Collects alloy for credits", "strong": "-", "weak": "Everything"},

	"vanguard": {"name": "Vanguard", "side": "usa", "kind": "inf", "cost": 450, "time": 5.0, "hp": 145, "armor": "infantry", "speed": 5.5, "radius": 0.6, "sight": 28.0, "range": 16.0, "dmg": 12.0, "cd": 0.5, "dtype": "bullet", "hits": "ga", "shot": 0.0, "role": "Rifle soldier with long sight", "strong": "Infantry", "weak": "Tanks"},
	"pike": {"name": "Pike", "side": "usa", "kind": "inf", "cost": 800, "time": 7.0, "hp": 115, "armor": "infantry", "speed": 5.0, "radius": 0.6, "sight": 22.0, "range": 20.0, "dmg": 55.0, "cd": 2.2, "dtype": "missile", "hits": "ga", "shot": 45.0, "role": "Guided missile soldier", "strong": "Vehicles, aircraft", "weak": "Rifles"},
	"coyote": {"name": "Coyote", "side": "usa", "kind": "veh", "cost": 1375, "time": 10.0, "hp": 320, "armor": "light", "speed": 14.0, "radius": 1.3, "sight": 32.0, "range": 16.0, "dmg": 11.0, "cd": 0.3, "dtype": "bullet", "hits": "ga", "shot": 0.0, "role": "Fast scout car", "strong": "Infantry", "weak": "Tanks"},
	"bison": {"name": "Bison", "side": "usa", "kind": "veh", "cost": 2250, "time": 12.0, "hp": 790, "armor": "heavy", "speed": 8.5, "radius": 1.9, "sight": 24.0, "range": 21.0, "dmg": 75.0, "cd": 1.8, "dtype": "shell", "hits": "g", "shot": 90.0, "role": "Accurate main tank", "strong": "Vehicles", "weak": "Rockets, aircraft"},
	"skylance": {"name": "Skylance", "side": "usa", "kind": "veh", "cost": 2000, "time": 12.0, "hp": 380, "armor": "light", "speed": 9.5, "radius": 1.6, "sight": 30.0, "range": 28.0, "dmg": 60.0, "cd": 1.3, "dtype": "missile", "hits": "a", "shot": 60.0, "role": "Anti-aircraft missiles", "strong": "Aircraft", "weak": "All ground units"},
	"heron": {"name": "Heron", "side": "usa", "kind": "heli", "cost": 1250, "time": 10.0, "hp": 180, "armor": "light", "speed": 13.0, "radius": 1.2, "sight": 34.0, "range": 18.0, "dmg": 4.0, "cd": 1.0, "dtype": "bullet", "hits": "g", "shot": 0.0, "marks": true, "role": "Drone; marked targets take 15% more damage", "strong": "Support", "weak": "Anti-air"},
	"dragonfly": {"name": "Dragonfly", "side": "usa", "kind": "heli", "cost": 3000, "time": 15.0, "hp": 440, "armor": "light", "speed": 13.0, "radius": 1.8, "sight": 26.0, "range": 18.0, "dmg": 60.0, "cd": 1.5, "dtype": "missile", "hits": "g", "shot": 50.0, "role": "Gunship helicopter", "strong": "Vehicles", "weak": "Anti-air"},
	"shrike": {"name": "Shrike", "side": "usa", "kind": "jet", "cost": 4000, "time": 20.0, "hp": 380, "armor": "light", "speed": 30.0, "radius": 1.8, "sight": 26.0, "range": 7.0, "dmg": 260.0, "cd": 0.4, "dtype": "blast", "hits": "g", "shot": 30.0, "splash": 6.0, "ammo": 2, "needs": "tech", "role": "Strike jet; rearms at the airfield", "strong": "Buildings, groups", "weak": "Anti-air"},

	"rampart": {"name": "Rampart", "side": "china", "kind": "inf", "cost": 950, "time": 10.0, "hp": 88, "armor": "infantry", "speed": 5.2, "radius": 0.6, "sight": 21.0, "range": 14.0, "dmg": 8.0, "cd": 0.5, "dtype": "bullet", "hits": "ga", "shot": 0.0, "count": 3, "role": "Rifle soldiers, trained in threes", "strong": "Infantry", "weak": "Tanks"},
	"breaker": {"name": "Breaker", "side": "china", "kind": "inf", "cost": 700, "time": 7.0, "hp": 110, "armor": "infantry", "speed": 4.8, "radius": 0.6, "sight": 20.0, "range": 16.0, "dmg": 60.0, "cd": 2.5, "dtype": "missile", "hits": "g", "shot": 32.0, "role": "Heavy rocket soldier", "strong": "Vehicles, buildings", "weak": "Rifles, aircraft"},
	"ox": {"name": "Ox", "side": "china", "kind": "veh", "cost": 1750, "time": 11.0, "hp": 520, "armor": "heavy", "speed": 8.5, "radius": 1.7, "sight": 21.0, "range": 18.0, "dmg": 52.0, "cd": 1.7, "dtype": "shell", "hits": "g", "shot": 80.0, "role": "Cheap light tank", "strong": "Vehicles", "weak": "Rockets, aircraft"},
	"cicada": {"name": "Cicada", "side": "china", "kind": "veh", "cost": 1875, "time": 11.0, "hp": 420, "armor": "light", "speed": 9.0, "radius": 1.6, "sight": 28.0, "range": 22.0, "dmg": 14.0, "cd": 0.22, "dtype": "bullet", "hits": "ga", "shot": 0.0, "role": "Rapid-fire anti-air gun", "strong": "Aircraft, infantry", "weak": "Tanks"},
	"monsoon": {"name": "Monsoon", "side": "china", "kind": "veh", "cost": 2750, "time": 15.0, "hp": 320, "armor": "light", "speed": 7.0, "radius": 1.8, "sight": 20.0, "range": 36.0, "min_range": 10.0, "dmg": 90.0, "cd": 4.5, "dtype": "blast", "hits": "g", "shot": 28.0, "splash": 4.5, "role": "Rocket artillery", "strong": "Buildings, infantry", "weak": "Anything up close"},
	"basalt": {"name": "Basalt", "side": "china", "kind": "veh", "cost": 4750, "time": 24.0, "hp": 1700, "armor": "heavy", "speed": 5.0, "radius": 2.6, "sight": 22.0, "range": 20.0, "dmg": 150.0, "cd": 2.6, "dtype": "shell", "hits": "g", "shot": 75.0, "splash": 2.5, "needs": "tech", "role": "Slow siege tank", "strong": "Vehicles, buildings", "weak": "Rockets, aircraft"},
	"swift": {"name": "Swift", "side": "china", "kind": "jet", "cost": 3000, "time": 15.0, "hp": 340, "armor": "light", "speed": 32.0, "radius": 1.7, "sight": 28.0, "range": 20.0, "dmg": 70.0, "cd": 0.6, "dtype": "missile", "hits": "ga", "shot": 70.0, "ammo": 4, "role": "Fighter jet", "strong": "Aircraft", "weak": "Anti-air"},
	"crane": {"name": "Crane", "side": "china", "kind": "heli", "cost": 3500, "time": 17.0, "hp": 620, "armor": "light", "speed": 10.0, "radius": 2.0, "sight": 24.0, "range": 16.0, "dmg": 48.0, "cd": 1.2, "dtype": "blast", "hits": "g", "shot": 40.0, "splash": 2.5, "role": "Armoured helicopter", "strong": "Infantry, light vehicles", "weak": "Anti-air"},
	"pelican": {"name": "Pelican", "side": "", "kind": "ship", "cost": 1750, "time": 12.0, "hp": 900, "armor": "heavy", "speed": 9.0, "radius": 2.8, "sight": 24.0, "seats": 9, "role": "Transport for 9 soldiers or 3 vehicles", "strong": "Landings", "weak": "Everything, it is unarmed"},
	"marlin": {"name": "Marlin", "side": "usa", "kind": "ship", "cost": 1500, "time": 10.0, "hp": 420, "armor": "light", "speed": 12.0, "radius": 2.0, "sight": 32.0, "range": 21.0, "dmg": 17.0, "cd": 0.35, "dtype": "bullet", "hits": "ga", "shot": 0.0, "role": "Fast patrol boat", "strong": "Aircraft, infantry near the shore", "weak": "Warships"},
	"orca": {"name": "Orca", "side": "usa", "kind": "ship", "cost": 3500, "time": 18.0, "hp": 1100, "armor": "heavy", "speed": 8.0, "radius": 3.0, "sight": 32.0, "range": 28.0, "dmg": 95.0, "cd": 1.8, "dtype": "missile", "hits": "ga", "shot": 45.0, "role": "Missile destroyer", "strong": "Ships, vehicles, aircraft", "weak": "Many small boats"},
	"leviathan": {"name": "Leviathan", "side": "usa", "kind": "ship", "cost": 6000, "time": 28.0, "hp": 1500, "armor": "heavy", "speed": 5.5, "radius": 3.6, "sight": 28.0, "range": 46.0, "min_range": 10.0, "dmg": 180.0, "cd": 4.0, "dtype": "blast", "hits": "g", "shot": 45.0, "splash": 4.5, "needs": "tech", "role": "Gun cruiser that shells the land", "strong": "Buildings, groups", "weak": "Aircraft, anything up close"},
	"egret": {"name": "Egret", "side": "china", "kind": "ship", "cost": 1500, "time": 10.0, "hp": 380, "armor": "light", "speed": 13.0, "radius": 2.0, "sight": 30.0, "range": 22.0, "dmg": 55.0, "cd": 1.8, "dtype": "missile", "hits": "g", "shot": 40.0, "role": "Fast missile boat", "strong": "Warships, vehicles", "weak": "Aircraft, patrol boats"},
	"mantis": {"name": "Mantis", "side": "china", "kind": "ship", "cost": 3250, "time": 17.0, "hp": 1250, "armor": "heavy", "speed": 7.5, "radius": 3.0, "sight": 30.0, "range": 25.0, "dmg": 55.0, "cd": 0.95, "dtype": "shell", "hits": "ga", "shot": 75.0, "role": "Armoured gun frigate", "strong": "Boats, vehicles, aircraft", "weak": "Missiles"},
	"typhoon": {"name": "Typhoon", "side": "china", "kind": "ship", "cost": 5500, "time": 27.0, "hp": 1300, "armor": "heavy", "speed": 5.5, "radius": 3.6, "sight": 26.0, "range": 48.0, "min_range": 14.0, "dmg": 190.0, "cd": 4.8, "dtype": "blast", "hits": "g", "shot": 30.0, "splash": 5.5, "needs": "tech", "role": "Rocket ship that shells the land", "strong": "Buildings, infantry", "weak": "Aircraft, anything up close"},
}

const UPGRADES := {
	"long_barrel": {"name": "Long Barrel", "side": "usa", "cost": 1500, "time": 35.0, "unit": "bison", "role": "Bison: +4 m range"},
	"missile_racks": {"name": "Missile Racks", "side": "usa", "cost": 1500, "time": 35.0, "unit": "dragonfly", "role": "Dragonfly: +35% damage"},
	"add_plates": {"name": "Add-on Plates", "side": "china", "cost": 1500, "time": 35.0, "unit": "ox", "role": "Ox: +30% health"},
	"incendiary": {"name": "Incendiary Rockets", "side": "china", "cost": 1500, "time": 35.0, "unit": "monsoon", "role": "Monsoon: leaves burning ground"},
}

## The building that holds a side's superpower.
static func superpower(faction: String) -> String:
	for k in BUILDINGS:
		if BUILDINGS[k].has("strike") and BUILDINGS[k].side == faction:
			return k
	return ""

static func item(key: String) -> Dictionary:
	return UNITS[key] if UNITS.has(key) else UPGRADES[key]

## Items a building offers to one side.
static func makes(building: String, faction: String) -> Array:
	return BUILDINGS[building].makes.filter(func(k): return item(k).side in ["", faction])
