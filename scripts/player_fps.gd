extends CharacterBody3D
class_name PlayerFPS
## First-person movement, combat and survival state. Touch UI calls the same public action methods.

signal stats_changed(health: float, stamina: float, ammo: int, medkits: int)
signal callout_requested(line: String)
signal died

@export var walk_speed := 4.2
@export var sprint_speed := 6.8
@export var jump_velocity := 4.8
@export var max_health := 100.0
@export var max_stamina := 100.0
@export var max_ammo := 18
@export var max_medkits := 3
var health := 100.0
var stamina := 100.0
var ammo := 8
var medkits := 1
var gear_found := false
var pistol_found := false
var movement_locked := true
var touch_move := Vector2.ZERO
var touch_jump_pending := false
var look_delta := Vector2.ZERO
var _callout_timer := 0.0
var _attack_timer := 0.0
var _head: Node3D
var _camera: Camera3D
var _aim_ray: RayCast3D
var _grapple: Node
var _director: Node
var _callout_lines := ["What the heck...", "Not again", "Keep moving"]
var _callout_index := 0

func _ready() -> void:
	_director = get_parent()
	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = 0.58
	add_child(_head)
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_camera.fov = float(SaveManager.options.get("fov", 78.0))
	_head.add_child(_camera)
	_aim_ray = RayCast3D.new()
	_aim_ray.name = "AimRay"
	_aim_ray.target_position = Vector3(0, 0, -3.2)
	_aim_ray.collide_with_areas = true
	_aim_ray.collide_with_bodies = true
	_camera.add_child(_aim_ray)
	_grapple = Node.new()
	_grapple.name = "GrappleSystem"
	_grapple.set_script(load("res://scripts/grapple_system.gd"))
	add_child(_grapple)
	_grapple.set("player", self)
	_grapple.set("camera", _camera)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_emit_stats()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := float(SaveManager.options.get("sensitivity", 0.12))
		rotate_y(-event.relative.x * sensitivity * 0.01)
		_head.rotate_x(-event.relative.y * sensitivity * 0.01)
		_head.rotation.x = clampf(_head.rotation.x, deg_to_rad(-84), deg_to_rad(84))
	elif event is InputEventScreenDrag:
		look_delta += event.relative
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if not look_delta.is_zero_approx():
		var sensitivity := float(SaveManager.options.get("sensitivity", 0.12))
		rotate_y(-look_delta.x * sensitivity * 0.01)
		_head.rotate_x(-look_delta.y * sensitivity * 0.01)
		_head.rotation.x = clampf(_head.rotation.x, deg_to_rad(-84), deg_to_rad(84))
		look_delta = Vector2.ZERO
	_callout_timer = maxf(0.0, _callout_timer - delta)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if Input.is_action_just_pressed("interact"):
		interact()
	if Input.is_action_just_pressed("attack"):
		attack()
	if Input.is_action_just_pressed("shoot"):
		shoot()
	if Input.is_action_just_pressed("rope"):
		_grapple.call("toggle_rope")
	if Input.is_action_just_pressed("heal"):
		heal()
	if health <= 25.0 and _callout_timer <= 0.0 and health > 0.0:
		request_callout("Keep moving")

func _physics_process(delta: float) -> void:
	if movement_locked:
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= 15.5 * delta
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if touch_move.length() > input_vec.length():
		input_vec = touch_move
	var direction := (transform.basis * Vector3(input_vec.x, 0, input_vec.y)).normalized()
	var sprinting := (Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)) and stamina > 0.0 and input_vec.length() > 0.1
	var speed := sprint_speed if sprinting else walk_speed
	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, walk_speed * 5 * delta)
		velocity.z = move_toward(velocity.z, 0, walk_speed * 5 * delta)
	if sprinting:
		stamina = maxf(0.0, stamina - 25.0 * delta)
	else:
		stamina = minf(max_stamina, stamina + 14.0 * delta)
	if (Input.is_action_just_pressed("jump") or touch_jump_pending) and is_on_floor() and stamina >= 8:
		velocity.y = jump_velocity
		stamina -= 8
	touch_jump_pending = false
	move_and_slide()
	if global_position.y < -18:
		if _director and _director.has_method("trigger_bad_ending"):
			_director.call("trigger_bad_ending", "The ridge gave way beneath you.")
		else:
			take_damage(100.0)
	_emit_stats()

func interact() -> void:
	_aim_ray.force_raycast_update()
	if not _aim_ray.is_colliding():
		return
	var target := _aim_ray.get_collider()
	if target and target.has_method("interact"):
		target.call("interact", self)
	elif target and target.has_method("collect"):
		target.call("collect", self)

func attack() -> void:
	if _attack_timer > 0.0:
		return
	_attack_timer = 0.55
	_aim_ray.force_raycast_update()
	if _aim_ray.is_colliding():
		var target := _aim_ray.get_collider()
		if target and target.has_method("take_damage"):
			target.call("take_damage", 28.0, self)

func shoot() -> void:
	if ammo <= 0 or not pistol_found or _attack_timer > 0.0:
		return
	_attack_timer = 0.32
	ammo -= 1
	_aim_ray.force_raycast_update()
	if _aim_ray.is_colliding():
		var target := _aim_ray.get_collider()
		if target and target.has_method("take_damage"):
			target.call("take_damage", 42.0, self)
	_emit_stats()

func heal() -> void:
	if medkits <= 0 or health >= max_health:
		return
	medkits -= 1
	health = minf(max_health, health + 45.0)
	_emit_stats()

func take_damage(amount: float, source: Node = null) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_emit_stats()
	if health <= 0.0:
		died.emit()
		if _director and _director.has_method("trigger_bad_ending"):
			_director.call("trigger_bad_ending", "The cold finally took hold.")

func add_item(kind: String, amount: int = 1) -> void:
	match kind:
		"gear":
			gear_found = true
		"pistol":
			pistol_found = true
		"ammo":
			ammo = mini(max_ammo, ammo + amount)
		"medkit":
			medkits = mini(max_medkits, medkits + amount)
		"battery":
			stamina = minf(max_stamina, stamina + float(amount) * 35.0)
	_emit_stats()

func request_callout(line: String = "") -> void:
	if _callout_timer > 0.0:
		return
	_callout_timer = 5.0
	if line.is_empty():
		line = _callout_lines[_callout_index % _callout_lines.size()]
		_callout_index += 1
	callout_requested.emit(line)

func set_touch_move(value: Vector2) -> void:
	touch_move = value.limit_length(1.0)

func do_touch_action(action: String) -> void:
	match action:
		"jump": touch_jump_pending = true
		"attack": attack()
		"shoot": shoot()
		"rope": _grapple.call("toggle_rope")
		"heal": heal()
		"interact": interact()

func _emit_stats() -> void:
	stats_changed.emit(health, stamina, ammo, medkits)

# Wire-up: CharacterBody3D with CapsuleShape3D collision child. Head/Camera3D/AimRay and GrappleSystem are created in _ready; connect HUD signals to stats_changed/callout_requested.
