class_name Course
extends Node3D
## A timed ring course: fly through the rings in order. The clock starts at the first ring and
## stops at the last; the best time is kept in user://best.cfg. The next ring glows, the one after
## is outlined, the rest are faint; rings you've passed vanish.
## A ring counts when your chest crosses its plane inside its circle between two physics ticks,
## so even at rope speed (28 m/s, about half a metre a tick) nothing is missed.

signal finished(time: float, best: float, new_best: bool)

const SAVE := "user://best.cfg"
const NEXT_COLOR := Color(1.0, 0.62, 0.15)
const SOON_COLOR := Color(1.0, 0.85, 0.6)
const LATER_COLOR := Color(0.85, 0.85, 0.85)

var player: Player
var rings: Array[Dictionary] = []  # {at, normal, radius, node}
## Where a fall puts you back after each ring (feet, facing), if given; else just before the ring.
var respawns: Array = []
var start_point: Array = []  # feet, facing: where R puts you
var next := 0
var time := 0.0
var running := false
var best := INF
var _last_chest := Vector3.ZERO


## Each course keeps its best time under its own node name ("course", "gauntlet").
func _section() -> String:
	return String(name).to_lower()


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		best = float(cfg.get_value(_section(), "best", INF))


## Builds the rings from centres (and optional radii). Each faces along the line through its
## neighbours, so you fly straight through.
func build(points: Array, radii: Dictionary = {}) -> void:
	_load_best()
	for i in points.size():
		var at: Vector3 = points[i]
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var nxt: Vector3 = points[mini(i + 1, points.size() - 1)]
		var n := (nxt - prev).normalized() if i > 0 and i < points.size() - 1 \
			else ((nxt - at) if i == 0 else (at - prev)).normalized()
		var r: float = radii.get(i, 2.2)
		var node := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.12
		torus.outer_radius = r + 0.12
		torus.rings = 48
		torus.ring_segments = 10
		node.mesh = torus
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		# the torus lies in the XZ plane (its axis is Y): turn Y onto the ring's normal
		var y := n
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		node.global_transform = Transform3D(Basis(x, y, z), at)
		var label := Label3D.new()
		label.text = str(i + 1) if i < points.size() - 1 else "FINISH"
		label.font_size = 96
		label.pixel_size = 0.01
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.position = Vector3(0, r + 0.6, 0)
		label.top_level = true
		node.add_child(label)
		label.global_position = at + Vector3.UP * (r + 0.6)
		rings.append({"at": at, "normal": n, "radius": r, "node": node, "material": m, "label": label})
	reset()


func reset() -> void:
	next = 0
	time = 0.0
	running = false
	_last_chest = _chest()
	_paint()


## Where to put the player back after a fall: just before the last ring passed, facing the next.
func respawn_point() -> Array:
	if next == 0:
		return start_point
	if next - 1 < respawns.size():
		return respawns[next - 1]
	var last: Dictionary = rings[next - 1]
	var n: Vector3 = last["normal"]
	return [last["at"] - Vector3.UP * 1.2, (rings[mini(next, rings.size() - 1)]["at"] - last["at"]).normalized() if next < rings.size() else n]


func next_ring() -> Dictionary:
	return rings[next] if next < rings.size() else {}


func _physics_process(delta: float) -> void:
	if player == null or rings.is_empty():
		return
	if running:
		time += delta
	var chest := _chest()
	if next < rings.size():
		var r: Dictionary = rings[next]
		var c: Vector3 = r["at"]
		var n: Vector3 = r["normal"]
		var d0 := (_last_chest - c).dot(n)
		var d1 := (chest - c).dot(n)
		if d0 * d1 <= 0.0 and absf(d0 - d1) > 0.0001:
			var hit := _last_chest.lerp(chest, d0 / (d0 - d1))
			if hit.distance_to(c) <= float(r["radius"]):
				_pass()
	_last_chest = chest


func _chest() -> Vector3:
	return player.global_position + Vector3.UP * 1.1 if player else Vector3.ZERO


func _pass() -> void:
	if next == 0:
		running = true
		time = 0.0
	next += 1
	_chime(next == rings.size())
	if next == rings.size():
		running = false
		var new_best := time < best
		if new_best:
			best = time
			var cfg := ConfigFile.new()
			cfg.load(SAVE)
			cfg.set_value(_section(), "best", best)
			cfg.save(SAVE)
		finished.emit(time, best, new_best)
	_paint()


func _paint() -> void:
	for i in rings.size():
		var r: Dictionary = rings[i]
		var node: MeshInstance3D = r["node"]
		var m: StandardMaterial3D = r["material"]
		node.visible = i >= next
		(r["label"] as Label3D).visible = i >= next and i <= next + 1
		if i == next:
			m.albedo_color = NEXT_COLOR
		elif i == next + 1:
			m.albedo_color = Color(SOON_COLOR, 0.7)
		else:
			m.albedo_color = Color(LATER_COLOR, 0.25)


## A short bright blip, higher for the finish (generated: no sound files needed).
func _chime(last: bool) -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.5
	var p := AudioStreamPlayer.new()
	p.stream = gen
	p.volume_db = -10.0
	add_child(p)
	p.play()
	var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
	var notes := [880.0, 1320.0] if not last else [880.0, 1108.7, 1320.0, 1760.0]
	var per := int(gen.mix_rate * 0.07)
	for f: float in notes:
		for s in per:
			var t := float(s) / gen.mix_rate
			var env := exp(-t * 30.0)
			var v := sin(TAU * f * t) * env * 0.6
			pb.push_frame(Vector2(v, v))
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)
