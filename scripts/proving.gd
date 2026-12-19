class_name Proving
extends Node3D
## The Proving Grounds: an original training course over a pit, in two parts.
##
## The Proving Lane teaches one move per bay, each with a sign and a checkpoint (fall and you're
## back at the start of that bay): 1 jump, 2 mantle, 3 slide, 4 wall-run, 5 wall to wall,
## 6 air dash, 7 the hook (up a wall, then a swing).
## The Gauntlet chains them into one timed run with rings (a Course), best time kept.
##
## Colours say what a surface is for: blue walls are for running on, orange blocks are for hooking.
## Everything stands on columns rising out of a dark pit floor (H metres down).

const H := 10.0  # the walkway's height above the pit floor
const LANE := Vector3(-400, 0, 0)
const GAUNTLET := Vector3(-470, 0, 0)
const RUN_WALL := Color(0.36, 0.55, 0.78)
const HOOK_BLOCK := Color(0.92, 0.55, 0.2)
const PAD := 0.8
const PIT := 0.32
const SIGN_COLOR := Color(1, 1, 1)

var main: Node  # has box()
var player: Player
var gauntlet: Course
## The lane's bays: {name, z (local, where the bay starts), at (feet), facing}.
var bays: Array[Dictionary] = []
var bay := 0  # the furthest bay reached


func build() -> void:
	main.box(Vector3(-435, -1, -105), Vector3(170, 1, 260), PIT)  # the pit floor
	_build_lane()
	_build_gauntlet()


## Where the lane starts.
func lane_start() -> Array:
	return [bays[0]["at"], bays[0]["facing"]]


## Where a fall in the lane puts you back: the start of the furthest bay you reached.
func lane_respawn() -> Array:
	return [bays[bay]["at"], bays[bay]["facing"]]


func bay_name() -> String:
	return bays[bay]["name"]


func in_lane(p: Vector3) -> bool:
	return absf(p.x - LANE.x) < 30.0 and p.z < 20.0 and p.z > -230.0


func in_gauntlet(p: Vector3) -> bool:
	return absf(p.x - GAUNTLET.x) < 30.0 and p.z < 20.0 and p.z > -230.0


func reset_lane() -> void:
	bay = 0


## Below the walkway: fallen.
func fallen(p: Vector3) -> bool:
	return p.y < H - 3.0


func _physics_process(_delta: float) -> void:
	if player == null or not in_lane(player.global_position) or not player.is_on_floor():
		return
	var z := player.global_position.z - LANE.z
	while bay + 1 < bays.size() and z < float(bays[bay + 1]["z"]) and player.global_position.y > H - 0.5:
		bay += 1


# --- building blocks -------------------------------------------------------------------------

## A walkway pad from z0 to z1 (local, z0 > z1), top at `top`, on a column down to the pit.
func _pad(o: Vector3, z0: float, z1: float, top := H, w := 6.0, x := 0.0) -> void:
	main.box(o + Vector3(x, 0, (z0 + z1) / 2.0), Vector3(w, top, absf(z0 - z1)), PAD)


## A block standing on the walkway: from the walkway top up `h`, across the lane.
func _block(o: Vector3, z0: float, z1: float, h: float, base := H, w := 6.0) -> void:
	main.box(o + Vector3(0, base, (z0 + z1) / 2.0), Vector3(w, h, absf(z0 - z1)), 0.74)


## A blue wall to run on: inner face at x = `x` (sign = side), from z0 to z1, from `bottom` to `top`.
func _run_wall(o: Vector3, x: float, z0: float, z1: float, bottom := H - 5.0, top := H + 6.0) -> void:
	var cx := x + signf(x) * 0.5
	main.box(o + Vector3(cx, bottom, (z0 + z1) / 2.0), Vector3(1, top - bottom, absf(z0 - z1)), 0.7,
		Vector3.ZERO, false, RUN_WALL)


