extends CharacterBody3D
class_name EnemyStalker
## Four-legged ridge predator AI: stalk, lunge, attack, retreat when badly hurt.

@export var max_health := 125.0
@export var move_speed := 3.5
@export var damage := 14.0
@export var notice_range := 18.0
@export var attack_range := 1.65
@export var passive_until_called := false
var health := 125.0
var target: CharacterBody3D
var attack_cooldown := 0.0
var lunge_timer := 0.0
var _muzzle: Node3D
var _body: MeshInstance3D
var _alive := true

func _ready() -> void:
	health = max_health
	collision_layer = 2
	collision_mask = 1
	_build_creature()
	if not target:
		var player := get_tree().get_first_node_in_group("player")
		if player is CharacterBody3D:
			target = player

func _physics_process(delta: float) -> void:
	if not _alive or not is_instance_valid(target):
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	lunge_timer = maxf(0.0, lunge_timer - delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	if passive_until_called or distance > notice_range:
		velocity = Vector3.ZERO
		return
	var direction := Vector3(offset.x, 0, offset.z).normalized()
	if direction.length() > 0.1:
		look_at(global_position + direction, Vector3.UP)
	if distance > attack_range:
		var speed := move_speed * (1.8 if distance > 5.0 else 1.0)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if lunge_timer <= 0.0 and distance < 7.0:
			velocity += direction * 3.5
			lunge_timer = 2.4
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 3)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 3)
		if attack_cooldown <= 0.0:
			attack_cooldown = 1.7
			target.take_damage(damage, self)
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if _body:
		_body.rotation.x = sin(Time.get_ticks_msec() * 0.014) * 0.08

func take_damage(amount: float, source: Node = null) -> void:
	if not _alive:
		return
	health -= amount
	passive_until_called = false
	if _body:
		_body.material_override.albedo_color = Color(0.35, 0.05, 0.06)
	if health <= 0.0:
		_alive = false
		var director := get_tree().get_first_node_in_group("game_director")
		if director:
			director.call("enemy_defeated", self)
		queue_free()

func retreat() -> void:
	passive_until_called = true
	move_speed = -absf(move_speed) * 1.7
	get_tree().create_timer(5.0).timeout.connect(func():
		if is_instance_valid(self):
			move_speed = absf(move_speed) / 1.7
			passive_until_called = false
	)

func _build_creature() -> void:
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.72
	capsule_shape.height = 1.55
	capsule.position.y = 0.68
	capsule.rotation.z = PI * 0.5
	capsule.shape = capsule_shape
	add_child(capsule)
	_body = MeshInstance3D.new()
	_body.name = "ShaggyBody"
	_body.position = Vector3(0, 0.74, 0)
	var shape := SphereMesh.new()
	shape.radius = 0.68
	shape.height = 1.42
	_body.mesh = shape
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.025, 0.03, 0.035)
	fur.roughness = 0.96
	_body.material_override = fur
	add_child(_body)
	var head := MeshInstance3D.new()
	head.name = "LowHead"
	head.position = Vector3(0, 0.66, -0.72)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.36
	head_mesh.height = 0.68
	head.mesh = head_mesh
	head.material_override = fur
	add_child(head)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.name = "BlackEye"
		eye.position = Vector3(side * 0.2, 0.78, -1.01)
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.072
		eye_mesh.height = 0.12
		eye.mesh = eye_mesh
		var black := StandardMaterial3D.new()
		black.albedo_color = Color(0.002, 0.003, 0.004)
		black.emission_enabled = true
		black.emission = Color(0.05, 0.065, 0.07)
		eye.material_override = black
		add_child(eye)
	for leg in 4:
		var limb := MeshInstance3D.new()
		limb.name = "FurredLeg%d" % leg
		limb.position = Vector3(-0.43 if leg % 2 == 0 else 0.43, 0.26, -0.45 if leg < 2 else 0.4)
		limb.rotation.z = 0.22 if leg % 2 == 0 else -0.22
		var leg_mesh := CapsuleMesh.new()
		leg_mesh.radius = 0.12
		leg_mesh.height = 0.72
		limb.mesh = leg_mesh
		limb.material_override = fur
		add_child(limb)
	for tooth_index in 4:
		var tooth := MeshInstance3D.new()
		tooth.name = "IvoryTooth%d" % tooth_index
		tooth.position = Vector3(-0.18 + tooth_index * 0.12, 0.5, -1.08)
		tooth.rotation.x = PI
		var fang := CylinderMesh.new()
		fang.top_radius = 0.0
		fang.bottom_radius = 0.035
		fang.height = 0.16
		tooth.mesh = fang
		var ivory := StandardMaterial3D.new()
		ivory.albedo_color = Color(0.78, 0.73, 0.62)
		tooth.material_override = ivory
		add_child(tooth)

# Wire-up: CharacterBody3D with this script; a target CharacterBody3D in group "player"; the creature mesh, eyes, teeth and collision are procedural. Use group "enemy" for encounters.
