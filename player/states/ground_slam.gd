class_name PlayerStateGroundSlam extends PlayerState

const DASH_AUDIO = preload("uid://dh6vli53gmirk")
const BOOM_AUDIO = preload("uid://cf85is3e4o3kb")
const BREAK_WOOD_AUDIO = preload("uid://cpqpq5d0arguu")
const HIT_WOOD_LARGE = preload("uid://dm5k2wmv5w6sh")
const HIT_WOOD_MEDIUM = preload("uid://gjrpwjdumgxp")
const HIT_WOOD_SMALL = preload("uid://dhrfnkg8xl0lk")
const SLAM_WAVE = preload("uid://odubh3tb41ag")


@export var velocity : float = 400.0
@export var effect_delay : float = 0.075
var effect_timer : float = 0.0

var do_hit_vfx : bool = true

@onready var damage_area: DamageArea = %DamageArea
@onready var ground_slam_shapecast: ShapeCast2D = %GroundSlamShapecast
@onready var ground_slam_attack_area: AttackArea = %GroundSlamAttackArea

# What happens when this is initialized?
func init() -> void:
	pass


# What happens when we enter this state?
func enter() -> void:
	player.jump_count = 0
	do_hit_vfx = true
	player.animation_player.play("ground_slam")
	player.sprite.tween_color(0.5, Color(1.4, .387, 0, 1))
	Audio.play_spatial_sound(DASH_AUDIO, player.global_position, false, true, 0.75)
	damage_area.start_invulnerable()
	ground_slam_attack_area.set_active()
	ground_slam_attack_area.damage_done.connect( _on_damage_done )
	pass


# What happens when we exit this state?
func exit() -> void:
	VisualEffects.camera_shake( 5.0 )
	if do_hit_vfx:
		VisualEffects.land_dust( player.global_position )
		VisualEffects.hit_dust( player.global_position )
	Audio.play_spatial_sound( BOOM_AUDIO, player.global_position, false, true, 1 )
	damage_area.end_invulnerable( 0.5 )
	ground_slam_attack_area.set_active( false )
	ground_slam_attack_area.damage_done.disconnect( _on_damage_done )
	if player.upgrades["wave_emitter_01"]:
		emit_waves()
	pass


# What happens with input?
func handle_input( _event : InputEvent ) -> PlayerState:
	return null


# What happens each process tick in this state?
func process( delta: float ) -> PlayerState:
	check_collisions( delta )
	effect_timer -= delta
	if effect_timer < 0:
		effect_timer = effect_delay
		player.sprite.ghost( Color(1.4, .387, 0, 1) )
	return null


# What happens each physics process tick in this state?
func physics_process( _delta: float ) -> PlayerState:
	player.velocity = Vector2(0, velocity)
	if player.is_on_floor():
		if not check_collisions(_delta):
			return idle
	return next_state


func check_collisions( delta : float ) -> bool:
	ground_slam_shapecast.target_position.y = velocity * delta
	ground_slam_shapecast.force_shapecast_update()
	if ground_slam_shapecast.is_colliding():
		for i in ground_slam_shapecast.get_collision_count():
			var c = ground_slam_shapecast.get_collider( i )
			var pos : Vector2 = ground_slam_shapecast.get_collision_point( i )
			
			VisualEffects.hit_dust( pos )
			VisualEffects.camera_shake( 10 )
			
			if c.get_parent() is Breakable:
				var b : Breakable = c.get_parent()
				if b.get_parent() is AbilityPickup:
					b.destroyed.emit()
				else:
					b.queue_free()
					Audio.play_spatial_sound(b.destroy_audio, pos, false, true, 0.75)
					for p in b.destroy_particles:
						VisualEffects.hit_particles( pos, Vector2.DOWN, p )
			else:
				if c is SlamBreakable:
					c.save_persistence()
				c.queue_free()
				VisualEffects.hit_particles( pos, Vector2.DOWN, HIT_WOOD_LARGE )
				VisualEffects.hit_particles( pos, Vector2.DOWN, HIT_WOOD_MEDIUM )
				VisualEffects.hit_particles( pos, Vector2.UP, HIT_WOOD_SMALL )
				Audio.play_spatial_sound( BREAK_WOOD_AUDIO, pos, false, true, 0.75 )
		return true
	return false


func emit_waves() -> void:
	var level : int = 1
	if player.upgrades["wave_emitter_03"]:
		level = 3
	elif player.upgrades["wave_emitter_02"]:
		level = 2
	
	var wave1 : SlamWave = SLAM_WAVE.instantiate()
	wave1.level = level
	player.add_sibling(wave1)
	wave1.global_position = player.global_position
	wave1.ray_cast.force_raycast_update()
	
	var wave2 : SlamWave = SLAM_WAVE.instantiate()
	wave2.level = level
	wave2.facing_left = true
	player.add_sibling(wave2)
	wave2.global_position = player.global_position
	wave2.ray_cast.force_raycast_update()
	pass


func _on_damage_done( _dir : Vector2 ) -> void:
	do_hit_vfx = false
	player.change_state.call_deferred( jump )
	pass
