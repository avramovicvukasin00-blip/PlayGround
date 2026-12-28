extends Node3D
class_name GameDirector
## Owns chapter pacing, generated environments, checkpoints, objective gates and ending logic.

const CHAPTERS := {
	1: {"title": "WHITEOUT", "objective": "Recover the climbing gear. Find what you brought up here."},
	2: {"title": "THE ASCENT", "objective": "Climb the ridge. Follow the old anchor line."},
	3: {"title": "DEAD AIR", "objective": "Search Relay 09 for supplies, a key, and the truth."},
	4: {"title": "THE SUMMIT", "objective": "Stop the signal. Get to the helicopter."}
}
var player: PlayerFPS
var hud: UIHUD
var world_root: Node3D
var chapter := 0
var started := false
var paused := false
var ending := false
var relay_key := false
var relay_door_open := false
var ambush_spawned := false
var boss_spawned := false
var boss_alive := false
var boss_reference: Node3D
var helicopter_ready := false
var _intro_generation := 0
var _fog_quality := 1

func _ready() -> void:
	add_to_group("game_director")
	player = get_node("Player") as PlayerFPS
	player.add_to_group("player")
	player.movement_locked = true
	world_root = Node3D.new()
	world_root.name = "GeneratedWorld"
	add_child(world_root)
	_create_environment()
	hud = CanvasLayer.new()
	hud.set_script(load("res://scripts/ui_hud.gd"))
	add_child(hud)
	hud.bind(self, player)
	_fog_quality = int(SaveManager.options.get("fog_quality", 1))
	apply_fog_quality(_fog_quality)
	player.died.connect(_on_player_died)
	set_game_paused(true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and started and not ending:
		set_game_paused(not paused)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not started or paused or ending:
		return
	if chapter == 1 and player.global_position.z < -34.0:
		if player.gear_found:
			transition_chapter(2)
		else:
			player.global_position.z = -33.0
			hud.show_message("The exposed traverse needs your climbing kit.")
	elif chapter == 2 and player.global_position.z < -111.0:
		transition_chapter(3)
	elif chapter == 3:
		if not boss_spawned and player.global_position.z < -151.0 and relay_door_open:
			_spawn_boss(false)
	elif chapter == 4 and not boss_spawned and player.global_position.z < -204.0:
		_spawn_boss(true)
	if chapter == 4 and boss_spawned and not boss_alive and helicopter_ready:
		if player.global_position.distance_to(Vector3(2.5, 10.0, -239.0)) < 2.7:
			hud.set_objective("Board the helicopter. Press E.")

func start_new_game() -> void:
	SaveManager.clear_checkpoint()
	player.health = player.max_health
	player.stamina = player.max_stamina
	player.ammo = 8
	player.medkits = 1
	player.gear_found = false
	player.pistol_found = false
	relay_key = false
	started = true
	paused = false
	ending = false
	hud.hide_menu()
	begin_chapter(1, false)
	_play_opening()

func load_game() -> void:
	if not SaveManager.has_checkpoint:
		hud.show_message("No expedition checkpoint found.")
		return
	var data: Dictionary = SaveManager.checkpoint
	var state: Dictionary = data.get("state", {})
	player.health = float(state.get("health", player.max_health))
	player.stamina = float(state.get("stamina", player.max_stamina))
	player.ammo = int(state.get("ammo", 8))
	player.medkits = int(state.get("medkits", 1))
	player.gear_found = bool(state.get("gear", int(data.get("chapter", 1)) > 1))
	player.pistol_found = bool(state.get("pistol", int(data.get("chapter", 1)) > 2))
	relay_key = bool(state.get("relay_key", false))
	relay_door_open = false
	started = true
	paused = false
	ending = false
	hud.hide_menu()
	begin_chapter(clampi(int(data.get("chapter", 1)), 1, 4), false)
	hud.show_message("Checkpoint recovered. Date stamp: 09:17.", 3.5)

func return_to_title() -> void:
	started = false
	paused = true
	ending = false
	player.movement_locked = true
	player.global_position = Vector3(0, 1, 0)
	chapter = 0
	_reset_chapter_flags()
	_clear_world()
	_create_menu_backdrop()
	hud.show_main_menu()

func set_game_paused(value: bool) -> void:
	paused = value
	if not hud:
		return
	if not started:
		player.movement_locked = true
		hud.show_main_menu()
	elif paused:
		player.movement_locked = true
		hud.show_pause_menu()
	else:
		player.movement_locked = false
		hud.hide_menu()

func begin_chapter(number: int, save_checkpoint := true) -> void:
	chapter = clampi(number, 1, 4)
	paused = false
	ending = false
	_clear_world()
	_reset_chapter_flags()
	_build_chapter(chapter)
	player.global_position = _chapter_spawn(chapter)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	player.get_node("Head").rotation = Vector3.ZERO
	player.movement_locked = false
	started = true
	hud.set_chapter(chapter, CHAPTERS[chapter].title, CHAPTERS[chapter].objective)
	hud.hide_boss()
	hud.hide_menu()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if save_checkpoint:
		_save_checkpoint()
	if chapter == 4:
		hud.show_message("The transmission is coming from below the summit.", 4.0)

func transition_chapter(number: int) -> void:
	if number == chapter or number < 1 or number > 4:
		return
	player.request_callout("Keep moving")
	hud.show_message("FIELD LOG // CHAPTER %02d" % number, 1.7)
	begin_chapter(number, true)

func _chapter_spawn(number: int) -> Vector3:
	match number:
		1: return Vector3(0, 1.0, 0)
		2: return Vector3(0, 1.2, -43.5)
		3: return Vector3(0, 9.2, -119.0)
		4: return Vector3(0, 10.3, -184.0)
	return Vector3.ZERO

func _clear_world() -> void:
	for child in world_root.get_children():
		child.queue_free()

func _reset_chapter_flags() -> void:
	relay_door_open = false
	ambush_spawned = false
	boss_spawned = false
	boss_alive = false
	boss_reference = null
	helicopter_ready = false

func _save_checkpoint() -> void:
	SaveManager.save_checkpoint(chapter, {
		"health": player.health,
		"stamina": player.stamina,
		"ammo": player.ammo,
		"medkits": player.medkits,
		"gear": player.gear_found,
		"pistol": player.pistol_found,
		"relay_key": relay_key
	})

func _build_chapter(number: int) -> void:
	_create_lighting(number)
	match number:
		1: _build_whiteout()
		2: _build_ascent()
		3: _build_relay()
		4: _build_summit()

func _create_environment() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "MountainAtmosphere"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.075, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.49, 0.53)
	env.ambient_light_energy = 0.48
	env.fog_enabled = true
	env.fog_light_color = Color(0.63, 0.69, 0.71)
	env.fog_density = 0.035
	env_node.environment = env
	add_child(env_node)

