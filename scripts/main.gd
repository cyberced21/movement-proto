extends Node3D
## The movement prototype: a blank gray world with three places to move in, a HUD and no art.
##   1  the Proving Lane: seven moves taught one at a time (scripts/proving.gd)
##   2  the Gauntlet: every move in one timed run (scripts/proving.gd)
##   3  the ring course and free-play blocks (_build_course, _build_extras)
## You start in the Proving Lane.
##
## R  start the current place over    F  back to the last checkpoint    H  hide / show the help
## Esc frees the mouse; click to capture it again.

enum Area { LANE, GAUNTLET, RINGS }

const SPAWN := Vector3(0, 0.1, 0)
const SPAWN_FACING := Vector3(0, 0, -1)
const FALL_Y := -25.0
const GRID_TEX_SIZE := 128
const AREA_NAMES := ["Proving Lane", "Gauntlet", "Ring course"]

var player: Player
var course: Course
var proving: Proving
var feel: FeelPanel
var area := Area.LANE
var _grid: ImageTexture
var _hud_time: Label
var _hud_info: Label
var _hud_help: Label
var _hud_banner: Label
var _crosshair: Control
var _banner_left := 0.0


func _enter_tree() -> void:
	_add_inputs()


func _ready() -> void:
	_grid = _make_grid()
	_build_environment()
	_build_course()
	_build_extras()
	proving = Proving.new()
	proving.name = "Proving"
	proving.main = self
	add_child(proving)
	proving.build()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	course.player = player
	proving.player = player
	proving.gauntlet.player = player
	course.finished.connect(_on_finished)
	proving.gauntlet.finished.connect(_on_finished)
	feel = FeelPanel.new()
	feel.name = "FeelPanel"
	feel.player = player
	add_child(feel)
	feel.preset = Feel.load_saved(player)
	feel.preset_changed.connect(func(n: String) -> void: _banner("Feel: " + n, 1.5))
	_build_hud()
	go(Area.LANE)


## Travels to an area's start and starts it over.
func go(to: Area) -> void:
	area = to
	match to:
		Area.LANE:
			proving.reset_lane()
			var at := proving.lane_start()
			player.teleport(at[0], at[1])
		Area.GAUNTLET:
			var at: Array = proving.gauntlet.start_point
			player.teleport(at[0], at[1])
			proving.gauntlet.reset()
		Area.RINGS:
			player.teleport(SPAWN, SPAWN_FACING)
			course.reset()
	_banner(AREA_NAMES[to], 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_1:
			go(Area.LANE)
		KEY_2:
			go(Area.GAUNTLET)
		KEY_3:
			go(Area.RINGS)
		KEY_R:
			go(area)
		KEY_F:
			_respawn()
		KEY_H:
			_hud_help.visible = not _hud_help.visible
		KEY_TAB:
			feel.toggle()
		KEY_BRACKETLEFT:
			feel.cycle(-1)
		KEY_BRACKETRIGHT:
			feel.cycle(1)


func _physics_process(_delta: float) -> void:
	var p := player.global_position
	var fell := p.y < FALL_Y
	if area != Area.RINGS and proving.fallen(p) and (proving.in_lane(p) or proving.in_gauntlet(p)):
		fell = true
	if fell:
		_respawn()


func _respawn() -> void:
	var at: Array
	match area:
		Area.LANE:
			at = proving.lane_respawn()
		Area.GAUNTLET:
			at = proving.gauntlet.respawn_point()
		Area.RINGS:
			at = course.respawn_point()
	if at.is_empty():
		go(area)
	else:
		player.teleport(at[0], at[1])


func _active_course() -> Course:
	return proving.gauntlet if area == Area.GAUNTLET else course


func _process(delta: float) -> void:
	if area == Area.LANE:
		_hud_time.text = "Proving Lane   %s" % proving.bay_name()
	else:
		var c := _active_course()
		_hud_time.text = "%s   %s   ring %d / %d   best %s" % [AREA_NAMES[area], _clock(c.time), c.next,
			c.rings.size(), _clock(c.best) if c.best < INF else "--"]
	_hud_info.text = "%4.1f m/s   %s\nfeel: %s" % [player.speed(), player.state_name(), feel.preset]
	_banner_left -= delta
	_hud_banner.visible = _banner_left > 0.0
	_crosshair.modulate = Color(1.0, 0.62, 0.15) if _grapple_in_reach() else Color(1, 1, 1, 0.8)


func _on_finished(time: float, best: float, new_best: bool) -> void:
	_banner(("New best!  %s" % _clock(time)) if new_best else ("%s   (best %s)" % [_clock(time), _clock(best)]), 4.0)


func _banner(text: String, seconds: float) -> void:
	_hud_banner.text = text
	_banner_left = seconds


func _grapple_in_reach() -> bool:
	var cam := player.camera
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * Grapple.RANGE, 1, [player.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func _clock(t: float) -> String:
	return "%d:%05.2f" % [int(t / 60.0), fmod(t, 60.0)]


# --- input ----------------------------------------------------------------------------------

func _add_inputs() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL, KEY_C], "grapple": [KEY_G],
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k: Key in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("grapple", right)


# --- the world ------------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.52, 0.56, 0.62)
	sky_mat.sky_horizon_color = Color(0.78, 0.79, 0.8)
	sky_mat.ground_horizon_color = Color(0.7, 0.7, 0.7)
	sky_mat.ground_bottom_color = Color(0.4, 0.4, 0.4)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.76, 0.78)
	env.fog_density = 0.0025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)


