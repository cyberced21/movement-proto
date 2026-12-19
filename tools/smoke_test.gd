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

	print("smoke_test: " + ("all passed" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
