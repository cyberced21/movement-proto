class_name Feel
extends RefCounted
## Movement feel presets and the list of tunable variables (the Tab panel builds its sliders from
## PARAMS). A preset only sets what it names; everything else comes from Baseline (the player's
## own defaults: the pre-calm movement). The numbers are tuned by ear toward each style of
## movement game, not taken from any game.
##
## The styles:
##   Baseline          what you had: momentum, bunny hops and easy air steering
##   Committed runner  fast and heavy-footed in the air: at speed you can barely turn, so you hop
##                     off the ground to re-aim (each jump points your speed where you press)
##   Wallrunner        wall-runs that add speed, a double jump that re-aims you, slide hops,
##                     a little air strafing
##   Arena strafe      classic arena-shooter physics: strong friction, no air steering at all;
##                     speed comes from strafe-jumping (hold A or D and turn the mouse with it)
##   Air strafe        the same idea with a lower ground friction and a tiny air top-up:
##                     bunny-hop chains and air strafing
##   Heavy runner      a body with weight: slow to get going, slow to stop, very little air
##                     control, long committed jumps
##   Platformer        the opposite, for contrast: instant turns in the air, a double jump

const SAVE := "user://feel.cfg"

## [property, min, max, step, group]. Ints and bools are sliders with step 1 / checkboxes.
const PARAMS := [
	["gravity_scale", 0.3, 3.0, 0.05, "Gravity"],
	["fall_gravity_mult", 1.0, 3.0, 0.05, "Gravity"],
	["apex_hang", 0.0, 0.9, 0.05, "Gravity"],
	["jump_velocity", 3.0, 12.0, 0.1, "Gravity"],
	["jump_cut", 0.0, 1.0, 0.05, "Gravity"],
	["walk_speed", 2.0, 12.0, 0.1, "Ground"],
	["sprint_speed", 3.0, 16.0, 0.1, "Ground"],
	["ground_model", 0, 1, 1, "Ground"],
	["ground_accel", 5.0, 150.0, 1.0, "Ground"],
	["ground_friction", 5.0, 150.0, 1.0, "Ground"],
	["overspeed_decay", 0.0, 20.0, 0.25, "Ground"],
	["ground_steer", 0.5, 20.0, 0.25, "Ground"],
	["quake_friction", 0.0, 12.0, 0.25, "Ground"],
	["stop_speed", 0.0, 6.0, 0.1, "Ground"],
	["quake_accel", 1.0, 20.0, 0.5, "Ground"],
	["max_speed", 8.0, 50.0, 0.5, "Momentum"],
	["bhop_window", 0.0, 0.4, 0.01, "Momentum"],
	["bhop_gain", 0.0, 3.0, 0.05, "Momentum"],
	["jump_redirect", 0.0, 1.0, 0.05, "Momentum"],
	["air_model", 0, 1, 1, "Air"],
	["air_accel", 0.5, 80.0, 0.5, "Air"],
	["air_control", 0.0, 25.0, 0.1, "Air"],
	["air_turn_falloff", 0.0, 6.0, 0.1, "Air"],
	["air_brake", 0.0, 60.0, 0.5, "Air"],
	["air_drag", 0.0, 1.0, 0.01, "Air"],
	["air_wishspeed", 0.3, 30.0, 0.1, "Air"],
	["air_jumps", 0, 3, 1, "Air"],
	["air_jump_redirect", 0.0, 1.0, 0.05, "Air"],
	["dash_enabled", 0, 1, 1, "Moves"],
	["dash_speed", 6.0, 30.0, 0.5, "Moves"],
	["slide_boost", 0.0, 8.0, 0.1, "Moves"],
	["slide_friction", 0.5, 12.0, 0.1, "Moves"],
	["slide_jump_boost", 0.0, 4.0, 0.1, "Moves"],
	["wallrun_enabled", 0, 1, 1, "Moves"],
	["wallrun_speed", 4.0, 18.0, 0.25, "Moves"],
	["wallrun_gain", 0.0, 5.0, 0.1, "Moves"],
	["wallrun_max_time", 0.4, 3.0, 0.05, "Moves"],
	["wall_jump_push", 2.0, 12.0, 0.25, "Moves"],
]

const ORDER := ["Baseline", "Committed runner", "Wallrunner", "Arena strafe", "Air strafe",
	"Heavy runner", "Platformer"]

