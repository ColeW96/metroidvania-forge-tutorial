class_name Player extends CharacterBody2D

const DEBUG_JUMP_INDICATOR = preload("uid://bqucnd6ugb7r")
const BULLET = preload("uid://bdoia83dmojob")
const SHOOT_AUDIO = preload("uid://deuo267x6vikh")


#region /// signals
signal damage_taken
#endregion

#region /// on ready variables
@onready var sprite: PlayerSprite = $Sprite2D
@onready var collision_stand: CollisionShape2D = $CollisionStand
@onready var collision_crouch: CollisionShape2D = $CollisionCrouch
@onready var da_stand: CollisionShape2D = %DAStand
@onready var da_crouch: CollisionShape2D = %DACrouch
@onready var one_way_platform_shapecast: ShapeCast2D = $OneWayPlatformShapecast
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var bullet_spawn: Node2D = $BulletSpawn
@onready var attack_area = %AttackArea
@onready var attack_sprite = %AttackSprite2D
@onready var crouch_attack_sprite: Sprite2D = %CrouchAttackSprite
@onready var damage_area: DamageArea = %DamageArea
@onready var top_check: RayCast2D = %TopCheck
@onready var wall_check: RayCast2D = %WallCheck
@onready var ledge_floor_check: RayCast2D = %LedgeFloorCheck
@onready var ledge_grab_point: Marker2D = %LedgeGrabPoint
@onready var edge_sensor: RayCast2D = %EdgeSensor
@onready var message_label: Label = %MessageLabel
@onready var message_label_player: AnimationPlayer = %MessageLabelPlayer
#endregion


#region /// export variables
@export var move_speed : float = 150.0
@export var max_fall_velocity : float = 600.0
#endregion


#region /// State Machine Variables
var states : Array[ PlayerState ]
var current_state : PlayerState :
	get : return states.front()
var previous_state : PlayerState :
	get : return states[ 1 ]
var requested_state : PlayerState = null
#endregion


#region /// player stats
var hp : float = 20 :
	set( value ):
		hp = clampf( value, 0, max_hp )
		Messages.player_health_changed.emit( hp, max_hp )
var max_hp : float = 20 : 
	set( value ):
		max_hp = value
		Messages.player_health_changed.emit( hp, max_hp )
var attack_damage : float = 1.0 :
	set(value):
		attack_damage = value
var skill_tokens : int = 0
var dash : bool = false
var dash_count : int = 0
var double_jump : bool = false
var jump_count : int = 0
var ground_slam : bool = false
var morph_roll : bool = false
var ledge_grab : bool = false
#endregion

#region /// ability upgrades
var upgrades : Dictionary = {
	"morph_ascend" : false,
	"bombs" : false,
	"wave_emitter_01" : false,
	"wave_emitter_02" : false,
	"wave_emitter_03" : false
}
#endregion


#region /// standard variables
var direction : Vector2 = Vector2.ZERO
var _cardinal_direction : Vector2 = Vector2.RIGHT
var gravity : float = 980.0
var gravity_multiplier : float = 1.0
var recoil : Vector2 = Vector2.ZERO
var bullet_spawn_pos : Vector2
var ledge_check_pos : Vector2
var ledge_grab_pos : Vector2
var aiming_up : bool = false
var grabbing_ledge : bool = false
var last_position : Vector2
var last_floor_dir : Vector2 = Vector2.RIGHT
var edge_detected : bool = false
var edge_sensor_pos : Vector2
var previous_physics_position : Vector2
var detected_ledge_point : Vector2
@export var ledge_check_step : float = 2.0
#endregion


