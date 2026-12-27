class_name Hud extends CanvasLayer

signal pause_requested

const HEIGHT := 210
const LETTERS := "QWERASDFZXCV"

var player: Player
var accent := Color.WHITE
var money := Label.new()
var power := Label.new()
var clock := Label.new()
var log_box := VBoxContainer.new()
var portrait := Portrait.new()
var hovered := ""
var title := Label.new()
var info := Label.new()
var tip := Label.new()
var queue_row := HBoxContainer.new()
var actions := HBoxContainer.new()
var grid := GridContainer.new()
var shown_items := []
var shown_queue := []
var shown_actions := ""
var my_strike := button("", Vector2(230, 38), Color("ff5030"))
var foe_strike := Label.new()

func setup(p: Player) -> void:
	player = p
	accent = Data.FACTIONS[p.world.teams[0].faction].color
	p.hud = self
	p.world.message.connect(func(team, text): if team == Player.TEAM: say(text))
	var over := Overlay.new()
	over.player = p
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(over)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", box(Color(0.07, 0.08, 0.1, 0.9)))
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 0)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	top.add_child(row)
	for l in [clock, power]:
		l.add_theme_font_size_override("font_size", 20)
		row.add_child(l)

	# Countdowns of both sides' superpowers, under the clock.
	var powers := VBoxContainer.new()
	powers.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	powers.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	powers.offset_top = 56
	powers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(powers)
	my_strike.pressed.connect(p.aim_strike)
	foe_strike.add_theme_stylebox_override("normal", box(Color(0.25, 0.05, 0.04, 0.85)))
	foe_strike.add_theme_color_override("font_color", Color("ff8070"))
	foe_strike.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for n in [my_strike, foe_strike]:
		powers.add_child(n)

	log_box.position = Vector2(16, 14)
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(log_box)

	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", box(Color(0.07, 0.08, 0.1, 0.96)))
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -HEIGHT
	add_child(bar)
	var line := ColorRect.new()
	line.color = accent
	line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	line.offset_bottom = 3
	bar.add_child(line)
	# Money sits in a tab on the middle of the bar's top edge.
	var tab := PanelContainer.new()
	tab.add_theme_stylebox_override("panel", box(Color(0.07, 0.08, 0.1, 0.96)))
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.custom_minimum_size.x = 136
	tab.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tab.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tab.offset_top = 0
	tab.offset_bottom = 0
	bar.add_child(tab)
	money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	money.add_theme_font_size_override("font_size", 20)
	money.add_theme_color_override("font_color", accent.lightened(0.3))
	tab.add_child(money)
	var mm := Minimap.new()
	mm.player = p
	mm.position = Vector2(8, 11)
	mm.size = Vector2(192, 192) # 3 px per fog cell
	mm.clip_contents = true
	bar.add_child(mm)
	portrait.position = Vector2(212, 14)
	portrait.size = Vector2(124, 184)
	bar.add_child(portrait)
	var mid := VBoxContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.offset_left = 350
	mid.offset_right = -590
	mid.offset_top = 14
	mid.offset_bottom = -8
	bar.add_child(mid)
	title.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_color", Color("aeb6c0"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for n in [title, info, queue_row, actions]:
		mid.add_child(n)
	tip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tip.offset_left = -580
	tip.offset_right = -10
	tip.offset_top = -34
	tip.offset_bottom = -4
	tip.add_theme_font_size_override("font_size", 14)
	tip.add_theme_color_override("font_color", Color("d8dde4"))
	bar.add_child(tip)
	grid.columns = 4
	grid.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grid.offset_left = -580
	grid.offset_top = 12
	bar.add_child(grid)

static func box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_content_margin_all(8)
	return s

static func clock_text(secs: float) -> String:
	return "%d:%02d" % [ceili(secs) / 60, ceili(secs) % 60]

