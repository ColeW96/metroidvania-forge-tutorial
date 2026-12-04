@tool
class_name MovingPlatform extends Node2D

const MOVING_PLATFORM = preload("uid://cuhb5dftnv4g")

## Time it takes for a platform to wait in a position
@export_range( 
	0.1, 10.0, 0.1,
	"or_greater",
	"hide_control",
	"suffix:s"
	) var position_duration : float = 1.0

@export var move_speed : float = 50.0

@export_category( "Locations" )
@export var location_color : Color = Color.WHITE

@export_tool_button( "Add Location", "Add" )
var add_location_button : Callable = add_location

@onready var platform: AnimatableBody2D = %Platform

var head : LocationMarker = null
var tail : LocationMarker = null

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	
	intialize_locations()
	
	await get_tree().create_timer( position_duration ).timeout
	
	if head:
		move_to_next_location( head )
	pass


func intialize_locations() -> void:
	var current_node : LocationMarker
	var prev_node : LocationMarker
	
	for c in get_children():
		if c is LocationMarker:
			current_node = c
			if head == null:
				head = current_node
				prev_node = current_node
				continue
			
			prev_node.next = current_node
			current_node.previous = prev_node
			prev_node = current_node
	tail = current_node
	pass


func move_to_next_location( location : LocationMarker ) -> void:
	var next : LocationMarker = location.next
	
	if next == null:
		return
	
	var t : Tween = create_tween()
	t.set_process_mode( Tween.TWEEN_PROCESS_PHYSICS )
	t.set_ease(Tween.EASE_IN_OUT)
	t.set_trans(Tween.TRANS_QUAD)
	
	var starting_pos : Vector2 = location.global_position
	var distance : float = starting_pos.distance_to( next.global_position )
	var duration : float = distance / move_speed
	
	while next:
		
		t.tween_property( platform, "global_position", next.global_position, duration )
		t.tween_interval( position_duration )
		
		starting_pos = next.global_position
		
		next = next.next
		
		if next:
			distance = starting_pos.distance_to( next.global_position )
			duration = distance / move_speed
	
	await t.finished
	
	move_to_previous_location( tail )
	pass


func move_to_previous_location( location : LocationMarker ) -> void:
	var previous : LocationMarker = location.previous
	
	var t : Tween = create_tween()
	t.set_process_mode( Tween.TWEEN_PROCESS_PHYSICS )
	t.set_ease(Tween.EASE_IN_OUT)
	t.set_trans(Tween.TRANS_QUAD)
	
	var starting_pos : Vector2 = location.global_position
	var distance : float = starting_pos.distance_to( previous.global_position )
	var duration : float = distance / move_speed
	
	while previous:
		
		t.tween_property( platform, "global_position", previous.global_position, duration )
		t.tween_interval( position_duration )
		
		starting_pos = previous.global_position
		
		previous = previous.previous
		
		if previous:
			distance = starting_pos.distance_to( previous.global_position )
			duration = distance / move_speed
	
	await  t.finished
	
	move_to_next_location( head )
	pass


func add_location() -> void:
	var location : LocationMarker = LocationMarker.new()
	
	location.texture = MOVING_PLATFORM
	location.color = location_color
	location.name = "Location"
	
	add_child( location, true )
	location.owner = get_tree().edited_scene_root
	
	pass
