extends CharacterBody3D
class_name BossController
## Encounter controller for both relay mini-boss and summit boss.

signal defeated(is_final: bool)
@export var boss_name := "THE RELAY KEEPER"
@export var max_health := 360.0
@export var is_final := false
@export var move_speed := 2.5
var health := 360.0
var target: CharacterBody3D
var attack_timer := 2.5
var phase := 1
var _alive := true
var _body: MeshInstance3D
var _barrel: Node3D

func _ready() -> void:
	health = max_health
	collision_layer = 2
	collision_mask = 1
	_build_model()
	if not target:
		var found := get_tree().get_first_node_in_group("player")
		if found is CharacterBody3D:
			target = found

func _physics_process(delta: float) -> void:
	if not _alive or not is_instance_valid(target):
		return
	attack_timer -= delta
	var difference := target.global_position - global_position
	var flat := Vector3(difference.x, 0, difference.z)
	var distance := flat.length()
	if distance > 0.2:
		look_at(global_position + flat.normalized(), Vector3.UP)
	var enraged := health < max_health * 0.5
	phase = 2 if enraged else 1
	if distance > 4.1:
		var direction := flat.normalized()
		var speed := move_speed * (1.35 if enraged else 1.0)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 6.0)
		if attack_timer <= 0.0:
			_attack(distance, flat.normalized())
			attack_timer = 2.5 if not enraged else 1.65
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if _body:
		_body.rotation.z = sin(Time.get_ticks_msec() * 0.002) * 0.025

func _attack(distance: float, direction: Vector3) -> void:
	if distance > 5.2:
		return
	var damage := 19.0 if not is_final else 24.0
	if phase == 2:
		damage *= 1.35
	target.take_damage(damage, self)
	if is_final and distance < 4.0:
		target.velocity += direction * 8.0 + Vector3.UP * 2.2
		if target.global_position.x > 3.0 or target.global_position.z < -18.0:
			target.take_damage(12.0, self)

func take_damage(amount: float, source: Node = null) -> void:
	if not _alive:
		return
	health -= amount
	if _body:
		_body.material_override.albedo_color = Color(0.35, 0.07, 0.07)
		get_tree().create_timer(0.12).timeout.connect(func():
			if is_instance_valid(_body):
				_body.material_override.albedo_color = Color(0.075, 0.085, 0.09)
		)
	var director := get_tree().get_first_node_in_group("game_director")
	if director:
		director.call("boss_health_changed", health, max_health, boss_name)
	if health <= 0.0:
		_alive = false
		defeated.emit(is_final)
		if director:
			director.call("boss_defeated", is_final)
		queue_free()

func _build_model() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.82
	capsule.height = 2.65
	collision.position.y = 1.25
	collision.shape = capsule
	add_child(collision)
	_body = MeshInstance3D.new()
	_body.name = "ShroudedForm"
	_body.position.y = 1.28
	var form := CapsuleMesh.new()
	form.radius = 0.86
	form.height = 2.7
	_body.mesh = form
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.075, 0.085, 0.09)
	hide.roughness = 0.92
	_body.material_override = hide
	add_child(_body)
	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.name = "LongArm"
		arm.position = Vector3(side * 0.78, 1.15, 0.02)
		arm.rotation.z = side * -0.25
		var arm_shape := CapsuleMesh.new()
		arm_shape.radius = 0.19
		arm_shape.height = 1.9
		arm.mesh = arm_shape
		arm.material_override = hide
		add_child(arm)
		var eye := MeshInstance3D.new()
		eye.name = "SignalEye"
		eye.position = Vector3(side * 0.22, 1.85, -0.56)
		var orb := SphereMesh.new()
		orb.radius = 0.09
		eye.mesh = orb
		var red := StandardMaterial3D.new()
		red.albedo_color = Color(0.52, 0.025, 0.02)
		red.emission_enabled = true
		red.emission = Color(0.75, 0.025, 0.008)
		eye.material_override = red
		add_child(eye)
	var antenna := MeshInstance3D.new()
	antenna.name = "BentAntenna"
	antenna.position = Vector3(0, 2.75, 0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.025
	pole.bottom_radius = 0.035
	pole.height = 1.2
	antenna.mesh = pole
	antenna.material_override = hide
	add_child(antenna)

# Wire-up: CharacterBody3D with this script, a player target (or player-group lookup), and clear arena collision. Set is_final/max_health/boss_name per encounter; the director listens for defeat and health updates.
