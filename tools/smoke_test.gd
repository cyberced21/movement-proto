extends SceneTree
## Headless check that the prototype loads and its parts work:
##   godot --headless --path . -s res://tools/smoke_test.gd
## Walks the ring course by moving the player through each ring, hooks the tower from the top of
## the stairs and reels up, mantles the first step, and slides on the flat.

var main: Node3D
var player: Player
var course: Course
var fails := 0


func _initialize() -> void:
	# keep the player's saved feel out of the test (and put it back after)
	if FileAccess.file_exists(Feel.SAVE):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(Feel.SAVE), ProjectSettings.globalize_path(Feel.SAVE + ".bak"))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await _ticks(10)
	player = main.player
	course = main.course
	_check(player.is_on_floor() and main.proving.in_lane(player.global_position), "you start standing in the Proving Lane")
	var lane_bays: Array = main.proving.bays
	_check(lane_bays.size() == 10, "the lane has its bays")
	# every bay's start stands on something (fall checks would loop otherwise)
	var all_stand := true
	for b: Dictionary in lane_bays:
		player.teleport(b["at"], b["facing"])
		await _ticks(8)
		if not player.is_on_floor() or main.proving.fallen(player.global_position):
			all_stand = false
			print("     bay start in the air: ", b["name"])
	_check(all_stand, "every lane bay starts on solid ground")
	# reaching a bay makes it the checkpoint
	main.go(main.Area.LANE)
	player.teleport(lane_bays[4]["at"], lane_bays[4]["facing"])
	await _ticks(5)
	player.teleport(lane_bays[4]["at"] + Vector3(0, -6, 0))
	await _ticks(5)
	_check(player.global_position.distance_to(lane_bays[4]["at"]) < 1.0, "falling in the lane puts you back at the bay you reached")

	# the gauntlet: rings in order, respawns on solid ground
	main.go(main.Area.GAUNTLET)
	var g: Course = main.proving.gauntlet
	g.best = INF
	var respawns_ok := true
	for i in g.rings.size():
		var r: Dictionary = g.rings[i]
		var n: Vector3 = r["normal"]
		player.teleport(r["at"] - n - Vector3.UP * 1.1, n)
		await _ticks(2)
		player.teleport(r["at"] + n - Vector3.UP * 1.1, n)
		await _ticks(2)
		var at: Array = g.respawn_point()
		player.teleport(at[0], at[1])
		await _ticks(8)
		if not player.is_on_floor():
			respawns_ok = false
			print("     gauntlet respawn in the air after ring ", i + 1)
	_check(g.next == g.rings.size(), "the gauntlet's rings pass in order")
	_check(respawns_ok, "every gauntlet respawn is on solid ground")

	main.go(main.Area.RINGS)
	await _ticks(5)
	_check(player.is_on_floor(), "3 goes to the ring course")
	_check(course.rings.size() == 12, "12 rings")

	# the course: step through each ring along its normal
	course.best = INF
	for i in course.rings.size():
		var r: Dictionary = course.rings[i]
		var n: Vector3 = r["normal"]
		player.teleport(r["at"] - n * 1.0 - Vector3.UP * 1.1, n)
		await _ticks(2)
		player.teleport(r["at"] + n * 1.0 - Vector3.UP * 1.1, n)
		await _ticks(2)
	_check(course.next == 12 and not course.running, "all 12 rings pass in order and the clock stops")
	_check(course.best < INF and course.best > 0.0, "a best time is kept (%.2f s)" % course.best)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Course.SAVE))

	# a ring out of order doesn't count
	course.reset()
	var r3: Dictionary = course.rings[2]
	player.teleport(r3["at"] - r3["normal"] - Vector3.UP * 1.1, r3["normal"])
	await _ticks(2)
	player.teleport(r3["at"] + r3["normal"] - Vector3.UP * 1.1, r3["normal"])
	await _ticks(2)
	_check(course.next == 0, "ring 3 before ring 1 doesn't count")

	# the hook: from the top of the stairs at the tower's upper face, reel in, end up on top
	player.teleport(Vector3(0, 7.25, -37), Vector3(0, 0, -1))
	await _ticks(5)
	var cam := player.camera
	var aim := (Vector3(0, 18.5, -52) - cam.global_position).normalized()
	var hit := player.grapple.fire(cam.global_position, aim)
	_check(hit, "the hook bites the tower from the stairs")
	Input.action_press("grapple")
	Input.action_press("move_up")
	var top := false
	for i in 240:
		await physics_frame
		if player.global_position.y > 19.5 and player.is_on_floor():
			top = true
			break
	Input.action_release("grapple")
	await _ticks(30)
	top = top or (player.global_position.y > 19.5 and player.is_on_floor())
	Input.action_release("move_up")
	_check(top, "reeling in (and pushing forward) gets you onto the tower (y %.1f)" % player.global_position.y)

	# mantle: jump at the first step (1.8 m) pushing forward
	player.teleport(Vector3(0, 0.05, -15.5), Vector3(0, 0, -1))
	await _ticks(10)
	Input.action_press("move_up")
	await _ticks(30)
	Input.action_press("jump")
	await _ticks(20)
	Input.action_release("jump")
	await _ticks(60)
	Input.action_release("move_up")
	_check(player.global_position.y > 1.7, "jumping at the first step mantles onto it (y %.2f)" % player.global_position.y)

	# slide: sprint, crouch, keep going faster than a sprint for a moment
	player.teleport(Vector3(25, 0.05, 20), Vector3(-1, 0, 0))
	await _ticks(10)
	Input.action_press("move_up")
	Input.action_press("sprint")
	await _ticks(60)
	Input.action_press("crouch")
	await _ticks(3)
	var slide_speed := player.speed()
	var slid := player.state_name() == "slide"
	Input.action_release("crouch")
	Input.action_release("sprint")
	Input.action_release("move_up")
	_check(slid and slide_speed > player.sprint_speed, "crouching at a sprint slides (%.1f m/s)" % slide_speed)

	# falling off the world puts you back
	player.teleport(Vector3(0, -30, 0))
	await _ticks(3)
	_check(player.global_position.y > -5.0, "falling off the world puts you back")

	await _feel_checks()

	print("smoke_test: " + ("all passed" if fails == 0 else "%d FAILED" % fails))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Feel.SAVE))
	if FileAccess.file_exists(Feel.SAVE + ".bak"):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(Feel.SAVE + ".bak"), ProjectSettings.globalize_path(Feel.SAVE))
	quit(1 if fails else 0)


