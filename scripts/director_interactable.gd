extends Area3D
class_name DirectorInteractable
## A director-owned interaction target. The player raycast calls interact().

var interaction_id := ""
var prompt := ""

func set_interaction(id: String, label: String) -> void:
	interaction_id = id
	prompt = label
	set_meta("interaction_id", id)
	set_meta("prompt", label)

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	monitoring = true
	monitorable = true

func interact(_player: Node) -> void:
	var director := get_tree().get_first_node_in_group("game_director")
	if director and director.has_method("interaction_requested"):
		director.call("interaction_requested", interaction_id)