## An orange block to hook, floating, centred at `at` (local).
func _hook_block(o: Vector3, at: Vector3, size := 3.0) -> void:
	main.box(o + at, Vector3.ONE * size, 0.6, Vector3.ZERO, true, HOOK_BLOCK)


func _sign(o: Vector3, at: Vector3, title: String, body: String) -> void:
	var l := Label3D.new()
	l.text = title + ("\n" + body if body != "" else "")
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 18
	l.modulate = SIGN_COLOR
	l.width = 900.0
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(l)
	l.global_position = o + at


func _bay(name: String, z: float, at: Vector3) -> void:
	bays.append({"name": name, "z": z, "at": LANE + at, "facing": Vector3(0, 0, -1)})


# --- the Proving Lane -------------------------------------------------------------------------

func _build_lane() -> void:
	var o := LANE
	var top := H + 0.05
	# start
	_pad(o, 6, -10)
	_bay("Start", 100.0, Vector3(0, top, 2))
	_sign(o, Vector3(0, H + 3.2, -4), "THE PROVING LANE", "Seven moves, one at a time. Fall and you're back at the start of the bay.\n2: the Gauntlet   3: the ring course")
	# 1 jump: three gaps, wider each time
	_bay("1  Jump", -8.0, Vector3(0, top, -8))
	_sign(o, Vector3(-4.5, H + 2.4, -10), "1  JUMP", "Space to jump. Hold Shift to sprint for the long ones.")
	_pad(o, -12.5, -16)
	_pad(o, -19, -22)
	_pad(o, -25.5, -44)
	# 2 mantle: two blocks to climb over
	_bay("2  Mantle", -27.0, Vector3(0, top, -27))
	_sign(o, Vector3(-4.5, H + 2.4, -29), "2  MANTLE", "Run at a ledge and jump while pushing forward to pull yourself up.")
	_block(o, -32, -34, 1.6)
	_block(o, -38, -41, 2.1)
	# 3 slide: a long low roof
	_pad(o, -44, -64)
	_bay("3  Slide", -45.0, Vector3(0, top, -45))
	_sign(o, Vector3(-4.5, H + 2.4, -46), "3  SLIDE", "Sprint, then Ctrl / C to slide under. Jump out of a slide to keep its speed.")
	main.box(o + Vector3(0, H + 1.25, -56), Vector3(6, 2.5, 10), 0.74)
	# 4 wall-run: a gap with a blue wall on the right
	_bay("4  Wall-run", -62.0, Vector3(0, top, -62.5))
	_sign(o, Vector3(-4.5, H + 2.4, -62), "4  WALL-RUN", "Sprint and jump alongside the blue wall to run on it. Space jumps off.")
	_run_wall(o, 3.0, -62, -80)
	_pad(o, -78, -90)
	# 5 wall to wall: blue walls left and right, staggered, over a long gap
	_bay("5  Wall to wall", -80.0, Vector3(0, top, -80))
	_sign(o, Vector3(-4.5, H + 2.4, -82), "5  WALL TO WALL", "Run the left wall, jump off it to the right one, and back.")
	_run_wall(o, -2.5, -89, -103)
	_run_wall(o, 2.5, -100, -114)
	_run_wall(o, -2.5, -111, -124)
	_pad(o, -121, -130)
	# 6 air dash: a gap too wide to jump
	_bay("6  Air dash", -122.0, Vector3(0, top, -122))
	_sign(o, Vector3(-4.5, H + 2.4, -124), "6  AIR DASH", "Too far to jump: jump, then Shift in the air to dash where you look.")
	_pad(o, -141, -150)
	# 7 the hook: up a tall wall, then swing across from an orange block
	_bay("7  Hook", -142.0, Vector3(0, top, -142))
	_sign(o, Vector3(-4.5, H + 2.4, -144), "7  THE HOOK", "Right mouse / G at the top of the wall. Hold to reel in; push forward to climb over.")
	_pad(o, -150, -166, H + 12.0)
	_hook_block(o, Vector3(0, H + 23, -180))
	_pad(o, -194, -206, H + 12.0)
	_bay("7  Hook: swing", -151.0, Vector3(0, H + 12.05, -152))
	_sign(o, Vector3(-4.5, H + 14.4, -156), "7  SWING", "Hook the orange block, let go past it and fly on. Space kicks off the rope.")
	# the end
	_bay("Lane complete", -195.0, Vector3(0, H + 12.05, -197))
	_sign(o, Vector3(0, H + 15.2, -203), "LANE COMPLETE", "Press 2 for the Gauntlet: every move in one timed run.")


