extends Node
class_name GrappleSystem
## Raycast-based rope attachment. Anchors are Area3D nodes in the "grapple_anchor" group.

var player: CharacterBody3D
var camera: Camera3D
var attached_anchor: Node3D
var rope_active := false
var rope_mesh: MeshInstance3D
var rope_material: StandardMaterial3D

func _ready() -> void:
	rope_mesh = MeshInstance3D.new()
	rope_mesh.name = "RopeLine"
	var immediate := ImmediateMesh.new()
	rope_mesh.mesh = immediate
	rope_material = StandardMaterial3D.new()
	rope_material.albedo_color = Color(0.74, 0.68, 0.55)
	rope_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rope_mesh.material_override = rope_material
	add_child(rope_mesh)

func toggle_rope() -> void:
	if rope_active:
		rope_active = false
		attached_anchor = null
		return
	if not camera:
		return
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * 30.0)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is Node and (collider as Node).is_in_group("grapple_anchor"):
		attached_anchor = collider as Node3D
		rope_active = true

func _physics_process(delta: float) -> void:
	if rope_active and is_instance_valid(attached_anchor) and is_instance_valid(player):
		var distance := player.global_position.distance_to(attached_anchor.global_position)
		if distance > 34.0:
			rope_active = false
			attached_anchor = null
		else:
			var climb := clampf((attached_anchor.global_position.y - player.global_position.y), -1.0, 5.0)
			if climb > 0.0 and player.stamina > 0.0:
				player.velocity.y = maxf(player.velocity.y, minf(4.2, climb * 1.2))
				player.stamina = maxf(0.0, player.stamina - 5.0 * delta)
	_update_rope()

func _update_rope() -> void:
	if not rope_mesh or not is_instance_valid(attached_anchor) or not rope_active:
		if rope_mesh:
			rope_mesh.visible = false
		return
	rope_mesh.visible = true
	var immediate := rope_mesh.mesh as ImmediateMesh
	immediate.clear_surfaces()
	immediate.surface_begin(Mesh.PRIMITIVE_LINES, rope_material)
	immediate.surface_add_vertex(rope_mesh.to_local(camera.global_position - camera.global_basis.z * 0.25))
	immediate.surface_add_vertex(rope_mesh.to_local(attached_anchor.global_position))
	immediate.surface_end()

func _exit_tree() -> void:
	if is_instance_valid(rope_mesh):
		rope_mesh.queue_free()

# Wire-up: Child Node of the player's CharacterBody3D. Assign player and Camera3D references; add anchor Area3D nodes to the "grapple_anchor" group with collision enabled.