func _ready() -> void:
	if get_tree().get_first_node_in_group( "Player" ) != self:
		self.queue_free()
	initialize_states()
	self.call_deferred( "reparent", get_tree().root )
	bullet_spawn_pos = bullet_spawn.position
	ledge_check_pos = ledge_floor_check.position
	ledge_grab_pos = ledge_grab_point.position
	edge_sensor_pos = edge_sensor.position
	Messages.player_healed.connect( _on_player_healed )
	Messages.back_to_title_screen.connect( queue_free )
	Messages.ability_acquired.connect( _on_ability_acquired )
	Messages.powerup_collected.connect( _on_powerup_collected )
	damage_area.damage_taken.connect( _on_damage_taken )
	attack_area.damage_done.connect( _on_damage_done )
	hp = max_hp
	attack_area.damage = attack_damage
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	SceneManager.load_scene_started.connect( _on_load_scene_started )
	SceneManager.load_scene_finished.connect( _on_load_scene_finished )
	pass


func _unhandled_input( event: InputEvent ) -> void:
	if event.is_action_released("jump") and velocity.y < 0:
		velocity.y *= 0.5
	if event.is_action_pressed( "action" ):
		Messages.player_interacted.emit( self )
	elif event.is_action_pressed( "pause" ):
		get_tree().paused = true
		var pause_menu : PauseMenu = load( "res://pause_menu/pause_menu.tscn" ).instantiate()
		add_child( pause_menu )
		return
	
	# DEBUG
	if OS.is_debug_build():
		if event is InputEventKey and event.is_pressed():
			if event.keycode == KEY_MINUS:
				if Input.is_key_pressed( KEY_SHIFT ):
					max_hp -= 10
				else:
					hp -= 2
			elif event.keycode == KEY_EQUAL:
				if Input.is_key_pressed( KEY_SHIFT ):
					max_hp += 10
				else:
					hp += 2
			elif event.keycode == KEY_9:
				dash = !dash
				double_jump = !double_jump
				ground_slam = !ground_slam
				morph_roll = !morph_roll
				ledge_grab = !ledge_grab
			elif event.keycode == KEY_0:
				skill_tokens += 5
				
	# end DEBUG
	
	change_state( current_state.handle_input( event ) )
	pass


func _process( _delta: float ) -> void:
	update_direction()
	change_state( current_state.process( _delta ) )
	pass


func _physics_process( delta: float ) -> void:
	velocity.y += gravity * delta * gravity_multiplier
	velocity.y = clampf( velocity.y, -1000.0, max_fall_velocity )
	
	previous_physics_position = global_position
	
	move_and_slide()
	change_state( current_state.physics_process( delta ) )
	
	# add recoil velocity
	velocity += recoil
	
	# reduce recoil velocity
	recoil = recoil.lerp( Vector2.ZERO, 1.0 - exp( delta * -50 ) )
	
	get_last_position() # may need to move this above recoil
	pass


func initialize_states() -> void:
	states = []
	for c in $States.get_children():
		if c is PlayerState:
			states.append( c )
			c.player = self
		pass
	
	if states.size() == 0:
		return
	
	for state in states:
		state.init()
	
	change_state( current_state )
	current_state.enter()
	pass


func change_state( new_state : PlayerState ) -> void:
	if new_state == null:
		return
	elif new_state == current_state:
		return
	
	requested_state = new_state
	
	if current_state:
		current_state.exit()
	
	states.push_front( new_state )
	current_state.enter()
	
	states.resize( 3 )
	
	requested_state = null
	pass