func apply_fog_quality(quality: int) -> void:
	_fog_quality = clampi(quality, 0, 2)
	var node := get_node_or_null("MountainAtmosphere") as WorldEnvironment
	if not node or not node.environment:
		return
	node.environment.fog_density = [0.012, 0.035, 0.075][_fog_quality]
	node.environment.fog_light_color = [Color(0.72, 0.78, 0.79), Color(0.63, 0.69, 0.71), Color(0.51, 0.58, 0.61)][_fog_quality]

func _create_lighting(number: int) -> void:
	var key := DirectionalLight3D.new()
	key.name = "FlatWinterSun"
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_color = Color(0.68, 0.75, 0.8) if number < 4 else Color(0.77, 0.68, 0.59)
	key.light_energy = 0.42 if number < 4 else 0.55
	key.shadow_enabled = true
	world_root.add_child(key)

func _build_whiteout() -> void:
	var snow := Color(0.48, 0.54, 0.56)
	_floor(Vector3(0, -0.55, -22), Vector3(18, 1, 100), snow)
	_box("Left precipice", Vector3(-9.8, 7.0, -22), Vector3(2, 17, 100), Color(0.27, 0.33, 0.35))
	_box("Right precipice", Vector3(9.8, 7.0, -22), Vector3(2, 17, 100), Color(0.31, 0.37, 0.39))
	_box("Ridge lip", Vector3(0, -2.0, -51), Vector3(21, 4, 10), Color(0.35, 0.4, 0.41))
	_box("Wrecked expedition sled", Vector3(-3.5, 0.25, -11), Vector3(2.4, 0.55, 1.1), Color(0.19, 0.24, 0.25), Vector3(0, 0.32, 0.12))
	_box("Rusted beacon", Vector3(4.2, 1.4, -26), Vector3(0.3, 3.2, 0.3), Color(0.31, 0.24, 0.19))
	_pickup("gear", 1, "OLD CLIMBING RIG", Vector3(-3.0, 0.45, -9.0))
	_pickup("medkit", 1, "FIELD MEDKIT", Vector3(2.8, 0.35, -16.0))
	_pickup("battery", 1, "WARMER CELL", Vector3(-5.0, 0.35, -20.0))
	_interactable("whiteout_exit", Vector3(0, 0.6, -34.5), "CLIMBING ROUTE", Color(0.58, 0.75, 0.76))
	_anchor(Vector3(0, 2.7, -31.0))
	_add_stalker(Vector3(0, 0.1, -6.0), true)