# --- the Gauntlet ------------------------------------------------------------------------------

func _build_gauntlet() -> void:
	var o := GAUNTLET
	var top := H + 0.05
	var face := Vector3(0, 0, -1)
	_pad(o, 6, -8)                                   # start
	_sign(o, Vector3(0, H + 4.6, 3), "THE GAUNTLET", "The clock starts at the first ring. R to start over.")
	_pad(o, -11.5, -20)                              # a gap, then a low roof to slide under
	main.box(o + Vector3(0, H + 1.25, -16), Vector3(6, 2.5, 5), 0.74)
	_run_wall(o, 3.0, -20, -38)                      # wall-run gap
	_pad(o, -35, -46)
	_block(o, -41, -43, 2.1)                         # mantle
	_run_wall(o, -2.5, -46, -58)                     # wall to wall
	_run_wall(o, 2.5, -56, -68)
	_pad(o, -67, -76)
	_pad(o, -87, -94)                                # dash gap -76..-87
	_pad(o, -94, -108, H + 12.0)                     # hook up
	_hook_block(o, Vector3(0, H + 23, -122))         # swing
	_pad(o, -136, -146, H + 12.0)
	# the slide down: a ramp from the high pad back to the walkway
	var run := 26.0
	var drop := 12.0
	var angle := atan2(drop, run)
	main.box(o + Vector3(0, H + drop / 2.0 - 0.5 * cos(angle), -146 - run / 2.0), Vector3(6, 1, sqrt(run * run + drop * drop) + 1.0),
		0.74, Vector3(angle, 0, 0), true)
	_pad(o, -172, -186)

	gauntlet = Course.new()
	gauntlet.name = "Gauntlet"
	add_child(gauntlet)
	gauntlet.build([
		o + Vector3(0, H + 2.0, -6),        # 1 start
		o + Vector3(0, H + 1.1, -16),       # 2 under the roof (slide)
		o + Vector3(1.4, H + 2.8, -29),     # 3 on the wall
		o + Vector3(0, H + 3.4, -42),       # 4 over the block (mantle)
		o + Vector3(0, H + 3.0, -57),       # 5 between the walls
		o + Vector3(0, H + 2.6, -81.5),     # 6 over the dash gap
		o + Vector3(0, H + 14.2, -101),     # 7 top of the hook wall
		o + Vector3(0, H + 18.0, -122),     # 8 under the orange block
		o + Vector3(0, H + 1.6, -172),      # 9 bottom of the slide
		o + Vector3(0, H + 2.2, -182),      # 10 finish
	], {0: 2.6, 1: 1.2, 7: 3.0, 9: 3.0})
	var lo := o + Vector3(0, top, 0)
	gauntlet.start_point = [lo + Vector3(0, 0, 3), face]
	gauntlet.respawns = [
		[lo + Vector3(0, 0, -4), face],
		[lo + Vector3(0, 0, -19), face],
		[lo + Vector3(0, 0, -39), face],
		[lo + Vector3(0, 0, -45), face],
		[lo + Vector3(0, 0, -68), face],
		[lo + Vector3(0, 0, -88), face],
		[o + Vector3(0, H + 12.05, -106), face],
		[o + Vector3(0, H + 12.05, -138), face],
		[lo + Vector3(0, 0, -175), face],
		[lo + Vector3(0, 0, -183), face],
	]
