class_name Player
extends CharacterBody3D
## First-person movement, lifted from project-serotonin before the "calm feel" pass (commit
## ca9d2e0, Oct 2026), with the grappling hook from 3fb3f87 added on top. Everything game-specific
## (tools, gathering, fishing, water, villagers, saves) is gone; only moving is left.
##
## WASD move, mouse look, Shift sprint, Space jump, Ctrl / C crouch (slide while sprinting).
## Jump at a ledge while pushing forward to mantle. Shift in the air to dash (once per airtime).
## Jump alongside a wall at speed to wall-run; jump again to kick off.
## Right mouse / G: the grappling hook (hold to reel, let go to fly on, jump to kick off the rope).
##
## Movement keeps momentum: speed above running pace bleeds off slowly on the ground and not at
## all in the instant after landing, so jumping right as you land (bunny hop) keeps it and adds a
## little, up to max_speed. Jumping out of a slide keeps the slide's speed (slide cancel); landing
## with crouch held at speed drops straight into a slide. In the air, steering turns your velocity
## without losing speed. See _move.
##
## Physics interpolation is on for the body; the eye (Head) is placed every rendered frame from
## the body's interpolated position plus the current look angles (see _process).

enum State { NORMAL, SLIDE, WALLRUN, MANTLE }

@export_group("Look")
@export var mouse_sensitivity := 0.0025
@export_range(1.0, 89.0) var max_pitch_deg := 88.0
@export var base_fov := 85.0

@export_group("Ground")
@export var walk_speed := 4.5
@export var sprint_speed := 7.0
@export var ground_accel := 45.0
@export var ground_friction := 55.0

@export_group("Air")
@export var air_accel := 12.0
@export var jump_velocity := 5.2
## Gravity multiplier while falling (snappier arc).
@export var fall_gravity_mult := 1.6
## Releasing jump early multiplies upward speed by this (variable jump height).
@export_range(0.0, 1.0) var jump_cut := 0.5
## Seconds after walking off a ledge you can still jump.
@export var coyote_time := 0.1
## Seconds a jump press is remembered before landing.
@export var jump_buffer := 0.12

@export_group("Momentum")
## Hard cap on horizontal speed (m/s); the rope lets you go faster (Grapple.MAX_SPEED).
@export var max_speed := 16.0
## Seconds after landing in which a jump keeps all speed and friction is off.
@export var bhop_window := 0.12
## m/s added by a clean bunny hop above walk speed.
@export var bhop_gain := 0.6
## m/s² overspeed bleeds off on the ground (x2.5 with no input).
@export var overspeed_decay := 5.0
## rad/s you can turn overspeed on the ground.
@export var ground_steer := 4.0
## rad/s you can turn your velocity in the air.
@export var air_control := 3.2
## m/s² pulling back slows you in the air.
@export var air_brake := 8.0
## m/s added when jumping out of a slide.
@export var slide_jump_boost := 1.2

@export_group("Momentum feel")
## Scales gravity (1 = 9.8 m/s²).
@export var gravity_scale := 1.0
## Near the top of a jump (|vertical speed| < 1.5 m/s) gravity is cut by this share: a hang.
@export_range(0.0, 0.9) var apex_hang := 0.0
## How the air works. 0 steer: your velocity turns toward your keys at air_control rad/s, keeping
## its speed. 1 strafe: classic arena-shooter air acceleration. Only the part of your speed along
## your keys is topped up, to air_wishspeed, so you gain speed by strafing and turning the mouse
## together.
@export_range(0, 1) var air_model := 0
## (strafe air) The most speed the air tops up along your keys (m/s). Small = strafe-jump gains.
@export var air_wishspeed := 30.0
## (steer air) Turning gets harder the faster you go: control / (1 + falloff × overspeed ratio).
## High = committed momentum: you need the ground (a hop) to change direction.
@export var air_turn_falloff := 0.0
## Share of horizontal speed lost per second in the air.
@export var air_drag := 0.0
## How a jump off the ground re-aims your speed toward your keys: 0 keeps your direction, 1 points
## all of it where you press (the "hop to turn" reset).
@export_range(0.0, 1.0) var jump_redirect := 0.0
## Extra jumps in the air (double jump = 1). Each re-aims your speed by air_jump_redirect.
@export_range(0, 3) var air_jumps := 0
@export_range(0.0, 1.0) var air_jump_redirect := 0.7
## How the ground works. 0 ease: speed moves toward the target at ground_accel / ground_friction
## (m/s²), and overspeed bleeds at overspeed_decay. 1 classic: friction takes a share of speed per
## second (quake_friction, never less than stop_speed's worth) and keys add quake_accel × target
## speed per second.
@export_range(0, 1) var ground_model := 0
@export var quake_friction := 6.0
@export var stop_speed := 3.0
@export var quake_accel := 10.0
## m/s added along the wall when a wall-run starts.
@export var wallrun_gain := 0.0

