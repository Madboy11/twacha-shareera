class_name SubtitleBar3D
extends Node3D

const BAR_WIDTH: float = 1.92
const BAR_HEIGHT: float = 0.245

var _speaker_lbl: Label3D = null
var _text_lbl: Label3D = null
var _ui_font_bold: FontVariation = null
var _speaker_mat: StandardMaterial3D = null


func _ready() -> void:
	_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_build()
	visible = false


func _build() -> void:
	var back := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(BAR_WIDTH, BAR_HEIGHT, 0.018)
	back.mesh = bb
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.014, 0.036, 0.088, 1.0)
	bm.render_priority = 1
	back.material_override = bm
	back.position = Vector3(0.0, 0.0, -0.012)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)

	var rim := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(BAR_WIDTH + 0.02, 0.012, 0.022)
	rim.mesh = rb
	_speaker_mat = StandardMaterial3D.new()
	_speaker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_speaker_mat.albedo_color = Color(0.32, 0.90, 1.0, 1.0)
	_speaker_mat.render_priority = 2
	rim.material_override = _speaker_mat
	rim.position = Vector3(0.0, BAR_HEIGHT * 0.5 + 0.004, -0.004)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)

	_speaker_lbl = Label3D.new()
	_speaker_lbl.font = _ui_font_bold
	_speaker_lbl.font_size = 76
	_speaker_lbl.pixel_size = 0.00044
	_speaker_lbl.outline_size = 0
	_speaker_lbl.shaded = false
	_speaker_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_speaker_lbl.modulate = Color(0.36, 0.92, 1.0, 1.0)
	_speaker_lbl.render_priority = 4
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker_lbl.position = Vector3(0.0, 0.072, 0.008)
	add_child(_speaker_lbl)

	_text_lbl = Label3D.new()
	_text_lbl.font = _ui_font_bold
	_text_lbl.font_size = 84
	_text_lbl.pixel_size = 0.00046
	_text_lbl.outline_size = 0
	_text_lbl.shaded = false
	_text_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_text_lbl.modulate = Color(0.96, 0.98, 1.0, 1.0)
	_text_lbl.render_priority = 4
	_text_lbl.line_spacing = 10.0
	_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.width = (BAR_WIDTH - 0.14) / _text_lbl.pixel_size
	_text_lbl.position = Vector3(0.0, -0.022, 0.008)
	add_child(_text_lbl)


func set_subtitle(speaker: String, text: String) -> void:
	var clean_text: String = text.strip_edges()
	if clean_text.is_empty():
		visible = false
		return
	if _speaker_lbl == null:
		return
	var first_line: String = clean_text.replace("\n", " ")
	if first_line.length() > 140:
		first_line = first_line.substr(0, 137) + "..."
	var clean_speaker: String = speaker.strip_edges().to_upper()
	_speaker_lbl.text = clean_speaker if not clean_speaker.is_empty() else "GUIDE"
	if clean_speaker == "SHLOKA":
		_text_lbl.text = "Reciting Sanskrit shloka — read the illuminated panel above."
	else:
		_text_lbl.text = first_line
	var accent: Color = Color(0.98, 0.80, 0.34, 1.0) if clean_speaker == "SHLOKA" else Color(0.32, 0.90, 1.0, 1.0)
	_speaker_lbl.modulate = accent
	_speaker_mat.albedo_color = accent
	visible = true
