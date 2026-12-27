extends Node
## Menu, match and result screens.

var match_root: Node
var screen: CanvasLayer
var easy := false
var map_key := "saltpan"
var player: Player

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	menu()

## An empty heading shows the logo.
func _panel(heading: String, sub: String) -> VBoxContainer:
	if screen:
		screen.queue_free()
	screen = CanvasLayer.new()
	screen.layer = 10
	add_child(screen)
	var back := ColorRect.new()
	back.color = Color(0.06, 0.07, 0.09, 1.0 if match_root == null else 0.75)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(back)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(mid)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	mid.add_child(v)
	if heading == "":
		var logo := TextureRect.new()
		logo.texture = preload("res://art/logo.png")
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size.y = 230
		v.add_child(logo)
	for l in [[heading, 58, Color("e8ecf0")], [sub, 18, Color("98a2ae")]]:
		if l[0] == "":
			continue
		var t := Label.new()
		t.text = l[0]
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", l[1])
		t.add_theme_color_override("font_color", l[2])
		v.add_child(t)
	return v

func _add(v: Control, text: String, c: Color, f: Callable) -> Button:
	var b := Hud.button(text, Vector2(420, 54), c)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(f)
	v.add_child(b)
	return b

func menu() -> void:
	get_tree().paused = false
	if match_root:
		match_root.queue_free()
		match_root = null
	var v := _panel("", "Choose a map, then your side")
	var maps := HBoxContainer.new()
	maps.alignment = BoxContainer.ALIGNMENT_CENTER
	maps.add_theme_constant_override("separation", 14)
	v.add_child(maps)
	var group := ButtonGroup.new()
	for k in GameMap.MAPS:
		_map_card(maps, group, k)
	for k in Data.FACTIONS:
		var f: Dictionary = Data.FACTIONS[k]
		_add(v, "%s  |  %s" % [f.name, f.commander], f.color, start.bind(k))
	var d := _add(v, "Difficulty: " + ("Easy" if easy else "Normal"), Color.WHITE, func(): easy = not easy)
	d.pressed.connect(func(): d.text = "Difficulty: " + ("Easy" if easy else "Normal"))
	_add(v, "Quit", Color.WHITE, func(): get_tree().quit())

## A map picture with its name; the chosen one keeps a bright border.
func _map_card(row: Control, group: ButtonGroup, k: String) -> void:
	var b := Hud.button(GameMap.MAPS[k].name, Vector2(203, 210), Color("e8c35a"))
	b.add_theme_font_size_override("font_size", 17)
	b.name = k
	b.icon = GameMap.picture(k)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = k == map_key
	b.pressed.connect(func(): map_key = k)
	row.add_child(b)

func start(faction: String) -> void:
	screen.queue_free()
	screen = null
	match_root = Node.new()
	match_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(match_root)
	var w := World.new()
	match_root.add_child(w)
	w.setup(faction, "china" if faction == "usa" else "usa", map_key)
	w.ais = [AI.new(w, 1, easy, randi())]
	player = Player.new()
	match_root.add_child(player)
	player.setup(w)
	var hud := Hud.new()
	match_root.add_child(hud)
	hud.setup(player)
	hud.pause_requested.connect(pause)
	w.finished.connect(func(winner): result(w, winner), CONNECT_DEFERRED)
	hud.say("Select the Engineer Truck and build a Power Plant")

func pause() -> void:
	get_tree().paused = true
	var v := _panel("PAUSED", "Arrows or screen edge: pan   Wheel: zoom   Q/E: rotate   Ctrl+1-9: groups   M: music on/off")
	_add(v, "Resume", Color.WHITE, resume)
	_add(v, "Leave match", Color.WHITE, menu)

func resume() -> void:
	screen.queue_free()
	screen = null
	get_tree().paused = false

func result(w: World, winner: int) -> void:
	player.audio.play("win" if winner == 0 else "lose", -4.0)
	var t := w.teams[0]
	var v := _panel("VICTORY" if winner == 0 else "DEFEAT", "Time %02d:%02d    Units built %d    Units lost %d    Enemy units destroyed %d" % [int(w.time) / 60, int(w.time) % 60, t.built, t.lost, w.teams[1].lost])
	_add(v, "Main menu", Color.WHITE, menu)