func _build_ascent() -> void:
	_floor(Vector3(0, 4.1, -78), Vector3(15, 1.1, 84), Color(0.39, 0.46, 0.48), Vector3(-0.105, 0, 0))
	_box("Knife-edge west wall", Vector3(-9, 9, -78), Vector3(3, 20, 92), Color(0.28, 0.34, 0.36), Vector3(-0.105, 0, 0))
	_box("Knife-edge east wall", Vector3(9, 9, -78), Vector3(3, 20, 92), Color(0.25, 0.31, 0.33), Vector3(-0.105, 0, 0))
	for z in [-54.0, -67.0, -82.0, -96.0, -107.0]:
		var y := 4.1 + (-78.0 - z) * 0.105
		_box("Exposed snow shelf", Vector3(0, y, z), Vector3(5.8, 0.7, 3.3), Color(0.55, 0.61, 0.61))
	_anchor(Vector3(0, 4.0, -57.0))
	_anchor(Vector3(-1.2, 6.3, -73.0))
	_anchor(Vector3(1.4, 8.0, -94.0))
	_pickup("ammo", 5, "LOOSE ROUNDS", Vector3(2.2, 2.3, -61.0))
	_pickup("battery", 1, "SPARE BATTERY", Vector3(-2.2, 4.8, -88.0))
	_interactable("ascent_exit", Vector3(0, 8.3, -109), "RELAY ACCESS", Color(0.61, 0.76, 0.7))
	_create_ambush_marker()

func _build_relay() -> void:
	_floor(Vector3(0, 8.55, -155), Vector3(22, 1, 84), Color(0.3, 0.34, 0.34))
	_box("Relay north wall", Vector3(0, 13, -125), Vector3(20, 9, 1), Color(0.17, 0.2, 0.2))
	_box("Relay west facade", Vector3(-9.7, 13, -144), Vector3(1, 9, 38), Color(0.18, 0.21, 0.21))
	_box("Relay east facade", Vector3(9.7, 13, -144), Vector3(1, 9, 38), Color(0.16, 0.19, 0.2))
	_box("Broken roof section", Vector3(-4.8, 17.4, -145), Vector3(9, 0.6, 26), Color(0.19, 0.22, 0.22), Vector3(0.04, 0, -0.08))
	_box("Collapsed antenna", Vector3(5, 11.4, -136), Vector3(0.4, 9, 0.4), Color(0.31, 0.3, 0.26), Vector3(0, 0, 0.16))
	_box("Server bank", Vector3(-4.8, 10.7, -142), Vector3(1.4, 3.2, 4.2), Color(0.12, 0.17, 0.18))
	_box("Server bank", Vector3(4.8, 10.7, -150), Vector3(1.4, 3.2, 4.2), Color(0.12, 0.17, 0.18))
	_box("Relay terminal", Vector3(0, 10.1, -140), Vector3(1.2, 1.6, 0.4), Color(0.17, 0.31, 0.3))
	_pickup("pistol", 1, "SERVICE PISTOL", Vector3(-2.3, 9.2, -128.0))
	_pickup("ammo", 8, "AMMUNITION CRATE", Vector3(3.2, 9.15, -133.0))
	_pickup("medkit", 1, "SEALED MEDKIT", Vector3(-6.2, 9.1, -138.0))
	_pickup("key", 1, "RELAY KEY / C-09", Vector3(-4.3, 9.5, -145.0))
	_pickup("ammo", 8, "LOCKER AMMO", Vector3(6.2, 9.1, -146.0))
	_pickup("battery", 1, "BACKUP CELL", Vector3(2.6, 9.1, -151.0))
	_interactable("relay_door", Vector3(0, 9.8, -153.5), "SECURITY BULKHEAD", Color(0.6, 0.36, 0.26))
	_box("Mini-boss arena rubble", Vector3(-6, 9.7, -165), Vector3(2.4, 2.4, 2.2), Color(0.2, 0.24, 0.24))
	_box("Mini-boss arena rubble", Vector3(6, 9.6, -169), Vector3(3, 1.8, 2.5), Color(0.23, 0.25, 0.24))

