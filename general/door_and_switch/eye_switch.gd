class_name EyeSwitch extends Node2D

signal activated
signal deactivated

@export var give_timer : bool = false
@export_range(
	1.7, 10.0, .1,
	"or_greater",
	"hide_control",
	"suffix:s"
	) var timer : float = 1.7

@export_category( "Connected Nodes" )
@export var door : Door
@export var cancel_area : Area2D

var is_open : bool = false
var player_passed_area : bool = false

@onready var damage_area: DamageArea = $DamageArea
@onready var sprite_2d: Sprite2D = %Sprite2D
@onready var animation_player: AnimationPlayer = %AnimationPlayer


func _ready() -> void:
	if SaveManager.persistent_data.get_or_add( unique_name(), "closed" ) == "open":
		set_open()
		animation_player.play("closed")
		if cancel_area:
			cancel_area.queue_free()
	else:
		damage_area.damage_taken.connect( _on_damage_taken )
		animation_player.play("opened")


func set_open() -> void:
	animation_player.play("closing")
	is_open = true
	if give_timer:
		damage_area.process_mode = Node.PROCESS_MODE_DISABLED
		await get_tree().create_timer( timer ).timeout
		if player_passed_area == false:
			is_open = false
			deactivated.emit()
			await door.animation_player.animation_finished
			if damage_area:
				damage_area.process_mode = Node.PROCESS_MODE_INHERIT
				animation_player.play_backwards("closing")
	else:
		damage_area.queue_free()
	pass


func unique_name() -> String:
	var u_name : String = ResourceUID.path_to_uid( owner.scene_file_path )
	u_name += "/" + get_parent().name + "/" + name
	return u_name


func _on_damage_taken( _a : AttackArea ) -> void:
	if cancel_area:
		if not cancel_area.body_entered.is_connected( _on_player_entered_cancel_area ):
			cancel_area.body_entered.connect( _on_player_entered_cancel_area )
	if not give_timer:
		SaveManager.persistent_data[ unique_name() ] = "open"
	activated.emit()
	set_open()
	pass


func _on_player_entered_cancel_area( _n : Node2D ) -> void:
	print("Player entered")
	if door.animation_player.current_animation == "open":
		var current_frame : float = door.animation_player.current_animation_position
		door.animation_player.play("open")
		door.animation_player.seek( current_frame )
		animation_player.play("closed")
	cancel_area.set_deferred( "monitoring", false )
	player_passed_area = true
	cancel_area.body_entered.disconnect( _on_player_entered_cancel_area )
	damage_area.queue_free()
	pass