## A soft two-tone grid, so you can read distance and speed on blank gray.
func _make_grid() -> ImageTexture:
	var img := Image.create(GRID_TEX_SIZE, GRID_TEX_SIZE, true, Image.FORMAT_RGB8)
	var half := GRID_TEX_SIZE / 2
	for y in GRID_TEX_SIZE:
		for x in GRID_TEX_SIZE:
			var v := 0.82 if ((x < half) == (y < half)) else 0.74
			if x % half < 2 or y % half < 2:
				v = 0.6
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _grid
	m.albedo_color = c
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.25  # one checker = 2 m
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## A solid box: `bottom` centre-bottom point (or centre if `centred`), `size`, a gray `shade`.
## `tint` (if given) colours it instead of gray.
func box(at: Vector3, size: Vector3, shade := 0.7, rot := Vector3.ZERO, centred := false,
		tint := Color(0, 0, 0, 0)) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _material(tint if tint.a > 0.0 else Color(shade, shade, shade))
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.rotation = rot
	body.global_position = at if centred else at + Vector3.UP * size.y / 2.0
	return body


## The route (12 rings), start to finish:
## 1 the start gate; 2 up the stairs (mantle); 3 grapple up the tower; 4-5 swing under the floating
## blocks; 6 onto the big pillar; 7 slide down the ramp; 8-9 the wall-run corridor (rings high on
## alternate walls); 10 the dash gap; 11 swing under the long beam; 12 the finish by the start.
func _build_course() -> void:
	box(Vector3(0, -1, 0), Vector3(320, 1, 320), 0.62)  # the ground
	# stairs: 1.8 m steps (jump + mantle), a landing on top
	for i in 3:
		box(Vector3(0, 0, -20 - i * 4), Vector3(8, 1.8 * (i + 1), 4), 0.72)
	box(Vector3(0, 0, -34), Vector3(8, 7.2, 8), 0.72)
	# the tower
	box(Vector3(0, 0, -56), Vector3(8, 20, 8), 0.68)
	# floating blocks to swing from
	for p: Vector3 in [Vector3(14, 26, -70), Vector3(30, 27, -66), Vector3(44, 25, -54)]:
		box(p, Vector3(3, 3, 3), 0.55, Vector3.ZERO, true)
	# the big pillar, and the ramp down off it
	box(Vector3(52, 0, -44), Vector3(12, 14, 12), 0.68)
	var run := 30.0
	var drop := 14.0
	var angle := atan2(drop, run)
	var length := sqrt(run * run + drop * drop) + 1.0
	box(Vector3(52, drop / 2.0 - 0.5 * cos(angle), -38 + run / 2.0), Vector3(8, 1, length), 0.72,
		Vector3(angle, 0, 0), true)
	# the wall-run corridor
	for x: float in [46.5, 57.5]:
		box(Vector3(x, 0, 26), Vector3(1, 7, 36), 0.66)
	# the dash gap: a step, platform A, 10 m of nothing, platform B
	box(Vector3(52, 0, 46.5), Vector3(8, 1.5, 3), 0.72)
	box(Vector3(52, 0, 52), Vector3(8, 3, 8), 0.72)
	box(Vector3(52, 0, 70), Vector3(8, 3, 8), 0.72)
	# the long beam on two pillars
	box(Vector3(42, 0, 82), Vector3(2, 18, 2), 0.66)
	box(Vector3(8, 0, 82), Vector3(2, 18, 2), 0.66)
	box(Vector3(25, 18.75, 82), Vector3(36, 1.5, 1.5), 0.55, Vector3.ZERO, true)

	course = Course.new()
	course.name = "Course"
	add_child(course)
	course.build([
		Vector3(0, 2.2, -12),     # 1 start gate
		Vector3(0, 9.0, -36),     # 2 top of the stairs
		Vector3(0, 22.2, -56),    # 3 over the tower
		Vector3(14, 21, -68),     # 4 under block 1
		Vector3(30, 22, -64),     # 5 under block 2
		Vector3(52, 16.2, -42),   # 6 the big pillar
		Vector3(52, 1.8, -4),     # 7 bottom of the ramp
		Vector3(48.6, 4.6, 18),   # 8 high on the left wall
		Vector3(55.4, 4.6, 32),   # 9 high on the right wall
		Vector3(52, 4.6, 61),     # 10 over the dash gap
		Vector3(25, 9, 80),       # 11 under the beam
		Vector3(0, 3, 40),        # 12 finish
	], {0: 3.0, 11: 3.2})