func _build_summit() -> void:
	_floor(Vector3(0, 9.8, -217), Vector3(20, 1, 74), Color(0.42, 0.42, 0.4))
	_box("Summit west ridge", Vector3(-11, 13, -216), Vector3(3, 8, 72), Color(0.3, 0.33, 0.33))
	_box("Summit east ridge", Vector3(11, 13, -216), Vector3(3, 8, 72), Color(0.33, 0.34, 0.32))
	_box("Signal mast base", Vector3(0, 10.7, -203), Vector3(3.2, 2.2, 3.2), Color(0.18, 0.2, 0.2))
	_box("Signal mast", Vector3(0, 17.5, -203), Vector3(0.35, 13, 0.35), Color(0.29, 0.28, 0.24))
	for side in [-1.0, 1.0]:
		_box("Bent transmitter", Vector3(side * 1.4, 20.2, -203), Vector3(0.13, 4.3, 0.13), Color(0.32, 0.29, 0.24), Vector3(0, 0, side * 0.17))
	_pickup("ammo", 10, "EMERGENCY AMMO", Vector3(-5.5, 10.5, -196.0))
	_pickup("medkit", 1, "SUMMIT MEDKIT", Vector3(5.4, 10.35, -198.0))
	_pickup("ammo", 8, "SIGNAL CACHE", Vector3(-6.0, 10.4, -222.0))
	_build_helicopter()

func _build_helicopter() -> void:
	var heli := Node3D.new()
	heli.name = "EvacuationHelicopter"
	heli.position = Vector3(2.5, 10.2, -239)
	world_root.add_child(heli)
	_box_under(heli, "Helicopter fuselage", Vector3.ZERO, Vector3(3.8, 1.4, 5.8), Color(0.16, 0.23, 0.22))
	_box_under(heli, "Cockpit glass", Vector3(0, 0.18, -2.4), Vector3(2.7, 1, 1.3), Color(0.23, 0.34, 0.34))
	_box_under(heli, "Tail boom", Vector3(0, 0.1, 4.4), Vector3(0.28, 0.36, 4.6), Color(0.17, 0.23, 0.22))
	_box_under(heli, "Main rotor", Vector3(0, 1.2, 0), Vector3(10, 0.08, 0.28), Color(0.12, 0.15, 0.15))
	var landing := OmniLight3D.new()
	landing.light_color = Color(0.72, 0.68, 0.49)
	landing.light_energy = 1.2
	landing.omni_range = 15
	landing.position = Vector3(0, 1, -2.5)
	heli.add_child(landing)
	_interactable("helicopter", Vector3(2.5, 11.1, -239), "BOARD EVAC", Color(0.72, 0.67, 0.44))
	var pad := _box("Evacuation pad", Vector3(2.5, 10.0, -239), Vector3(9, 0.2, 8), Color(0.24, 0.29, 0.28), Vector3.ZERO, false)
	pad.position.y = 10.0

