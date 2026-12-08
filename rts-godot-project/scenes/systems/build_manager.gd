class_name BuildManager
extends Node2D

signal placing_tower(is_placing_tower: bool)
signal update_walls()

var worker_scene := preload("res://scenes/entities/units/worker.tscn")
var knight_scene := preload("res://scenes/entities/units/knight.tscn")
var archer_scene := preload("res://scenes/entities/units/archer.tscn")
var house_scene := preload("res://scenes/entities/buildings/house.tscn")
var wall_scene := preload("res://scenes/entities/buildings/wall.tscn")
var tower_scene := preload("res://scenes/entities/buildings/tower.tscn")
#region TESTS
var castle_scene := preload("res://scenes/entities/buildings/castle.tscn")
var zombie_scene := preload("res://scenes/entities/enemies/zombie.tscn")
var fat_zombie_scene := preload("res://scenes/entities/enemies/fat_zombie.tscn")
#endregion

const UNIT_SPAWN_OFFSET = Vector2(0, 50)

@export var _build_costs: BuildCosts

var walls_in_map: Array[Wall] = []
var _entity_being_placed_name: String
var _mouse_hovering_build_panel: bool = false:
	set(new_value):
		_mouse_hovering_build_panel = new_value
var _ghost_building: Sprite2D
var _tower_range_visual_aid: RangeVisualAid
var _wall_building_mode: bool = false
var _disallow_building: bool = false:
	set(new_value):
		_attach_ghost_texture(new_value)
		if _entity_being_placed_name == "tower":
			_tower_range_visual_aid.red = new_value
		_disallow_building = new_value

var _entities_node: Node2D
var _water_cells: Array[Vector2i]
var _navigation_region: NavigationRegion2D
var _base_layer: TileMapLayer
var _selection_comp: SelectionComponent
var _wall_building_manager: WallBuildingManager
var _resource_manager: ResourceManager
var _hud: CanvasLayer

@onready var _level: Node2D = get_parent()
@onready var _printer: Printer = Printer.new(name)


func _ready() -> void:
	_entities_node = get_tree().get_first_node_in_group("entities_node")
	_navigation_region = get_tree().get_first_node_in_group("navigation_region")
	_base_layer = get_tree().get_first_node_in_group("base_layer")
	_selection_comp = get_tree().get_first_node_in_group("selection_component")
	_resource_manager = get_tree().get_first_node_in_group("resource_manager")
	_hud = get_tree().get_first_node_in_group("hud")

	_hud.spawn_entity.connect(_on_spawn_entity)
	_hud.mouse_hover.connect(func(is_hovering): _mouse_hovering_build_panel = is_hovering)

	var used_cells = _base_layer.get_used_cells()
	_water_cells = used_cells.filter(
			func(cell):
				return _base_layer.get_cell_tile_data(cell).get_custom_data("is_water")
	)


func _process(_delta: float) -> void:
	if _ghost_building and not _wall_building_mode:
		_ghost_building.global_position = get_global_mouse_position()
		_check_building_overlap()


func _input(event: InputEvent) -> void:
	if _entity_being_placed_name and not _wall_building_mode:
		if (
				not _disallow_building
				and not _mouse_hovering_build_panel
				and event is InputEventMouseButton
				and event.button_index == MOUSE_BUTTON_LEFT
		):
			match _entity_being_placed_name:
				"house":
					_spawn_building(house_scene.instantiate())
				"tower":
					_spawn_building(tower_scene.instantiate())
				#region TESTS
				"castle":
					_spawn_castle()
				"zombie":
					_spawn_enemy(zombie_scene.instantiate())
				"fat_zombie":
					_spawn_enemy(fat_zombie_scene.instantiate())
				#endregion

			_clear_placing_state()

		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			_clear_placing_state()


func _on_spawn_entity(entity_name: String) -> void:
	# Para unidades.
	if _level.castle:
		match entity_name:
			"worker":
				_spawn_unit(worker_scene.instantiate())
				return
			"knight":
				_spawn_unit(knight_scene.instantiate())
				return
			"archer":
				_spawn_unit(archer_scene.instantiate())
				return

	# Para el resto de entidades que requieren un segundo click (edificios y unidades test)
	_clear_placing_state()
	_entity_being_placed_name = entity_name
	if ["castle", "house", "wall", "tower"].any(
		func(building):
			return building == entity_name,
	):
		_attach_building_ghost(_entity_being_placed_name)


func _spawn_unit(unit: BaseUnit) -> void:
	if _request_resources(unit.name, true):
		unit.global_position = _level.castle.global_position + UNIT_SPAWN_OFFSET + \
				Vector2(randf(), randf()) * 100
		_entities_node.get_node("Units").add_child(unit)
	else:
		_printer.cprint("not enough resources for " + unit.name)


