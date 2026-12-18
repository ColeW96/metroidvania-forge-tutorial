class_name PlayerStateTakeDamage extends PlayerState

const HURT = preload("uid://d0eldpjdmfac8")

@export var move_speed : float = 100.0
@export var invulnerable_duration : float = 0.5
@export var effect_delay : float = 0.05

var time : float = 0.0
var dir : float = 1.0
var effect_time : float = 0.0

@onready var damage_area: DamageArea = %DamageArea


# What happens when this is initialized?
func init() -> void:
	damage_area.damage_taken.connect( _on_damage_taken )
	pass


# What happens when we enter this state?
func enter() -> void:
	damage_area.make_invulnerable( invulnerable_duration )
	Audio.play_spatial_sound(HURT, player.global_position, false, true, 0.45)
	VisualEffects.camera_shake(3.0)
	
	effect_time = 0.0
	
	if player.previous_state == ball:
		time = 0.3
		flash_ball()
		return
	
	player.animation_player.play( "take_damage" )
	time = player.animation_player.current_animation_length
	pass


# What happens when we exit this state?
func exit() -> void:
	pass


# What happens with input?
func handle_input( _event : InputEvent ) -> PlayerState:
	return null


# What happens each process tick in this state?
func process( delta: float ) -> PlayerState:
	time -= delta
	if time <= 0:
		if player.hp <= 0:
			return death
		elif player.previous_state == ball:
			return ball
		else:
			return idle
		
	effect_time -= delta
	if effect_time < 0:
		effect_time = effect_delay
		player.sprite.ghost( Color(0.843, 0.306, 0.078), Color(0.843, 0.306, 0.078, 0.0) )
	return null


# What happens each physics process tick in this state?
func physics_process( _delta: float ) -> PlayerState:
	player.velocity.x = move_speed * dir
	return null


func _on_damage_taken( attack_area : AttackArea ) -> void:
	if player.current_state == death:
		return
	player.change_state( self )
	if attack_area.get_parent().name == "RespawnTrigger":
		dir = 0
		return
	if attack_area.global_position.x < player.global_position.x:
		dir = 1.0
	else:
		dir = -1.0
	pass


func flash_ball() -> void:
	var tween : Tween = create_tween()
	
	for i in range( 0, 3 ):
		tween.tween_property( player, "modulate", Color(0.843, 0.306, 0.078), 0.05 )
		tween.tween_property( player, "modulate", Color.WHITE, 0.05 )
	pass
