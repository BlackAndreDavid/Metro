extends Control
const InteriorLight = preload("res://assets/shaders/surface_light.gdshader")
const Motion = preload("res://scripts/exploration/player_motion.gd")
const Rail = preload("res://scripts/cabin_map.gd")

signal pickup_requested(slot: int)
signal extraction_requested(station: String)
signal vehicle_requested(vehicle_id: String)
signal npc_requested(id: String)
signal cabinet_requested(id: String)
signal lighting_changed
signal motion_updated(stamina: float, running: bool, slowed: float)
signal player_attacked(seconds: float)
signal moved

var motion := Motion.new()
var footstep_mode := ""
var footstep_streams: Dictionary = {}
var footstep_audio: AudioStreamPlayer
var CELL_NAMES := [["街道"]]
var LOOT: Array = []
var state
var font: Font
var player_x := 0.0
var facing := 1.0
var floor_index := 0
var visited: Dictionary = {}
var station_nodes: Dictionary = {}
var shade: ColorRect
var lighting: ShaderMaterial
var interacting_npc := false
var inspecting_vehicle := false
var inspecting_container := false
var inspecting_pack := false