func _spawn_building(building: BaseBuilding) -> void:
	if _request_resources(building.name):
		building.global_position = _ghost_building.global_position \
				+ Vector2(0, (_ghost_building.get_rect().size.y / 2 - 3))
		building.tree_exited.connect(_rebake_navigation)
		_entities_node.get_node("Buildings").add_child(building)
		_rebake_navigation()
		_clear_placing_state()
	else:
		_printer.cprint("not enough resources for " + building.name)


func _attach_building_ghost(entity_name: String) -> void:
	_ghost_building = Sprite2D.new()
	_attach_ghost_texture()

	if entity_name == "tower":
		_tower_range_visual_aid = RangeVisualAid.new()
		_tower_range_visual_aid.position.y = _ghost_building.get_rect().size.y / 2
		_ghost_building.add_child(_tower_range_visual_aid)
		placing_tower.emit(true)
	elif entity_name == "wall":
		_wall_building_manager = WallBuildingManager.new(
				_ghost_building, _entities_node, _water_cells
		)
		_wall_building_manager.spawn_walls.connect(_on_spawn_walls)
		add_child(_wall_building_manager)
		_wall_building_mode = true
		_selection_comp.toggle_active(false)
		return

	add_child(_ghost_building)


func _attach_ghost_texture(red: bool = false) -> void:
	var atlas = AtlasTexture.new()
	var atlas_path: String
	if red:
		atlas_path = "res://assets/textures/entities/buildings/" \
				+ _entity_being_placed_name + "_ghost_red.png"
	else:
		atlas_path = "res://assets/textures/entities/buildings/" \
				+ _entity_being_placed_name + "_ghost.png"
	atlas.atlas = load(atlas_path)
	_ghost_building.texture = atlas


func _check_building_overlap() -> void:
	var ghost_area: Rect2 = Rect2(
		get_global_mouse_position() - GlobalVariables.TILE_SIZE / 2,
		GlobalVariables.TILE_SIZE
	)
	var obstacles: Array[Rect2]

	for resource in _entities_node.get_node("Resources").get_children():
		obstacles.append(_get_area_with_margins(resource.get_rect_global()))
	for building in _entities_node.get_node("Buildings").get_children():
		obstacles.append(_get_area_with_margins(building.get_rect_global()))
	for cell in _water_cells:
		obstacles.append(_get_area_with_margins(
				Rect2(
						_base_layer.map_to_local(cell) - GlobalVariables.TILE_SIZE / 2,
						GlobalVariables.TILE_SIZE
				)
		))

	_disallow_building = obstacles.any(func(area: Rect2) -> bool: return area.intersects(ghost_area))


func _get_area_with_margins(area: Rect2) -> Rect2:
	const AREA_MARGIN = Vector2(32, 32)

	area.position -= AREA_MARGIN
	area.size += AREA_MARGIN * 2
	return area


func _clear_placing_state() -> void:
	if _entity_being_placed_name == "tower":
		placing_tower.emit(false)
	elif _entity_being_placed_name == "wall":
		_wall_building_manager = null
		_wall_building_mode = false
		_selection_comp.toggle_active(true)

	if _ghost_building:
		_ghost_building.queue_free()
		_ghost_building = null

	_entity_being_placed_name = ""


func _rebake_navigation() -> void:
	_navigation_region.bake_navigation_polygon.call_deferred()


func _on_spawn_walls(tiles: Array[Vector2]) -> void:
	for tile in tiles:
		if _request_resources("Wall"):
			var wall: Wall = wall_scene.instantiate()
			wall.global_position = _base_layer.map_to_local(tile) + \
					Vector2(0, GlobalVariables.TILE_SIZE.y / 2 - 4)
			wall.tree_exited.connect(_rebake_navigation)
			_entities_node.get_node("Buildings").add_child(wall)
			walls_in_map.append(wall)
			wall.tree_exiting.connect(_on_wall_exiting.bind(wall))
		else:
			_printer.cprint("not enough resources for Wall")
	update_walls.emit()
	_rebake_navigation()
	_clear_placing_state()


func spawn_wall_from_save_file(wall: Wall) -> void:
	walls_in_map.append(wall)
	wall.tree_exited.connect(_rebake_navigation)
	wall.tree_exiting.connect(_on_wall_exiting.bind(wall))
	_entities_node.get_node("Buildings").add_child(wall)
	update_walls.emit()


func _on_wall_exiting(wall: Wall) -> void:
	walls_in_map.erase(wall)
	update_walls.emit()


func _request_resources(entity_name: String, is_unit: bool = false) -> bool:
	var costs: Array[int] = _build_costs.get_costs(entity_name)
	var has_enough_resources: bool = _resource_manager.decrement_resources(costs, is_unit)
	return has_enough_resources


#region TESTS
func _spawn_castle() -> void:
	# Solo puede haber un castillo a la vez.
	if _level.castle == null or !is_instance_valid(_level.castle):
		var castle: Castle = castle_scene.instantiate()
		_spawn_building(castle)
		_level.castle = castle


func _spawn_enemy(enemy: BaseEnemy) -> void:
	enemy.global_position = get_global_mouse_position()
	_entities_node.get_node("Enemies").add_child(enemy)
#endregion
