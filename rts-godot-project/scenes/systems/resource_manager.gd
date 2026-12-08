class_name ResourceManager
extends Node

signal resources_updated(resources: Dictionary)

@export var starting_max_population: int = 10
@export var starting_gold: int = 100
@export var starting_wood: int = 100
@export var auto_gather_increment: int = 5
@export var auto_gather_interval: int = 5		# En segundos.

var _population: int = 0:
	set(new_value):
		_population = new_value
		resources_updated.emit(get_resources_dict())
var _max_population: int = starting_max_population:
	set(new_value):
		_max_population = new_value
		resources_updated.emit(get_resources_dict())
var _gold: int = starting_gold:
	set(new_value):
		_gold = new_value
		resources_updated.emit(get_resources_dict())
var _wood: int = starting_wood:
	set(new_value):
		_wood = new_value
		resources_updated.emit(get_resources_dict())

@onready var _auto_gather_timer: Timer = $Timer

func _ready() -> void:
	_auto_gather_timer.wait_time = auto_gather_interval
	_auto_gather_timer.timeout.connect(_auto_gather_resources)


func increment_gold():
	_gold += 20


func increment_wood():
	_wood += 15


func increment_max_population() -> void:
	_max_population += 5


func decrement_max_population() -> void:
	_max_population -= 5


func decrement_population() -> void:
	_population -= 1


func decrement_resources(resources_needed: Array[int], is_unit: bool) -> bool:
	if (
			_gold >= resources_needed[0]
			and _wood >= resources_needed[1]
			and (!is_unit or _population < _max_population)
	):
		_gold -= resources_needed[0]
		_wood -= resources_needed[1]
		if is_unit:
			_population += 1
		return true
	else:
		return false


func get_resources_dict() -> Dictionary:
	return {
		"population": _population,
		"max_population": _max_population,
		"gold": _gold,
		"wood": _wood,
	}


func save_node() -> Dictionary:
	return {
		"path": get_path(),
		"_population": _population,
		"_max_population": _max_population,
		"_gold": _gold,
		"_wood": _wood,
	}


func _auto_gather_resources() -> void:
	_gold += auto_gather_increment
	_wood += auto_gather_increment
