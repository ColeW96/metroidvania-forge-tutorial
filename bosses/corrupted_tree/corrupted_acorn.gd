class_name CorruptedAcorn extends RigidBody2D

const LAND = preload("uid://bkueq2alnhrv2")
const CORRUPTED_SPORES = preload("uid://bfb06mljgr1ec")

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var damage_area: DamageArea = $DamageArea


func _ready() -> void:
	animation_player.queue( "grow" )
	animation_player.queue( "idle" )
	animation_player.queue( "destroy" )
	damage_area.damage_taken.connect( _on_damage_taken )
	body_entered.connect( _on_body_entered )
	pass


func _on_damage_taken( _attack_area : AttackArea ) -> void:
	animation_player.play( "destroy" )
	damage_area.queue_free()
	pass


func _on_body_entered( _n : Node2D ) -> void:
	Audio.play_spatial_sound( LAND, global_position )
	pass


func spawn_spores() -> void:
	var spores : Node2D = CORRUPTED_SPORES.instantiate()
	add_sibling( spores )
	spores.global_position = global_position + Vector2( 0, -28 )
	pass


func plant_seed() -> void:
	freeze = true
	rotation = 0.0
	position.y += 5.0
	pass