## Free play around the course: scattered blocks and towers, wall pairs, a few overhangs.
func _build_extras() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed := 0
	while placed < 70:
		var p := Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150))
		if p.x > -18 and p.x < 68 and p.z > -85 and p.z < 95:
			continue  # keep the course clear
		if p.length() < 14:
			continue
		var kind := rng.randi() % 5
		match kind:
			0:  # a block to mantle
				box(p, Vector3(rng.randf_range(2, 6), rng.randf_range(0.8, 2.2), rng.randf_range(2, 6)), 0.72,
					Vector3(0, rng.randf() * PI, 0))
			1:  # a tower to grapple
				var w := rng.randf_range(3, 7)
				box(p, Vector3(w, rng.randf_range(10, 32), w), 0.66)
			2:  # a wall pair to wall-run between
				var yaw := rng.randf() * PI
				var side := Vector3(cos(yaw), 0, -sin(yaw)) * 4.5
				for s in [-1.0, 1.0]:
					box(p + side * s, Vector3(1, 6, 24), 0.66, Vector3(0, yaw, 0))
			3:  # a floating block
				box(p + Vector3.UP * rng.randf_range(14, 26), Vector3.ONE * rng.randf_range(2, 4), 0.55,
					Vector3.ZERO, true)
			4:  # a ramp
				var a := deg_to_rad(rng.randf_range(12, 28))
				var l := rng.randf_range(10, 22)
				var yaw := rng.randf() * TAU
				box(p + Vector3.UP * (sin(a) * l / 2.0), Vector3(6, 0.8, l), 0.72, Vector3(a, yaw, 0), true)
		placed += 1


# --- HUD ------------------------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_hud_time = _label(layer, 30, Control.PRESET_TOP_WIDE, Vector2(0, 18))
	_hud_info = _label(layer, 22, Control.PRESET_BOTTOM_LEFT, Vector2(24, -24))
	_hud_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hud_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud_banner = _label(layer, 54, Control.PRESET_HCENTER_WIDE, Vector2(0, -140))
	_hud_banner.visible = false
	_hud_help = _label(layer, 18, Control.PRESET_TOP_LEFT, Vector2(24, 20))
	_hud_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hud_help.text = "\n".join([
		"WASD move   Shift sprint   Space jump   Ctrl/C crouch, slide",
		"Jump at a ledge pushing forward: mantle",
		"Shift in the air: dash (once per jump)",
		"Jump along a wall at speed: wall-run, jump again to kick off",
		"Right mouse / G: grappling hook. Hold to reel, let go to fly on, Space to kick off",
		"Crosshair turns orange when the hook can reach",
		"",
		"Blue walls are for running on, orange blocks for hooking.",
		"Tab: the feel panel (presets and every movement variable)   [ ] switch feel preset",
		"",
		"1 Proving Lane (lessons)   2 Gauntlet (timed)   3 Ring course",
		"R start over   F back to the last checkpoint   H hide this   Esc free the mouse",
	])
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(func() -> void:
		_crosshair.draw_circle(Vector2.ZERO, 3.0, Color.WHITE)
		_crosshair.draw_arc(Vector2.ZERO, 11.0, 0.0, TAU, 32, Color.WHITE, 1.5, true))
	layer.add_child(_crosshair)


func _label(parent: Node, size: int, preset: Control.LayoutPreset, offset: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	l.position += offset
	return l
