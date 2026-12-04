@tool
class_name LocationMarker extends Marker2D

var previous : LocationMarker = null
var next : LocationMarker = null

@export_storage var texture : Texture2D = null :
	set( value ):
		texture = value
		queue_redraw()
	

@export_storage var color : Color = Color(1.0, 1.0, 1.0, 0.3) :
	set( value ):
		color = value
		queue_redraw()

func _ready() -> void:
	color.a = 0.3
	pass

func _draw() -> void:
	if Engine.is_editor_hint() and texture:
		draw_texture( texture, -texture.get_size() / 2.0, color )
	pass