func update_direction() -> void:
	if grabbing_ledge:
		return
	
	var prev_direction : Vector2 = direction
	
	var x_axis = Input.get_axis( "left", "right")
	var y_axis = Input.get_axis( "up", "down" )
	direction = Vector2( x_axis, y_axis )
	
	if prev_direction.x != direction.x:
			
		attack_area.flip(direction.x)
		if direction.x < 0:
			sprite.flip_h = true
			top_check.scale.x = -1
			wall_check.scale.x = -1
			ledge_floor_check.position.x = -ledge_check_pos.x
			ledge_grab_point.position.x = -ledge_grab_pos.x
			edge_sensor.position.x = -edge_sensor_pos.x
			_cardinal_direction = Vector2.LEFT
			bullet_spawn.position.x = -bullet_spawn_pos.x
			attack_sprite.flip_h = true
			crouch_attack_sprite.flip_h = true
			attack_sprite.position.x = -19
			crouch_attack_sprite.position.x = -20
		elif direction.x > 0:
			sprite.flip_h = false
			top_check.scale.x = 1
			wall_check.scale.x = 1
			_cardinal_direction = Vector2.RIGHT
			bullet_spawn.position.x = bullet_spawn_pos.x
			ledge_floor_check.position.x = ledge_check_pos.x
			ledge_grab_point.position.x = ledge_grab_pos.x
			edge_sensor.position.x = edge_sensor_pos.x
			attack_sprite.flip_h = false
			crouch_attack_sprite.flip_h = false
			attack_sprite.position.x = 19
			crouch_attack_sprite.position.x = 20
	pass


func add_debug_indicator( color : Color = Color.RED ) -> void:
	var d : Node2D = DEBUG_JUMP_INDICATOR.instantiate()
	get_tree().root.add_child( d )
	d.global_position = global_position
	d.modulate = color
	await get_tree().create_timer( 3 ).timeout
	d.queue_free()
	pass


func spawn_bullet() -> void:
	bullet_spawn.get_node("AnimatedSprite2D").play()
	var bullet : Bullet = BULLET.instantiate()
	get_tree().root.add_child( bullet )
	
	if aiming_up == true:
		var rotate_up : float = deg_to_rad( -90 )
		bullet.move_direction = Vector2.UP
		bullet.bullet_sprite.rotation = rotate_up
		bullet_spawn.get_node("AnimatedSprite2D").flip_h = false
	elif _cardinal_direction == Vector2.LEFT:
		bullet.move_direction = Vector2.LEFT
		bullet_spawn.get_node("AnimatedSprite2D").flip_h = true
	elif _cardinal_direction == Vector2.RIGHT:
		bullet_spawn.get_node("AnimatedSprite2D").flip_h = false
	
	if animation_player.current_animation == "run_shoot_up" or animation_player.current_animation == "shoot_diag":
		var degrees_rotated : float = deg_to_rad( 40 )
		if _cardinal_direction == Vector2.LEFT:
			bullet.move_direction = bullet.move_direction.rotated( degrees_rotated )
			bullet.bullet_sprite.rotation = deg_to_rad( 40 )
		elif _cardinal_direction == Vector2.RIGHT:
			bullet.move_direction = bullet.move_direction.rotated( -degrees_rotated )
			bullet.bullet_sprite.rotation = deg_to_rad( -40 )
	
	bullet.global_position = bullet_spawn.global_position
	Audio.play_spatial_sound(SHOOT_AUDIO, bullet_spawn.global_position, false, true, 0.5, 0.25)
	pass


func _on_player_healed( amount : float ) -> void:
	hp += amount
	# audio/visual
	pass


func _on_damage_taken( attacking_area : AttackArea ) -> void:
	if current_state == PlayerStateDeath:
		return
	hp -= attacking_area.damage
	damage_taken.emit()
	
	if hp <= 0:
		VisualEffects.hit_stop( 0.1, false )
	else:
		VisualEffects.hit_stop()
	pass


func _on_damage_done( dir : Vector2 ) -> void:
	recoil = dir.normalized() * Vector2( 500, 0 ) * -1
	pass


func can_dash() -> bool:
	if dash == false or dash_count > 0:
		return false
	return true


func can_morph() -> bool:
	if morph_roll == false:
		return false
	return true