# --- feel presets -----------------------------------------------------------------------------

const FLAT := Vector3(2000, 0.05, 0)


func _release_all() -> void:
	for a in ["move_up", "move_down", "move_left", "move_right", "jump", "sprint", "crouch", "grapple"]:
		Input.action_release(a)


func _heading() -> float:
	return Vector2(player.velocity.x, player.velocity.z).angle()


## Speed of `preset` after jumping at 18 m/s heading -z then holding right in the air: how far
## the velocity turned (radians) in 20 ticks.
func _air_turn(preset: String) -> float:
	Feel.apply(player, preset)
	player.teleport(FLAT, Vector3(0, 0, -1))
	await _ticks(5)
	player.velocity = Vector3(0, 0, -minf(18.0, player.max_speed))
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	await _ticks(2)
	var h0 := _heading()
	Input.action_press("move_right")
	await _ticks(20)
	var turned := absf(angle_difference(h0, _heading()))
	_release_all()
	await _ticks(60)
	return turned


func _feel_checks() -> void:
	main.box(Vector3(2000, -1, 0), Vector3(600, 1, 600), 0.6)  # a big empty floor for these
	await _ticks(2)
	var all_ok := true
	for preset: String in Feel.ORDER:
		Feel.apply(player, preset)
		player.teleport(FLAT, Vector3(0, 0, -1))
		await _ticks(5)
		Input.action_press("move_up")
		Input.action_press("sprint")
		await _ticks(120)
		var spd := player.speed()
		Input.action_press("jump")
		await _ticks(2)
		Input.action_release("jump")
		var landed := false
		for i in 150:
			await physics_frame
			if i > 5 and player.is_on_floor():
				landed = true
				break
		_release_all()
		await _ticks(30)
		var ok := landed and spd > player.sprint_speed * 0.8 and spd < player.max_speed + 0.1
		if not ok:
			all_ok = false
			print("     %s: sprint %.1f m/s (wants about %.1f), landed %s" % [preset, spd, player.sprint_speed, landed])
	_check(all_ok, "every feel preset runs at its sprint speed and lands its jump")

	var committed := await _air_turn("Committed runner")
	var floaty := await _air_turn("Platformer")
	var base := await _air_turn("Baseline")
	_check(committed < 0.25 and committed < base and base < floaty,
		"turning in the air at speed: committed %.2f < baseline %.2f < platformer %.2f rad" % [committed, base, floaty])

	# hop to turn: in the committed style, a jump with right held points the speed right
	Feel.apply(player, "Committed runner")
	player.teleport(FLAT, Vector3(0, 0, -1))
	await _ticks(5)
	player.velocity = Vector3(0, 0, -15)
	Input.action_press("move_right")
	Input.action_press("jump")
	await _ticks(3)
	_release_all()
	var hop := absf(angle_difference(Vector2(0, -1).angle(), _heading()))
	_check(hop > 1.2, "committed runner: a hop re-aims your speed where you press (%.2f rad)" % hop)
	await _ticks(60)

	# arena strafe: strafe-jumping builds speed past the run speed
	Feel.apply(player, "Arena strafe")
	player.teleport(FLAT, Vector3(0, 0, -1))
	await _ticks(5)
	Input.action_press("move_up")
	await _ticks(40)
	Input.action_release("move_up")
	Input.action_press("move_right")
	for i in 300:
		# keep your right side at 80 degrees from where you're flying, as a strafe-jumper turns the mouse
		var v := Vector2(player.velocity.x, player.velocity.z)
		if v.length() > 0.5:
			var r := v.normalized().rotated(deg_to_rad(80.0))
			player.rotation.y = atan2(-r.y, r.x)
		if i % 6 == 0:
			Input.action_press("jump")
		elif i % 6 == 2:
			Input.action_release("jump")
		await physics_frame
	var strafe := player.speed()
	_release_all()
	_check(strafe > player.walk_speed * 1.3, "arena strafe: strafe-jumping gains speed (%.1f m/s from %.1f)" % [strafe, player.walk_speed])
	await _ticks(60)

	# double jump
	Feel.apply(player, "Platformer")
	player.teleport(FLAT, Vector3(0, 0, -1))
	await _ticks(5)
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	await _ticks(30)
	var falling := player.velocity.y
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	_check(falling < 0.5 and player.velocity.y > 3.0, "platformer: a second jump in the air (%.1f -> %.1f m/s up)" % [falling, player.velocity.y])
	await _ticks(90)
	Feel.apply(player, "Baseline")
