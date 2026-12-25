extends Node

func save_node() -> Dictionary:
	var entity: PhysicsBody2D = get_parent()
	return {
		"filename": entity.get_scene_file_path(),
		"parent": entity.get_parent().get_path(),
		"position_x": entity.global_position.x,
		"position_y": entity.global_position.y,
		"current_health": entity._health_comp.current_health,
	}