func can_grab_ledge() -> bool:
	if ledge_grab == false:
		return false

	if Input.is_action_pressed("jump"):
		return false

	if is_on_floor():
		return false

	var movement : Vector2 = global_position - previous_physics_position

	# Determine how many intermediate checks are needed.
	var steps : int = maxi(
		1,
		ceili( movement.length() / ledge_check_step )
	)

	for i in range( steps + 1 ):
		var weight : float = float( i ) / float( steps )

		var check_position : Vector2 = previous_physics_position.lerp(
			global_position,
			weight
		)

		var offset : Vector2 = check_position - global_position

		# Top check must be clear.
		if not check_ledge_ray( top_check, offset ).is_empty():
			continue

		# Wall check must be colliding.
		if check_ledge_ray( wall_check, offset ).is_empty():
			continue

		# Confirm that a ledge surface exists.
		var floor_hit : Dictionary = check_ledge_ray(
			ledge_floor_check,
			offset
		)

		if floor_hit.is_empty():
			continue

		detected_ledge_point = floor_hit["position"]
		return true

	return false


func get_last_position() -> void:
	if not is_on_safe_floor():
		return
	
	edge_sensor.force_raycast_update()
	if not edge_sensor.is_colliding():
		edge_detected = true
	else:
		edge_detected = false

	last_position = global_position
	
	if velocity.x > 0:
		last_floor_dir = Vector2.RIGHT
	elif velocity.x < 0:
		last_floor_dir = Vector2.LEFT
	pass


func is_on_safe_floor() -> bool:
	if not is_on_floor():
		return false
	
	var safe_floor : bool = false
	
	for i in range( get_slide_collision_count() ):
		var collision : KinematicCollision2D = get_slide_collision( i )
		var collider = collision.get_collider()
		
		if collision.get_normal().dot( up_direction ) < cos( floor_max_angle ):
			continue
		
		if collider is Node:
			if collider.is_in_group( "UnsafeFloor" ):
				return false
			
			if collider is StaticBody2D or collider is TileMapLayer:
				safe_floor = true
	
	return safe_floor


func is_on_moving_platform() -> bool:
	
	for i in range( get_slide_collision_count() ):
		var collision : KinematicCollision2D = get_slide_collision( i )
		var collider = collision.get_collider()
		
		if collision.get_normal().dot( up_direction ) < cos( floor_max_angle ):
			continue
		
		if collider is Node and collider.is_in_group( "MovingPlatform" ):
			return true
	
	return false


func _on_ability_acquired( ability_name : String ) -> void:
	var ability_message : AbilityMessage = load("res://general/ability_message/ability_message.tscn").instantiate()
	add_child(ability_message)
	ability_message.set_ability_message_text(ability_name)
	ability_message.set_action( ability_name )
	pass


func _on_powerup_collected( message_text : String ) -> void:
	message_label.text = message_text
	if current_state is PlayerStateBall:
		message_label_player.play("powerup_message_ball")
	else:
		message_label_player.play("powerup_message_stand")
	message_label_player.seek(0)
	pass


func has_ability( ability : String ) -> bool:
	match ability:
		"ledge_grab":
			return ledge_grab
		"double_jump":
			return double_jump
		"dash":
			return dash
		"ground_slam":
			return ground_slam
		"morph_roll":
			return morph_roll
	return false

func check_ledge_ray(
	ray : RayCast2D,
	offset : Vector2
) -> Dictionary:

	var from : Vector2 = ray.global_position + offset
	var to : Vector2 = ray.to_global( ray.target_position ) + offset

	var query := PhysicsRayQueryParameters2D.create(
		from,
		to,
		ray.collision_mask,
		[get_rid()]
	)

	query.collide_with_bodies = ray.collide_with_bodies
	query.collide_with_areas = ray.collide_with_areas
	query.hit_from_inside = ray.hit_from_inside

	return get_world_2d().direct_space_state.intersect_ray( query )


func _on_load_scene_started() -> void:
	set_collision_layer_value( 5, false )
	pass


func _on_load_scene_finished() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	set_collision_layer_value( 5, true )
	pass
