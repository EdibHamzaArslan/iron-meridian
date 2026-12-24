class_name Audio extends Node
## Plays effects by distance from the camera, and the music loop.

const VOICES := 20
const HEARING := 75.0

var player: Player
var streams := {}
var voices: Array[AudioStreamPlayer] = []
var last := {} ## sound -> time it last started, so volleys do not stack up
var music := AudioStreamPlayer.new()
var played := {}

func setup(p: Player) -> void:
	player = p
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	var tune: AudioStreamWAV = load("res://sounds/music.wav")
	tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tune.loop_end = int(tune.get_length() * tune.mix_rate)
	music.stream = tune
	music.volume_db = -16.0
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)
	music.play()
	p.world.fired.connect(_on_fired)
	p.world.exploded.connect(func(at, size): if p.world.teams[Player.TEAM].fog_at(Vector2(at.x, at.z)) == 2: at_point("bigboom" if size >= 4.0 else "boom", Vector2(at.x, at.z), -8.0 if size < 1.0 else -2.0))
	p.world.message.connect(_on_message)

func _on_fired(e: Entity, _to: Vector3) -> void:
	if e.visible:
		var s: String = {"bullet": "rifle", "shell": "cannon", "missile": "missile", "blast": "rocket"}[e.def.dtype]
		at_point(s, e.pos, -7.0)

func _on_message(team: int, text: String) -> void:
	if team != Player.TEAM:
		return
	if "attack" in text:
		play("alert", -6.0)
	elif "ready" in text or "researched" in text:
		play("ready", -9.0)

func at_point(sound: String, p: Vector2, db := 0.0) -> void:
	var gap := p.distance_to(player.focus)
	if gap < HEARING:
		play(sound, db - gap * 0.22 - (player.zoom - 18.0) * 0.1, randf_range(0.92, 1.08))

func play(sound: String, db := -6.0, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - last.get(sound, -1000) < 55:
		return
	for v in voices:
		if not v.playing:
			if not streams.has(sound):
				streams[sound] = load("res://sounds/%s.wav" % sound)
			last[sound] = now
			played[sound] = played.get(sound, 0) + 1
			v.stream = streams[sound]
			v.volume_db = db
			v.pitch_scale = pitch
			v.play()
			return

## The short reply a unit gives when selected or ordered.
func reply(e: Entity) -> void:
	if e is Unit:
		play({"inf": "inf", "veh": "veh", "ship": "veh"}.get(e.def.kind, "air"), -8.0, randf_range(0.95, 1.06))
	else:
		play("click", -8.0)