@export_group("Air dash")
@export var dash_enabled := true
## The dash's minimum speed (m/s); faster than that, it keeps your speed and re-aims it.
@export var dash_speed := 12.0
@export var dash_lift := 1.5
@export var dash_float := 0.18

@export_group("Wall run")
@export var wallrun_enabled := true
## Speed along the wall needed to start a run.
@export var wallrun_min_speed := 5.5
@export var wallrun_speed := 8.0
@export var wallrun_max_time := 1.2
## Upward kick when the run starts.
@export var wallrun_lift := 3.0
## How fast you slide down by the end of the run.
@export var wallrun_sink := 2.5
@export var wall_jump_push := 5.5
@export var wallrun_roll_deg := 10.0

@export_group("Speed feel")
## Extra FOV (degrees) at max speed.
@export var speed_fov_kick := 14.0

@export_group("View feel")
@export var head_bob := 0.035
@export var landing_dip := 0.012
@export var strafe_lean_deg := 1.2

@export_group("Crouch / slide")
@export var crouch_speed := 2.5
@export var crouch_transition := 0.12
## One-off speed added when a slide starts.
@export var slide_boost := 2.5
@export var slide_boost_cooldown := 0.8
## Deceleration while sliding (m/s²); low = long slides.
@export var slide_friction := 4.0
## How much slopes speed you up / slow you down while sliding.
@export var slide_gravity := 1.0
@export var slide_steer := 4.0
## Below this speed the slide ends.
@export var slide_min_speed := 3.0
@export var slide_fov_kick := 10.0
@export var slide_roll_deg := 3.0

@export_group("Mantle")
## How far ahead to look for a ledge.
@export var mantle_reach := 0.8
## Ledges lower than this aren't mantled (just walk / step up).
@export var mantle_min_height := 0.45
@export var mantle_max_height := 2.2
## Seconds of pull-up per metre climbed.
@export var mantle_time_per_m := 0.18

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.0
const STAND_EYE := 1.6
const CROUCH_EYE := 0.9
const RADIUS := 0.35
const WALK_STRIDE := 1.4  # m per footstep (head bob cadence)
const SPRINT_STRIDE := 1.9
const WORLD_MASK := 1
const SPEED_LINES := preload("res://shaders/speed_lines.gdshader")
const WIND := preload("res://audio/wind_loop.wav")
const SLIDE_LOOP := preload("res://audio/slide_loop.wav")
const MANTLE_SOUNDS := [preload("res://audio/mantle_01.wav"), preload("res://audio/mantle_02.wav"),
	preload("res://audio/mantle_03.wav"), preload("res://audio/mantle_04.wav")]

var head: Node3D
var camera: Camera3D
var body_collision: CollisionShape3D
var body_shape: CapsuleShape3D
var grapple: Grapple
## A panel (the feel panel) has the mouse: clicks don't capture it.
var ui_open := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote := 0.0
var _jump_buffer := 0.0
var _state := State.NORMAL
var _crouch := 0.0  # 0 = standing, 1 = fully crouched
var _slide_boost_cooldown := 0.0
var _since_land := 1.0  # time on the ground since the last landing (bunny-hop window)
var _dashed := false  # dash used this airtime
var _air_jumps_left := 0
var _dash_float_left := 0.0
var _fov_punch := 0.0
var _fov := 85.0
var _shake := 0.0
var _wall_normal := Vector3.ZERO
var _last_wall_normal := Vector3.ZERO  # can't run the same wall twice in one airtime
var _wall_side := 0.0  # +1 wall on the right, -1 on the left
var _wallrun_time := 0.0
var _wallrun_cooldown := 0.0
var _wind: AudioStreamPlayer
var _slide_audio: AudioStreamPlayer
var _mantle_audio: AudioStreamPlayer
var _speed_lines: ShaderMaterial
var _stand_probe := CapsuleShape3D.new()
var _mantle_tween: Tween

