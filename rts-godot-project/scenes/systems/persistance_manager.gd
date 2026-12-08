extends Node

# Persistance objects:
# - Units node and children
# - Enemiges node and children
# - Buildings node and children
# - ResourceManager node
# - WaveManager node and children

const SAVE_FILE_PATH: String = "user://save_file.json"

var load_save_flag: bool


func save_game() -> void:
	var save_file = FileAccess.open(SAVE_FILE_PATH, FileAccess.WRITE)

	var persistance_nodes: Array[Node] = get_tree().get_nodes_in_group("persistance")
	var children_nodes: Array[Node] = []
	var erasable_nodes: Array[Node] = []
	# Coge los hijos y descarta los nodos que no se deban salvar.
	for node in persistance_nodes:
		children_nodes.append_array(node.get_children())
	persistance_nodes.append_array(children_nodes)
	for node in persistance_nodes:
		if not node.has_method("save_node") or node.name == "Castle_1":
			erasable_nodes.append(node)
	for node in erasable_nodes:
		persistance_nodes.erase(node)

	for node in persistance_nodes:
		var node_data: Dictionary = node.save_node()
		var json_string = JSON.stringify(node_data)
		save_file.store_line(json_string)


func load_game(level: Node2D) -> void:
	var build_manager := get_tree().get_first_node_in_group("build_manager")
	var navigation_region := get_tree().get_first_node_in_group("navigation_region")

	if not FileAccess.file_exists(SAVE_FILE_PATH):
		return

	var save_file = FileAccess.open(SAVE_FILE_PATH, FileAccess.READ)
	# Recorre cada línea del archivo. Actualiza o crea cada nodo según corresponda.
	while save_file.get_position() < save_file.get_length():
		var json_string = save_file.get_line()
		var json = JSON.new()
		json.parse(json_string)
		var node_data: Dictionary = json.data

		var node: Node
		if node_data.has("path"):
			node = level.get_node(node_data["path"])
		else:
			# Los nodos que entren por esta rama son unidades, enemigos y edificios.
			node = load(node_data["filename"]).instantiate()
			node.global_position = Vector2(node_data["position_x"], node_data["position_y"])
			if node is Wall:
				build_manager.spawn_wall_from_save_file(node)
			else:
				get_node(node_data["parent"]).add_child(node)

		for key in node_data.keys():
			if key == "path" or key == "filename" or key == "parent" \
					or key == "position_x" or key == "position_y":
				continue
			node.set(key, node_data[key])
	navigation_region.bake_navigation_polygon.call_deferred()