# -----------------------------------------------------------------------------
# Procedural geometry and gameplay helpers
# -----------------------------------------------------------------------------

func _floor(at: Vector3, size: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> StaticBody3D:
	return _box("Snow floor", at, size, color, rotation, true)

func _box(body_name: String, at: Vector3, size: Vector3, color: Color,
		rotation: Vector3 = Vector3.ZERO, collision := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = at
	body.rotation = rotation
	world_root.add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	if collision:
		var shape_instance := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_instance.shape = shape
		body.add_child(shape_instance)
	return body

func _box_under(parent: Node3D, body_name: String, at: Vector3, size: Vector3,
		color: Color, rotation: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = at
	body.rotation = rotation
	parent.add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.78
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	var shape_instance := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_instance.shape = shape
	body.add_child(shape_instance)
	return body

func _pickup(kind: String, amount: int, display_name: String, at: Vector3) -> SupplyPickup:
	var pickup := SupplyPickup.new()
	pickup.name = "Pickup_" + kind
	pickup.item_type = kind
	pickup.amount = amount
	pickup.display_name = display_name
	pickup.position = at
	pickup.set_script(load("res://scripts/supply_pickup.gd"))
	world_root.add_child(pickup)
	return pickup

func _interactable(id: String, at: Vector3, prompt: String, color: Color) -> Area3D:
	var area := Area3D.new()
	area.name = "Interact_" + id
	area.position = at
	area.set_meta("interaction_id", id)
	area.set_meta("prompt", prompt)
	area.set_script(load("res://scripts/director_interactable.gd")
	area.call("set_interaction", id, prompt)
	world_root.add_child(area)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.22
	mesh.bottom_radius = 0.22
	mesh.height = 0.16
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.8
	mesh_instance.material_override = material
	area.add_child(mesh_instance)
	var shape_instance := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.8
	shape_instance.shape = shape
	area.add_child(shape_instance)
	return area

func _anchor(at: Vector3) -> Area3D:
	var anchor := Area3D.new()
	anchor.name = "GrappleAnchor"
	anchor.position = at
	anchor.collision_layer = 1
	anchor.collision_mask = 0
	anchor.monitoring = true
	anchor.monitorable = true
	anchor.add_to_group("grapple_anchor")
	world_root.add_child(anchor)
	var mesh_instance := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.10
	mesh.outer_radius = 0.28
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.62, 0.58, 0.48)
	material.metallic = 0.75
	mesh_instance.material_override = material
	anchor.add_child(mesh_instance)
	var shape_instance := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	shape_instance.shape = shape
	anchor.add_child(shape_instance)
	return anchor

func _add_stalker(at: Vector3, passive := false) -> EnemyStalker:
	var stalker := EnemyStalker.new()
	stalker.name = "RidgeStalker"
	stalker.passive_until_called = passive
	stalker.position = at
	stalker.set_script(load("res://scripts/enemy_stalker.gd"))
	world_root.add_child(stalker)
	return stalker

func _create_ambush_marker() -> Area3D:
	var marker := Area3D.new()
	marker.name = "AmbushMarker"
	marker.position = Vector3(0, 6.0, -97.0)
	world_root.add_child(marker)
	var shape_instance := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(10, 8, 3)
	shape_instance.shape = shape
	marker.body_entered.connect(_on_ambush_marker_entered)
	return marker

func _on_ambush_marker_entered(body: Node3D) -> void:
	if not ambush_spawned and body.is_in_group("player"):
		ambush_spawned = true
		hud.show_message("Something is moving above the anchor line.", 3.5)
		_add_stalker(Vector3(6.0, 7.0, -102.0), false)
		_save_checkpoint()

func _spawn_boss(final_boss: bool) -> void:
	if boss_spawned:
		return
	boss_spawned = true
	boss_alive = true
	var boss := BossController.new()
	boss.name = "RelayKeeper" if not final_boss else "SummitSignal"
	boss.is_final = final_boss
	boss.max_health = 360.0 if not final_boss else 520.0
	boss.boss_name = "THE RELAY KEEPER" if not final_boss else "ARCHIVE SIGNAL"
	boss.set_script(load("res://scripts/boss_controller.gd"))
	boss.position = Vector3(0, 9.1, -174.0) if not final_boss else Vector3(0, 10.2, -225.0)
	world_root.add_child(boss)
	boss_reference = boss
	hud.set_boss(boss.boss_name, boss.health, boss.max_health)
	boss.defeated.connect(func(_is_final: bool): boss_defeated(_is_final))

func collect_key() -> void:
	relay_key = true
	player.request_callout("Relay key. C-09. This opens the bulkhead.")
	hud.set_objective("Return to the bulkhead. Use the Relay Key.")
	_save_checkpoint()

func on_pickup(kind: String, display_name: String) -> void:
	hud.show_message(display_name + " RECOVERED", 2.2)
	if kind == "gear":
		hud.set_objective("Reach the exposed traverse. Press F near anchor marks.")
	elif kind == "pistol":
		hud.set_objective("Find the security bulkhead and obtain the relay key.")
	_save_checkpoint()

func enemy_defeated(_enemy: Node) -> void:
	hud.show_message("The creature withdrew below the snow.", 3.0)

func boss_health_changed(health: float, maximum: float, boss_name: String) -> void:
	hud.set_boss(boss_name, health, maximum)

func boss_defeated(is_final: bool) -> void:
	boss_alive = false
	hud.hide_boss()
	if is_final:
		helicopter_ready = true
		hud.set_objective("The signal is dead. Board the helicopter.")
		hud.show_message("ARCHIVE 09: TRANSMISSION INTERRUPTED", 4.5)
	else:
		relay_door_open = true
		hud.set_objective("The relay is silent. Escape toward the summit.")
		hud.show_message("RELAY KEEPER DESTROYED", 3.5)
		get_tree().create_timer(1.0).timeout.connect(func(): transition_chapter(4))

func _on_player_died() -> void:
	trigger_bad_ending("The mountain erased the final field log.")

func trigger_bad_ending(reason: String) -> void:
	if ending:
		return
	ending = true
	paused = true
	player.movement_locked = true
	hud.show_ending("BAD ENDING // LOST", reason + "\nNo recovery signal was found.", false)

func _play_opening() -> void:
	hud.show_message("09:17 // RIDGE EXTERNAL WEATHER STATION", 4.0)

func _create_menu_backdrop() -> void:
	world_root = world_root if is_instance_valid(world_root) else Node3D.new()
	_floor(Vector3(0, -0.55, 0), Vector3(80, 1, 80), Color(0.38, 0.44, 0.46))

# Interactable nodes created by this director call this callback through the
# supply-pickup fallback script. The callback resolves the interaction ID.
func interaction_requested(id: String) -> void:
	match id:
		"whiteout_exit", "ascent_exit":
			if chapter == 1 and player.gear_found:
				transition_chapter(2)
			elif chapter == 2:
				transition_chapter(3)
			else:
				hud.show_message("The route is blocked. Find the required equipment.", 3.0)
		"relay_door":
			if relay_key:
				relay_door_open = true
				hud.show_message("C-09 BULKHEAD RELEASED", 3.0)
				hud.set_objective("Enter the summit route. Destroy the signal.")
			else:
				hud.show_message("RELAY KEY REQUIRED", 3.0)
		"helicopter":
			if helicopter_ready:
				ending = true
				paused = true
				player.movement_locked = true
				SaveManager.clear_checkpoint()
				hud.show_ending("GOOD ENDING // EVACUATED", "The helicopter leaves the ridge behind. Behind you, Archive 09 goes dark—and so does the voice that called itself you.", true)
			else:
				hud.show_message("The helicopter cannot leave until the summit signal is dead.", 3.0)

# Wire-up: Node3D root with PlayerFPS CharacterBody3D child. This script generates its WorldEnvironment, stages, pickups, interactables, stalkers, bosses and HUD procedurally; add it to the main scene root.