# the eye (see _process)
var _pitch := 0.0
var _roll := 0.0  # slide roll
var _lean := 0.0  # strafe lean
var _eye := STAND_EYE
var _move_input := Vector2.ZERO
var _bob_phase := 0.0
var _bob_amp := 0.0
var _dip := 0.0  # landing dip spring (m, + = down)
var _dip_vel := 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = WORLD_MASK
	floor_snap_length = 0.3
	body_shape = CapsuleShape3D.new()
	body_shape.radius = RADIUS
	body_shape.height = STAND_HEIGHT
	body_collision = CollisionShape3D.new()
	body_collision.shape = body_shape
	body_collision.position.y = STAND_HEIGHT / 2.0
	add_child(body_collision)
	_stand_probe.radius = RADIUS - 0.01
	_stand_probe.height = STAND_HEIGHT
	# the eye is placed by hand each frame (see _process)
	head = Node3D.new()
	head.name = "Head"
	head.top_level = true
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(head)
	camera = Camera3D.new()
	camera.fov = base_fov
	camera.near = 0.05
	camera.far = 600.0
	head.add_child(camera)
	camera.make_current()
	_fov = base_fov
	grapple = Grapple.new()
	grapple.name = "Grapple"
	grapple.player = self
	add_child(grapple)
	_build_feel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Jump to `to` (feet), facing along `facing` if given.
func teleport(to: Vector3, facing := Vector3.ZERO) -> void:
	if _mantle_tween and _mantle_tween.is_valid():
		_mantle_tween.kill()
	grapple.cancel()
	global_position = to
	velocity = Vector3.ZERO
	_state = State.NORMAL
	if facing.length() > 0.01:
		rotation.y = atan2(-facing.x, -facing.z)
		_pitch = 0.0
	reset_physics_interpolation()


func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func state_name() -> String:
	if grapple.hooked():
		return "rope"
	if grapple.flung and not is_on_floor():
		return "flung"
	return ["normal", "slide", "wallrun", "mantle"][_state]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.relative.x * mouse_sensitivity)
		var limit := deg_to_rad(max_pitch_deg)
		_pitch = clampf(_pitch - motion.relative.y * mouse_sensitivity, -limit, limit)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The eye, every rendered frame.
func _process(delta: float) -> void:
	var spd := speed()
	var grounded := (is_on_floor() and _state == State.NORMAL) or _state == State.WALLRUN
	# head bob: one soft dip per footstep, scaled by speed, gone when standing still or airborne
	var bob_target := 0.0
	if grounded and spd > 0.5:
		bob_target = head_bob * clampf(spd / sprint_speed, 0.0, 1.0) * (0.5 if _crouch > 0.5 else 1.0)
	_bob_amp = lerpf(_bob_amp, bob_target, 1.0 - exp(-8.0 * delta))
	var run := clampf(inverse_lerp(walk_speed, sprint_speed, spd), 0.0, 1.0) if sprint_speed > walk_speed + 0.01 \
		else (1.0 if spd > walk_speed else 0.0)  # (some feels run and walk at one speed)
	_bob_phase = fmod(_bob_phase + spd / lerpf(WALK_STRIDE, SPRINT_STRIDE, run) * PI * delta, TAU)
	var bob := (0.5 - absf(sin(_bob_phase))) * _bob_amp
	# landing dip: a critically damped spring back up, stepped with its exact solution
	var w := sqrt(90.0)
	var decay := exp(-w * delta)
	var k := _dip_vel + w * _dip
	_dip_vel = (_dip_vel - w * k * delta) * decay
	_dip = (_dip + k * delta) * decay
	# lean into strafes; tilt away from a wall you're running on
	var lean_target := -_move_input.x * deg_to_rad(strafe_lean_deg) if grounded else 0.0
	if _state == State.WALLRUN:
		lean_target = _wall_side * deg_to_rad(wallrun_roll_deg)
	_lean = lerp_angle(_lean, lean_target, 1.0 - exp(-6.0 * delta))
	# a little shake (dash)
	_shake = move_toward(_shake, 0.0, 3.0 * delta)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * _shake * 0.02

	var feet := get_global_transform_interpolated().origin
	head.global_transform = Transform3D(
		Basis.from_euler(Vector3(_pitch - _dip * 0.6 + jitter.y, rotation.y + jitter.x, _roll + _lean)),
		feet + Vector3.UP * (_eye + bob - _dip))
	camera.fov = _fov
	_update_speed_feel(delta, spd)


