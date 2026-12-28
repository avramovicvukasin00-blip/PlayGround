extends Area3D
class_name SupplyPickup
## Collectible supplies and story objects. Press E / INTERACT while looking at the object.

@export_enum("gear", "pistol", "ammo", "medkit", "battery", "key", "signal_flare") var item_type := "ammo"
@export var amount := 1
@export var display_name := "SUPPLY CACHE"
@export var one_shot := true
var collected := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = true
	if get_child_count() == 0:
		_build_visual()

func interact(player: Node) -> void:
	collect(player)

func collect(player: Node) -> void:
	if collected or not player or not player.has_method("add_item"):
		return
	if item_type == "key":
		var director := get_tree().get_first_node_in_group("game_director")
		if director:
			director.call("collect_key")
	else:
		player.call("add_item", item_type, amount)
	collected = true
	var director := get_tree().get_first_node_in_group("game_director")
	if director and director.has_method("on_pickup"):
		director.call("on_pickup", item_type, display_name)
	if one_shot:
		queue_free()

func _build_visual() -> void:
	var body := MeshInstance3D.new()
	body.name = "SupplyMesh"
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.3, 0.34)
	body.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.29, 0.28) if item_type in ["gear", "key"] else Color(0.58, 0.27, 0.13)
	material.metallic = 0.32
	body.material_override = material
	add_child(body)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.7
	shape.shape = sphere
	add_child(shape)
	var light := OmniLight3D.new()
	light.light_color = Color(0.55, 0.72, 0.74)
	light.light_energy = 0.25
	light.omni_range = 2.5
	add_child(light)

# Wire-up: Area3D with CollisionShape3D (auto-created if absent) and this script. Set item_type/display_name in the Inspector; include Area3D in collision layer 0 and ensure player AimRay queries areas.
