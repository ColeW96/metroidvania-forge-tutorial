class_name LocationMarker extends Marker2D

var previous : LocationMarker = null
var next : LocationMarker = null

var texture : Texture2D
var color : Color

func _ready() -> void:
	color.a = 0.3
	pass

func _draw() -> void:
	if Engine.is_editor_hint():
		if texture:
			draw_texture( texture, -texture.get_size() / 2.0, color )
	pass