## Rushing wind and faint speed lines, both growing from running pace up to max speed.
func _update_speed_feel(delta: float, spd: float) -> void:
	var t := smoothstep(sprint_speed + 0.5, max_speed, spd)
	var db := lerpf(-38.0, -6.0, t)
	_wind.volume_db = move_toward(_wind.volume_db, db, 60.0 * delta)
	_wind.pitch_scale = lerpf(0.85, 1.25, t)
	var audible := _wind.volume_db > -37.0
	if audible and not _wind.playing:
		_wind.play(randf() * 2.0)
	elif not audible and _wind.playing:
		_wind.stop()
	var current: float = _speed_lines.get_shader_parameter("intensity")
	_speed_lines.set_shader_parameter("intensity", lerpf(current, t, 1.0 - exp(-6.0 * delta)))


func _build_feel() -> void:
	for s: AudioStreamWAV in [WIND, SLIDE_LOOP]:  # seamless loops; loop them without import settings
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_wind = AudioStreamPlayer.new()
	_wind.stream = WIND
	_wind.volume_db = -40.0
	add_child(_wind)
	_slide_audio = AudioStreamPlayer.new()
	_slide_audio.stream = SLIDE_LOOP
	add_child(_slide_audio)
	var mantle := AudioStreamRandomizer.new()
	for s: AudioStream in MANTLE_SOUNDS:
		mantle.add_stream(-1, s)
	mantle.random_pitch = 1.08
	_mantle_audio = AudioStreamPlayer.new()
	_mantle_audio.stream = mantle
	_mantle_audio.volume_db = -6.0
	add_child(_mantle_audio)
	var layer := CanvasLayer.new()
	layer.name = "SpeedLines"
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_lines = ShaderMaterial.new()
	_speed_lines.shader = SPEED_LINES
	_speed_lines.set_shader_parameter("intensity", 0.0)
	rect.material = _speed_lines
	layer.add_child(rect)
	add_child(layer)


## A soft knock to the view on touching down, harder the faster you fell.
func _land_dip(fall_speed: float) -> void:
	_dip_vel += clampf(fall_speed, 0.0, 16.0) * landing_dip * 12.0


func _physics_process(delta: float) -> void:
	if _state != State.MANTLE:
		grapple.tick(delta, camera.global_position, -camera.global_basis.z)
		_move(delta)
	_update_crouch(delta)