const PRESETS := {
	"Baseline": {},
	"Committed runner": {
		"walk_speed": 6.0, "sprint_speed": 9.5, "ground_accel": 60.0, "ground_friction": 40.0,
		"gravity_scale": 1.15, "fall_gravity_mult": 1.4, "jump_velocity": 6.0,
		"max_speed": 26.0, "bhop_window": 0.16, "bhop_gain": 1.0, "jump_redirect": 1.0,
		"overspeed_decay": 2.5, "ground_steer": 2.5,
		"air_accel": 6.0, "air_control": 1.4, "air_turn_falloff": 2.5, "air_brake": 2.0,
		"dash_speed": 18.0, "slide_boost": 4.0, "slide_friction": 2.5, "slide_jump_boost": 2.0,
		"wallrun_speed": 11.0, "wallrun_gain": 1.5, "wallrun_max_time": 1.6,
	},
	"Wallrunner": {
		"walk_speed": 5.5, "sprint_speed": 8.5, "ground_accel": 40.0, "ground_friction": 30.0,
		"jump_velocity": 5.6, "fall_gravity_mult": 1.3, "apex_hang": 0.25,
		"max_speed": 22.0, "bhop_window": 0.1, "bhop_gain": 0.4, "jump_redirect": 0.3,
		"overspeed_decay": 2.5,
		"air_model": 1, "air_accel": 3.0, "air_wishspeed": 1.6,
		"air_jumps": 1, "air_jump_redirect": 0.8, "dash_enabled": false,
		"slide_boost": 3.5, "slide_friction": 3.0, "slide_jump_boost": 1.5,
		"wallrun_speed": 10.0, "wallrun_gain": 1.0, "wallrun_max_time": 1.8, "wall_jump_push": 6.5,
	},
	"Arena strafe": {
		"walk_speed": 9.5, "sprint_speed": 9.5, "ground_model": 1,
		"quake_friction": 6.0, "stop_speed": 3.1, "quake_accel": 10.0,
		"gravity_scale": 2.55, "fall_gravity_mult": 1.0, "jump_velocity": 8.4, "jump_cut": 1.0,
		"max_speed": 40.0, "bhop_window": 0.03, "bhop_gain": 0.0,
		"air_model": 1, "air_accel": 1.0, "air_wishspeed": 30.0,
		"dash_enabled": false, "wallrun_enabled": false,
	},
	"Air strafe": {
		"walk_speed": 6.5, "sprint_speed": 8.0, "ground_model": 1,
		"quake_friction": 4.0, "stop_speed": 3.1, "quake_accel": 5.5,
		"gravity_scale": 2.55, "fall_gravity_mult": 1.0, "jump_velocity": 8.4, "jump_cut": 1.0,
		"max_speed": 40.0, "bhop_window": 0.03, "bhop_gain": 0.0,
		"air_model": 1, "air_accel": 10.0, "air_wishspeed": 0.95,
		"dash_enabled": false, "wallrun_enabled": false,
	},
	"Heavy runner": {
		"walk_speed": 4.0, "sprint_speed": 8.0, "ground_accel": 14.0, "ground_friction": 16.0,
		"overspeed_decay": 6.0, "ground_steer": 2.0,
		"jump_velocity": 5.0, "fall_gravity_mult": 1.8,
		"max_speed": 14.0, "bhop_gain": 0.0,
		"air_accel": 3.0, "air_control": 0.6, "air_turn_falloff": 1.0, "air_brake": 2.0,
		"dash_enabled": false, "slide_boost": 1.5, "slide_friction": 5.0,
		"wallrun_speed": 7.0, "wallrun_max_time": 1.0,
	},
	"Platformer": {
		"walk_speed": 6.0, "sprint_speed": 8.0, "ground_accel": 80.0, "ground_friction": 80.0,
		"jump_velocity": 6.0, "fall_gravity_mult": 2.0,
		"max_speed": 12.0, "bhop_gain": 0.0,
		"air_accel": 60.0, "air_control": 20.0, "air_brake": 60.0,
		"air_jumps": 1, "air_jump_redirect": 1.0, "dash_enabled": false,
	},
}

static var baseline := {}  # the player's own defaults, read once


static func remember_baseline(player: Player) -> void:
	if baseline.is_empty():
		for p: Array in PARAMS:
			baseline[p[0]] = player.get(p[0])


## Puts `preset` on the player: Baseline's values, then the preset's.
static func apply(player: Player, preset: String) -> void:
	remember_baseline(player)
	for k: String in baseline:
		player.set(k, baseline[k])
	for k: String in PRESETS.get(preset, {}):
		player.set(k, PRESETS[preset][k])


## The player's current values (for saving, and for the clipboard).
static func values(player: Player) -> Dictionary:
	var d := {}
	for p: Array in PARAMS:
		d[p[0]] = player.get(p[0])
	return d


static func save(player: Player, preset: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("feel", "preset", preset)
	cfg.set_value("feel", "values", values(player))
	cfg.save(SAVE)


## Restores the last preset and tweaks; returns the preset's name.
static func load_saved(player: Player) -> String:
	remember_baseline(player)
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK:
		return "Baseline"
	var preset: String = cfg.get_value("feel", "preset", "Baseline")
	apply(player, preset)
	var vals: Dictionary = cfg.get_value("feel", "values", {})
	for k: String in vals:
		if baseline.has(k):
			player.set(k, vals[k])
	return preset


## The values that differ from Baseline, as text to paste back (to Claude, or into PRESETS).
static func describe(player: Player, preset: String) -> String:
	var lines: PackedStringArray = ["# feel: %s (changes from Baseline)" % preset]
	var vals := values(player)
	for k: String in vals:
		if vals[k] != baseline[k]:
			lines.append("\"%s\": %s," % [k, str(vals[k])])
	return "\n".join(lines)