static func button(text: String, size: Vector2, accent_color: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	var n := box(Color("20252c"))
	n.border_color = Color("3a424c")
	n.set_border_width_all(1)
	n.set_content_margin_all(4)
	var h := n.duplicate()
	h.border_color = accent_color
	h.bg_color = Color("2a313a")
	var x := n.duplicate()
	x.bg_color = Color("16191d")
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", x)
	return b

## A refused action: message plus a short buzz.
func deny(text: String) -> void:
	say(text)
	player.audio.play("deny", -8.0)

func say(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	log_box.add_child(l)
	if log_box.get_child_count() > 6:
		log_box.get_child(0).free()
	var t := l.create_tween()
	t.tween_interval(4.0)
	t.tween_property(l, "modulate:a", 0.0, 1.0)
	t.tween_callback(l.queue_free)

func _process(_d: float) -> void:
	var w := player.world
	var t := w.teams[Player.TEAM]
	money.text = "$%d" % t.credits
	power.text = "Power %d / %d%s" % [t.used, t.made, "  LOW" if t.low_power() else ""]
	power.add_theme_color_override("font_color", Color("ff6050") if t.low_power() else Color("c8d0d8"))
	clock.text = "%02d:%02d" % [int(w.time) / 60, int(w.time) % 60]
	_powers()
	_selection()
	_grid()
	_portrait()

func _powers() -> void:
	var b := player.world.strike_building(Player.TEAM)
	my_strike.visible = b != null
	if b:
		var ready := b.charge >= 1.0
		my_strike.text = "LAUNCH %s (T)" % b.def.strike.name.to_upper() if ready else "%s  %s" % [b.def.strike.name, clock_text(b.charge_left())]
		var face: StyleBoxFlat = my_strike.get_theme_stylebox("normal")
		face.bg_color = Color("8a1f10").lerp(Color("d8401c"), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)) if ready else Color("20252c")
	var foe := player.world.strike_building(1 - Player.TEAM)
	foe_strike.visible = foe != null
	if foe:
		foe_strike.text = "Enemy %s  %s" % [foe.def.strike.name, "READY" if foe.charge >= 1.0 else clock_text(foe.charge_left())]

## Shows the item under the mouse in the build grid, otherwise the first thing selected.
func _portrait() -> void:
	var s := player.selected
	var team: int = Player.TEAM if hovered != "" or s.is_empty() else s[0].team
	var key: String = hovered if hovered != "" else ("" if s.is_empty() else s[0].key)
	if Data.UPGRADES.has(key):
		key = Data.UPGRADES[key].unit
	portrait.subject(key, player.world.teams[team].faction)

func _selection() -> void:
	var s := player.selected
	var b := player.my_building()
	if s.is_empty():
		title.text = ""
		info.text = "Drag to select. Right click to move, attack or gather. A then click: attack-move. G then click: guard. H: headquarters."
	elif s.size() == 1:
		var e: Entity = s[0]
		title.text = e.def.name
		info.text = "Health %d / %d" % [ceili(e.hp), int(e.max_hp)]
		if e is Unit:
			info.text += "    Cost %d\n%s\nStrong: %s    Weak: %s" % [e.def.cost, e.def.role, e.def.strong, e.def.weak]
			if e.def.has("ammo"):
				info.text += "    Ammo %d / %d" % [e.ammo, e.def.ammo]
			if e.def.has("seats") and e.team == Player.TEAM:
				var names := {}
				for r in e.riders:
					names[r.def.name] = names.get(r.def.name, 0) + 1
				info.text += "\nSeats %d / %d. " % [e.def.seats - e.seats_left(), e.def.seats]
				info.text += ", ".join(names.keys().map(func(k): return "%s x%d" % [k, names[k]])) + ". Right click land to unload there." if names else "Select land units and right click this ship to board."
		elif not e.done:
			info.text += "\nUnder construction, %d%%. Right click it with an Engineer Truck to continue." % int(e.progress * 100)
		elif e.def.has("pays") and e.team == Player.TEAM:
			info.text += "\nEarns $%d every %d seconds, half as fast on low power. %d%% to the next payment." % [e.def.pays, e.def.pay_time, int(e.pay_t / e.def.pay_time * 100)]
		elif e.def.has("strike") and e.team == Player.TEAM:
			info.text += "\n%s. %s" % [e.def.role, "Ready: press T, then click the target." if e.charge >= 1.0 else "Ready in %s, half as fast on low power." % clock_text(e.charge_left())]
	else:
		title.text = "%d selected" % s.size()
		var c := {}
		for e in s:
			c[e.def.name] = c.get(e.def.name, 0) + 1
		info.text = ", ".join(c.keys().map(func(k): return "%s x%d" % [k, c[k]]))
	var q := b.queue.map(func(x): return x.key) if b else []
	if q != shown_queue:
		shown_queue = q
		_clear(queue_row)
		for i in q.size():
			var x := button(Data.item(q[i]).name, Vector2(66, 34), accent) # nine fit beside the portrait
			x.clip_text = true
			x.add_theme_font_size_override("font_size", 12)
			x.tooltip_text = Data.item(q[i]).name + ": click to cancel and refund"
			x.pressed.connect(func(): player.world.issue(Player.TEAM, {"type": "cancel", "building": player.my_building(), "index": i}))
			queue_row.add_child(x)
	if b and not b.queue.is_empty():
		info.text += "\nProducing %s, %d%%" % [Data.item(q[0]).name, int(100.0 * b.queue[0].t / Data.item(q[0]).time)]
	var kind := "building" if b else ("units" if not player.my_units().is_empty() and player.my_engineer() == null else "")
	if kind == "units" and player.my_transport():
		kind = "transport"
	if b and b.def.has("strike"):
		kind = "strike"
	if kind != shown_actions:
		shown_actions = kind
		_clear(actions)
		var list := []
		if kind == "building":
			list = [["Sell (Del)", player.sell]]
		elif kind == "strike":
			list = [["Launch (T)", player.aim_strike], ["Sell (Del)", player.sell]]
		elif kind == "units":
			list = [["Attack-move (A)", func(): player.mode = "amove"], ["Guard (G)", func(): player.mode = "guard"], ["Stop (S)", player.stop]]
		elif kind == "transport":
			list = [["Unload (U)", player.unload], ["Attack-move (A)", func(): player.mode = "amove"], ["Guard (G)", func(): player.mode = "guard"], ["Stop (S)", player.stop]]
		for a in list:
			var x := button(a[0], Vector2(120, 30), accent)
			x.pressed.connect(a[1])
			actions.add_child(x)

func _grid() -> void:
	var items := player.grid_items()
	var w := player.world
	if items != shown_items:
		shown_items = items.duplicate()
		tip.text = ""
		hovered = ""
		_clear(grid)
		for i in items.size():
			var def := _def(items[i])
			var b := button("[%s] %s\n%d" % [LETTERS[i], def.name, def.cost], Vector2(138, 46), accent)
			b.pressed.connect(func(): player.press(i, Input.is_key_pressed(KEY_SHIFT)))
			b.mouse_entered.connect(func():
				tip.text = _describe(items[i])
				hovered = items[i])
			b.mouse_exited.connect(func():
				tip.text = ""
				hovered = "")
			grid.add_child(b)
	for i in items.size():
		var def := _def(items[i])
		var need: String = def.get("needs", "")
		var ok: bool = (need == "" or w.has_built(Player.TEAM, need)) and w.teams[Player.TEAM].credits >= def.cost and not w.teams[Player.TEAM].upgrades.has(items[i]) and not (Data.BUILDINGS.has(items[i]) and w.at_limit(Player.TEAM, items[i]))
		grid.get_child(i).modulate.a = 1.0 if ok else 0.45

func _def(key: String) -> Dictionary:
	return Data.BUILDINGS[key] if Data.BUILDINGS.has(key) else Data.item(key)

func _describe(key: String) -> String:
	var d := _def(key)
	var out: String = d.name + ": " + d.get("role", "power %+d" % d.get("power", 0))
	if d.has("pays"):
		out += ".  $%d every %d seconds, half as fast on low power" % [d.pays, d.pay_time]
	if d.has("strike"):
		out += ".  Ready every %s" % clock_text(d.strike.charge)
	if d.has("strong"):
		out += ".  Strong: %s.  Weak: %s" % [d.strong, d.weak]
	if d.get("needs", "") != "":
		out += "  (needs %s)" % Data.BUILDINGS[d.needs].name
	return out

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