func _move(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_move_input = input
	var wish_dir := transform.basis * Vector3(input.x, 0.0, input.y)
	var wish := Vector2(wish_dir.x, wish_dir.z)
	_wallrun_cooldown -= delta
	var on_rope := grapple.hooked()
	var flung := grapple.flung

	# gravity + coyote time (no heavier fall on the rope or flung off it: you arc)
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = coyote_time
		_since_land += delta
		_dashed = false
		_air_jumps_left = air_jumps
		_last_wall_normal = Vector3.ZERO
	else:
		_coyote -= delta
		if _state != State.WALLRUN:  # the wall run handles its own vertical speed
			var g := _gravity * gravity_scale * (fall_gravity_mult if velocity.y < 0.0 and not on_rope and not flung else 1.0)
			if absf(velocity.y) < 1.5 and not on_rope:
				g *= 1.0 - apex_hang
			if _dash_float_left > 0.0:
				_dash_float_left -= delta
				g *= 0.15
			velocity.y -= g * delta

	# mantle: jump at a ledge while pushing forward (on the ground, in the air or off the rope)
	_jump_buffer -= delta
	if Input.is_action_just_pressed("jump") and not on_rope:
		_jump_buffer = jump_buffer
	var wants_mantle := input.y < -0.3 and _state != State.WALLRUN \
		and (_jump_buffer > 0.0 or (not on_floor and (Input.is_action_pressed("jump") or on_rope or flung)))
	if wants_mantle and _try_mantle():
		return

	var horizontal := Vector2(velocity.x, velocity.z)

	# air dash: Shift in the air, once per airtime, toward where you're looking
	if dash_enabled and not on_floor and not on_rope and _state == State.NORMAL and not _dashed \
			and Input.is_action_just_pressed("sprint"):
		horizontal = _dash(horizontal)

	# jumps: off a wall, or off the ground (keeping speed: bunny hop, slide cancel)
	var jumped := false
	if _state == State.WALLRUN and _jump_buffer > 0.0:
		horizontal = _wall_jump(horizontal)
		jumped = true
	elif _jump_buffer > 0.0 and _coyote > 0.0 and not on_rope and _can_stand():
		var spd := horizontal.length()
		if _state == State.SLIDE:
			spd += slide_jump_boost  # slide cancel: keep the slide's speed, plus a kick
		elif on_floor and _since_land <= bhop_window and spd > walk_speed:
			spd += bhop_gain  # clean hop
		if horizontal.length() > 0.01:
			horizontal = _redirect(horizontal.normalized(), wish, jump_redirect) * minf(spd, _speed_cap())
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		_state = State.NORMAL
		jumped = true
	elif _jump_buffer > 0.0 and not on_floor and _air_jumps_left > 0 and not on_rope \
			and _state == State.NORMAL and _coyote <= 0.0:
		# an air jump: up again, and the speed re-aimed toward your keys
		_air_jumps_left -= 1
		if horizontal.length() > 0.01:
			horizontal = _redirect(horizontal.normalized(), wish, air_jump_redirect) * horizontal.length()
		velocity.y = maxf(velocity.y, jump_velocity * 0.95)
		_jump_buffer = 0.0
		jumped = true
	if Input.is_action_just_released("jump") and velocity.y > 0.0 and _state != State.WALLRUN \
			and not on_rope and not flung:
		velocity.y *= jump_cut

	# start a slide: crouch while running fast on the ground
	if _state == State.NORMAL and Input.is_action_just_pressed("crouch") and on_floor and not jumped \
			and not on_rope and horizontal.length() > walk_speed + 0.5:
		horizontal = _start_slide(horizontal)
	_slide_boost_cooldown -= delta

	# the walk / sprint / crouch-walk speed you're steering toward (yaw only; the head pitches)
	var crouched := Input.is_action_pressed("crouch") or not _can_stand()
	var sprinting := Input.is_action_pressed("sprint") and input.y < 0.0 and not crouched
	var speed_goal := crouch_speed if crouched else (sprint_speed if sprinting else walk_speed)

	match _state:
		State.SLIDE:
			horizontal = _slide(delta, horizontal, wish)
		State.WALLRUN:
			horizontal = _wallrun(delta, horizontal)
		_:
			if on_rope:
				horizontal = _rope_move(delta, horizontal, wish, speed_goal)
			elif on_floor and not jumped:
				horizontal = _ground_move(delta, horizontal, wish, speed_goal)
			else:
				horizontal = _air_move(delta, horizontal, wish, speed_goal)
	horizontal = horizontal.limit_length(_speed_cap())
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	var was_on_floor := on_floor
	var fall_speed := -velocity.y
	move_and_slide()

	if is_on_floor() and not was_on_floor:
		_on_land(fall_speed)
	elif not is_on_floor() and _state == State.NORMAL and not jumped and not grapple.hooked():
		_try_wallrun(input)
	_update_slide_audio(delta, horizontal.length())

	# a wider view the faster you go
	var spd_t := clampf((horizontal.length() - walk_speed) / (max_speed - walk_speed), 0.0, 1.0)
	var kick := spd_t * speed_fov_kick + (slide_fov_kick * 0.5 if _state == State.SLIDE else 0.0) + _fov_punch
	_fov_punch = move_toward(_fov_punch, 0.0, 40.0 * delta)
	_fov = lerpf(_fov, base_fov + kick, 1.0 - exp(-10.0 * delta))


## On the rope or flung off it the cap is the rope's; otherwise max_speed.
func _speed_cap() -> float:
	return Grapple.MAX_SPEED if grapple.hooked() or grapple.flung else max_speed


func _on_land(fall_speed: float) -> void:
	if fall_speed > 2.0:
		_land_dip(fall_speed)
	_since_land = 0.0
	if _state == State.WALLRUN:
		_state = State.NORMAL
	# land with crouch held at speed: straight into a slide (slide-hop chains)
	var horizontal := Vector2(velocity.x, velocity.z)
	if _state == State.NORMAL and Input.is_action_pressed("crouch") and horizontal.length() > walk_speed + 0.5:
		horizontal = _start_slide(horizontal)
		velocity.x = horizontal.x
		velocity.z = horizontal.y


# --- ground / air / rope --------------------------------------------------------------------

## On the ground. Faster than you could run (from a slide, a hop chain, a slope, a fling): keep the
## momentum, steer it toward your input, bleed it off slowly, and not at all just after landing,
## so a quick jump carries all of it. Otherwise plain acceleration / friction.
func _ground_move(delta: float, horizontal: Vector2, wish: Vector2, speed_goal: float) -> Vector2:
	if ground_model == 1:
		return _classic_ground(delta, horizontal, wish, speed_goal)
	var spd := horizontal.length()
	if spd > speed_goal + 0.2:
		if _since_land > bhop_window:
			var decay := overspeed_decay if wish != Vector2.ZERO else overspeed_decay * 2.5
			spd = move_toward(spd, speed_goal, decay * delta)
		var dir := horizontal / horizontal.length()
		if wish != Vector2.ZERO:
			dir = _turn_toward(dir, wish.normalized(), ground_steer * delta)
		return dir * spd
	var target := wish * speed_goal
	if _since_land <= bhop_window and target == Vector2.ZERO:
		return horizontal  # no friction in the hop window
	var rate := ground_friction if target == Vector2.ZERO else ground_accel
	return horizontal.move_toward(target, rate * delta)


## Classic ground: friction takes a share of your speed (at least stop_speed's worth), except in
## the hop window; keys add speed along themselves up to the target.
func _classic_ground(delta: float, horizontal: Vector2, wish: Vector2, speed_goal: float) -> Vector2:
	var spd := horizontal.length()
	if spd > 0.001 and _since_land > bhop_window:
		var drop := maxf(spd, stop_speed) * quake_friction * delta
		horizontal *= maxf(spd - drop, 0.0) / spd
	if wish != Vector2.ZERO:
		var w := wish.normalized()
		var add := speed_goal - horizontal.dot(w)
		if add > 0.0:
			horizontal += w * minf(quake_accel * speed_goal * delta, add)
	return horizontal


## In the air. Slower than running pace: build up toward it. Faster: steer without losing speed
## (pulling back brakes). No air drag.
func _air_move(delta: float, horizontal: Vector2, wish: Vector2, speed_goal: float) -> Vector2:
	horizontal *= 1.0 - minf(air_drag * delta, 1.0)
	if wish == Vector2.ZERO:
		return horizontal
	var w := wish.normalized()
	if air_model == 1:
		# strafe air: top up only the speed along your keys, to air_wishspeed. Turning the mouse
		# while strafing keeps that part small, so speed keeps being added: strafe-jumping.
		var add := minf(air_wishspeed, speed_goal) - horizontal.dot(w)
		if add > 0.0:
			horizontal += w * minf(air_accel * speed_goal * delta, add)
		return horizontal
	var spd := horizontal.length()
	if spd < speed_goal:
		return horizontal.move_toward(w * speed_goal, air_accel * delta)
	if horizontal.dot(w) < -0.5 * spd:
		return horizontal.move_toward(Vector2.ZERO, air_brake * delta)
	var over := maxf(spd - sprint_speed, 0.0) / sprint_speed
	var control := air_control / (1.0 + air_turn_falloff * over)
	return _turn_toward(horizontal / spd, w, control * delta) * spd


## Turns unit `dir` toward the keys' direction by `share` of the angle between them (no keys: unchanged).
static func _redirect(dir: Vector2, wish: Vector2, share: float) -> Vector2:
	if wish == Vector2.ZERO or share <= 0.0:
		return dir
	return dir.rotated(dir.angle_to(wish.normalized()) * share)


## On the rope (from the hook's own steering): pushing adds speed where you push but never brakes
## you, with a touch of drag, so you can swing yourself round while it reels you in.
func _rope_move(delta: float, horizontal: Vector2, wish: Vector2, speed_goal: float) -> Vector2:
	if wish != Vector2.ZERO:
		var w := wish.normalized()
		horizontal += w * clampf(maxf(speed_goal, sprint_speed) - horizontal.dot(w), 0.0, air_accel * delta)
	return horizontal * (1.0 - minf(0.15 * delta, 1.0))


## Turns unit vector `dir` toward unit vector `to` by at most `max_angle` radians.
static func _turn_toward(dir: Vector2, to: Vector2, max_angle: float) -> Vector2:
	var angle := dir.angle_to(to)
	return dir.rotated(clampf(angle, -max_angle, max_angle))


# --- slide ----------------------------------------------------------------------------------

func _start_slide(horizontal: Vector2) -> Vector2:
	_state = State.SLIDE
	if _slide_boost_cooldown <= 0.0:
		horizontal += horizontal.normalized() * slide_boost
		_slide_boost_cooldown = slide_boost_cooldown
	return horizontal.limit_length(_speed_cap())


## Low friction, speeds up going downhill, a little steering. Ends when it's too slow, when
## crouch is released, or on a jump (which keeps the momentum: the slide cancel).
func _slide(delta: float, horizontal: Vector2, wish: Vector2) -> Vector2:
	if is_on_floor():
		var n := get_floor_normal()
		# the downhill part of gravity: (n.x, n.z) points down the slope, longer on steeper ground
		horizontal += Vector2(n.x, n.z) * _gravity * slide_gravity * delta
		horizontal = horizontal.move_toward(Vector2.ZERO, slide_friction * delta)
	# steering only bends the slide sideways; holding forward can't keep it going forever
	if horizontal.length() > 0.01:
		var along := horizontal.normalized()
		horizontal += (wish - along * wish.dot(along)) * slide_steer * delta
	if horizontal.length() < slide_min_speed or not Input.is_action_pressed("crouch"):
		_state = State.NORMAL
	return horizontal


# --- air dash -------------------------------------------------------------------------------

## A burst toward where you're looking (flattened), at least dash_speed; gravity mostly off for a
## moment so it reads as a dash, not a fall.
func _dash(horizontal: Vector2) -> Vector2:
	var look := -camera.global_basis.z
	var dir := Vector2(look.x, look.z)
	if dir.length() < 0.1:
		dir = Vector2(-global_basis.z.x, -global_basis.z.z)
	dir = dir.normalized()
	var spd := maxf(horizontal.length(), dash_speed)
	velocity.y = maxf(velocity.y, dash_lift)
	_dash_float_left = dash_float
	_dashed = true
	_fov_punch = 8.0
	_shake = 0.8
	return dir * minf(spd, _speed_cap())


# --- wall run -------------------------------------------------------------------------------

## A wall beside you (left or right), as {normal, side}, or {} if none. Rays from chest height.
func _wall_beside() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.0
	for side in [1.0, -1.0]:
		var dir: Vector3 = global_basis.x * side
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.8, WORLD_MASK, [get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3:
			return {"normal": hit["normal"], "side": side}
	return {}


func _try_wallrun(input: Vector2) -> void:
	if not wallrun_enabled or _wallrun_cooldown > 0.0 or input.y > -0.3:
		return
	var wall := _wall_beside()
	if wall.is_empty():
		return
	var n: Vector3 = wall["normal"]
	if _last_wall_normal != Vector3.ZERO and n.dot(_last_wall_normal) > 0.9:
		return  # the same wall again, before touching the ground
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var along := hv - n * hv.dot(n)
	if along.length() < wallrun_min_speed:
		return
	_state = State.WALLRUN
	_wall_normal = n
	_wall_side = wall["side"]
	_last_wall_normal = n
	_wallrun_time = 0.0
	_dashed = false
	_air_jumps_left = air_jumps
	velocity.y = maxf(velocity.y, wallrun_lift)  # a lift onto the wall
	if wallrun_gain > 0.0 and along.length() > 0.01:
		var boost := along.normalized() * wallrun_gain
		velocity.x += boost.x
		velocity.z += boost.z


## Running along the wall: keep (at least) running speed along it, hug it, float at first and slide
## down toward the end. Ends on timeout, losing the wall, landing, crouching or slowing down.
func _wallrun(delta: float, horizontal: Vector2) -> Vector2:
	_wallrun_time += delta
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from - _wall_normal * 1.0, WORLD_MASK, [get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3:
		_wall_normal = hit["normal"]
	var hv := Vector3(horizontal.x, 0.0, horizontal.y)
	var along := hv - _wall_normal * hv.dot(_wall_normal)
	if hit.is_empty() or _wallrun_time > wallrun_max_time or is_on_floor() \
			or Input.is_action_pressed("crouch") or along.length() < wallrun_min_speed * 0.6:
		_state = State.NORMAL
		_wallrun_cooldown = 0.2
		return horizontal
	along = along.normalized() * minf(maxf(along.length(), wallrun_speed), max_speed)
	along -= _wall_normal * 1.0  # press into it so the contact holds
	# hold the line at first, then slide down more and more toward the end of the run
	var sink := smoothstep(0.35, 1.0, _wallrun_time / wallrun_max_time)
	velocity.y = move_toward(velocity.y, -wallrun_sink * sink, 9.0 * delta)
	return Vector2(along.x, along.z)


## Kick off the wall: away from it and up, keeping the speed along it.
func _wall_jump(horizontal: Vector2) -> Vector2:
	var hv := Vector3(horizontal.x, 0.0, horizontal.y)
	var along := hv - _wall_normal * hv.dot(_wall_normal)
	var out := along + _wall_normal * wall_jump_push
	velocity.y = jump_velocity
	_jump_buffer = 0.0
	_state = State.NORMAL
	_wallrun_cooldown = 0.25
	_dashed = false
	return Vector2(out.x, out.z).limit_length(_speed_cap())


## Scrape loop while sliding on the ground: louder and higher the faster you go; fades out.
func _update_slide_audio(delta: float, spd: float) -> void:
	if _state == State.SLIDE and is_on_floor():
		if not _slide_audio.playing:
			_slide_audio.volume_db = -20.0
			_slide_audio.play(randf())
		var t := clampf(spd / (sprint_speed + slide_boost), 0.0, 1.0)
		_slide_audio.pitch_scale = lerpf(0.85, 1.15, t) * 1.2
		_slide_audio.volume_db = move_toward(_slide_audio.volume_db, lerpf(-14.0, -2.0, t), 120.0 * delta)
	elif _slide_audio.playing:
		_slide_audio.volume_db = move_toward(_slide_audio.volume_db, -40.0, 120.0 * delta)
		if _slide_audio.volume_db <= -39.0:
			_slide_audio.stop()


## Smoothly lowers the eye and shrinks the capsule while sliding / crouching.
func _update_crouch(delta: float) -> void:
	var want := 1.0 if (_state == State.SLIDE or Input.is_action_pressed("crouch") or not _can_stand()) \
		and _state != State.MANTLE else 0.0
	_crouch = move_toward(_crouch, want, delta / crouch_transition)
	var height := lerpf(STAND_HEIGHT, CROUCH_HEIGHT, _crouch)
	body_shape.height = height
	body_collision.position.y = height / 2.0
	_eye = lerpf(STAND_EYE, CROUCH_EYE, _crouch)
	var roll := slide_roll_deg if _state == State.SLIDE else 0.0
	_roll = lerp_angle(_roll, deg_to_rad(roll), 1.0 - exp(-8.0 * delta))


## True if there's nothing overhead stopping the player standing up.
func _can_stand() -> bool:
	return _fits(global_position)


## True if a standing capsule fits with its feet at `at`.
func _fits(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _stand_probe
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (STAND_HEIGHT / 2.0 + 0.02))
	query.collision_mask = WORLD_MASK
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# --- mantle ---------------------------------------------------------------------------------

## Looks for a ledge in front: a steep face within reach, a walkable top no higher than
## mantle_max_height above the feet, and room to stand up there. Starts the climb if found.
func _try_mantle() -> bool:
	var space := get_world_3d().direct_space_state
	var fwd := -global_basis.z
	var feet := global_position
	# 1. a wall in front, probing knee -> chest -> head height
	var wall := {}
	for h in [0.4, 1.0, 1.6]:
		var from: Vector3 = feet + Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * mantle_reach, WORLD_MASK, [get_rid()])
		wall = space.intersect_ray(q)
		if not wall.is_empty():
			break
	if wall.is_empty() or wall["normal"].y > 0.3:
		return false
	# 2. its top: cast down from above the max height, a little way past the face
	var probe: Vector3 = wall["position"] - wall["normal"] * 0.3
	var q2 := PhysicsRayQueryParameters3D.create(
		Vector3(probe.x, feet.y + mantle_max_height + 0.1, probe.z),
		Vector3(probe.x, feet.y + mantle_min_height, probe.z), WORLD_MASK, [get_rid()])
	var top := space.intersect_ray(q2)
	if top.is_empty() or top["normal"].y < 0.7:
		return false
	# 3. room to stand on it
	var land: Vector3 = top["position"] + fwd * 0.15
	if not _fits(land + Vector3.UP * 0.02):
		return false
	_mantle(land)
	return true


## Pull up (fast, then slower as you crest), then step forward onto the ledge.
func _mantle(land: Vector3) -> void:
	_state = State.MANTLE
	_jump_buffer = 0.0
	grapple.cancel()
	_mantle_audio.play()
	velocity = Vector3.ZERO
	var start := global_position
	var rise := land.y - start.y
	var up_time := clampf(rise * mantle_time_per_m, 0.12, 0.4)
	var crest := Vector3(start.x, land.y + 0.05, start.z)
	_mantle_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_mantle_tween.tween_property(self, "global_position", crest, up_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_mantle_tween.tween_property(self, "global_position", land + Vector3.UP * 0.05, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _mantle_tween.finished
	if _state != State.MANTLE:
		return  # (teleported mid-climb)
	velocity = -global_basis.z * walk_speed * 0.5  # carry on moving instead of stopping dead
	_land_dip(3.0)
	_state = State.NORMAL
