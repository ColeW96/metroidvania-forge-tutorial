extends Node

const BOOM = preload("uid://cf85is3e4o3kb")
const ROOT_ATTACK = preload("uid://2lain3ck2gtg")
const CORRUPTED_ACORN = preload("uid://cae54bncxq1n1")
const CORRUPTED_SPORES = preload("uid://bfb06mljgr1ec")


@export var hp : float = 30.0
var max_hp : float

var follow_player : bool = false
var player : Player
var arm_og_position : Vector2

var root_attack_markers : Array[Marker2D]
var spore_markers : Array[Marker2D]

@onready var boss_battle_orchestrator: BossBattleOrchestrator = $".."
@onready var damage_area: DamageArea = $"../DamageArea"
@onready var exit_blocker: StaticBody2D = %ExitBlocker
@onready var anim_player: AnimationPlayer = $"../AnimationPlayer"
@onready var attack_anim_player: AnimationPlayer = $"../AttackAnimPlayer"
@onready var hand_sprite: Sprite2D = %HandSprite
@onready var arm_grab_sprite: Sprite2D = %ArmGrabSprite
@onready var arm_grab: Node2D = %ArmGrab


func _ready() -> void:
	max_hp = hp
	
	damage_area.damage_taken.connect( _on_damage_taken )
	boss_battle_orchestrator.battle_started.connect( _on_battle_started )
	anim_player.animation_finished.connect( _on_animation_finish )
	
	arm_og_position = arm_grab.global_position
	
	for c in $"../RootAttackMarkers".get_children():
		if c is Marker2D:
			root_attack_markers.append( c )
	
	for c in %SporeMarkers.get_children():
		if c is Marker2D:
			spore_markers.append( c )
	
	while not player:
		player = get_tree().get_first_node_in_group( "Player" )
		await get_tree().process_frame
	pass


func _physics_process(delta: float) -> void:
	if not follow_player or player == null:
		return
	
	var target_x : float = maxf(player.global_position.x + 123, 925)
	var weight : float = 1.0 - exp( -2.5 * delta )
	arm_grab.global_position.x = lerp( arm_grab.global_position.x, target_x, weight )
	pass


func _on_battle_started() -> void:
	anim_player.play("battle_start")
	pass


func _on_animation_finish( a : String ) -> void:
	if a == "battle_start":
		anim_player.play("idle")
		grab_attack()
		spawn_root_attack()
	elif a == "defeat":
		exit_blocker.queue_free()
		boss_battle_orchestrator.end_boss_battle()
	pass


func _on_damage_taken( a : AttackArea ) -> void:
	if a.owner is Bullet:
		return
	
	hp -= a.damage
	
	if hp <= 0: 
		damage_area.queue_free()
		attack_anim_player.call_deferred( "stop" )
		anim_player.play("defeat")
		for c in get_children():
			c.queue_free()
		pass
	else:
		spawn_acorn.call_deferred()
	
	PlayerHud.update_boss_hp( hp, max_hp )
	pass


func grab_attack() -> void:
	if hp <= 0:
		return
	
	arm_grab.position = Vector2.ZERO
	attack_anim_player.play("attack")
	await attack_anim_player.animation_finished
	await get_tree().create_timer( randf_range( 3.0, 5.0 ) ).timeout
	grab_attack()
	pass


func return_arm() -> void:
	var t : Tween = create_tween()
	t.set_ease( Tween.EASE_IN_OUT )
	t.set_trans( Tween.TRANS_EXPO )
	t.tween_property( arm_grab, "global_position", arm_og_position, 0.4 )
	pass


func set_follow_player( value : bool = true ) -> void:
	follow_player = value
	pass


func spawn_root_attack() -> void:
	if hp <= 0:
		return
	
	var root : RootAttack = ROOT_ATTACK.instantiate()
	var target_pos : Vector2 = root_attack_markers.pick_random().global_position
	add_child( root )
	root.global_position = target_pos
	
	await get_tree().create_timer( randf_range( 1.0, 1.9 ) ).timeout
	if attack_anim_player.is_playing():
		await attack_anim_player.animation_finished
	spawn_root_attack()
	pass


func spawn_acorn() -> void:
	if randf() <= 0.2:
		return
	
	var acorn : CorruptedAcorn = CORRUPTED_ACORN.instantiate()
	add_child( acorn )
	acorn.global_position = Vector2(
			randf_range( 816, 959.0 ),
			randf_range( 545, 585 )
		)
	acorn.linear_velocity = Vector2( 
			randf_range( 0, -48.0 ),
			randf_range( 0, -48.0 )
		)
	pass


func spore_attack() -> void:
	var probability : float = clampf( hp / max_hp, 0.0, 0.8 )
	for s in spore_markers:
		if randf() >= probability:
			spawn_spores( s, randf_range( 0.0, 2.0 ) )
	pass


func spawn_spores( marker : Marker2D, delay : float = 0.0 ) -> void:
	if delay > 0.0:
		await get_tree().create_timer( delay ).timeout
	
	var spore : Node2D = CORRUPTED_SPORES.instantiate()
	add_child( spore )
	spore.global_position = marker.global_position
	pass


func shake_screen( magnitude : float = 10.0 ) -> void:
	VisualEffects.camera_shake( magnitude )
	Audio.play_spatial_sound( BOOM, hand_sprite.global_position, true )
	pass
