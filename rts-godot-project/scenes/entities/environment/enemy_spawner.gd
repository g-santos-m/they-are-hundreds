extends Node2D

signal enemy_destroyed

# Configuración de enemigos
@export_enum("Zombie", "FatZombie") var enemy_type: String
@export var enemies_per_wave: Array[int] = [0, 0, 0]
## Seconds per enemy spawned.
@export var spawning_rate = 1.0

var _enemy_scene: PackedScene
var _wave_number: int
var counter := 0

@onready var _spawning_timer := $SpawningTimer


func _ready() -> void:
	_spawning_timer.timeout.connect(_on_spawning_timer_timeout)

	_spawning_timer.wait_time = spawning_rate
	_set_enemy_scene()


func _set_enemy_scene() -> void:
	match enemy_type:
		"Zombie":
			_enemy_scene = preload("res://scenes/entities/enemies/zombie.tscn")
		"FatZombie":
			_enemy_scene = preload("res://scenes/entities/enemies/fat_zombie.tscn")


func begin_wave(wave_number: int) -> void:
	_wave_number = wave_number
	_spawning_timer.start()


func save_node() -> Dictionary:
	return {
		"path": get_path(),
		"counter": counter,
	}


func _on_spawning_timer_timeout() -> void:
	if counter < enemies_per_wave[_wave_number - 1]:
		_spawn_enemy()
		counter += 1
	else:
		_spawning_timer.stop()


func _spawn_enemy() -> void:
	var enemy: CharacterBody2D = _enemy_scene.instantiate()
	enemy.global_position = global_position
	enemy.name = enemy_type.to_lower() + "_" + str(enemy.id)
	enemy.destroyed.connect(_on_enemy_destroyed)
	get_tree().get_first_node_in_group("enemies_node").add_child(enemy)


func _on_enemy_destroyed() -> void:
	enemy_destroyed.emit()
