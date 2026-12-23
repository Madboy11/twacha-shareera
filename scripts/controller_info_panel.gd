class_name ControllerInfoPanel
extends Node3D

@export var open_by_default: bool = true

@onready var status_label: Label3D = $StatusLabel
@onready var title_label: Label3D = $TitleLabel
@onready var subtitle_label: Label3D = $SubtitleLabel
@onready var summary_label: Label3D = $SummaryLabel
@onready var footer_label: Label3D = $FooterLabel
@onready var top_bar: MeshInstance3D = $TopBar
@onready var bottom_bar: MeshInstance3D = $BottomBar

var is_open: bool = true
var _tween: Tween = null
var _mat_bar_active: StandardMaterial3D = null
var _mat_bar_preview: StandardMaterial3D = null


func _ready() -> void:
	_mat_bar_active = _make_bar_mat(Color(0.28, 0.88, 1.0, 1.0))
	_mat_bar_preview = _make_bar_mat(Color(1.0, 0.78, 0.28, 1.0))
	is_open = open_by_default
	visible = is_open
	scale = Vector3.ONE if is_open else Vector3.ONE * 0.01


func _make_bar_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


func set_scene_info(entry: Dictionary, is_active_scene: bool) -> void:
	if entry.is_empty():
		return
	var num: int = int(entry.get("number", 0))
	var title: String = str(entry.get("title", "Unknown"))
	var subtitle: String = str(entry.get("subtitle", ""))
	var summary: String = str(entry.get("summary", ""))

	if status_label != null:
		status_label.text = "ACTIVE SCENE" if is_active_scene else "COMING SOON • PREVIEW"
		status_label.modulate = Color(0.32, 0.90, 1.0, 1.0) if is_active_scene else Color(1.0, 0.80, 0.34, 1.0)
	if title_label != null:
		title_label.text = "%02d · %s" % [num, title]
	if subtitle_label != null:
		subtitle_label.text = subtitle
	if summary_label != null:
		summary_label.text = summary
	if top_bar != null:
		top_bar.material_override = _mat_bar_active if is_active_scene else _mat_bar_preview
	if bottom_bar != null:
		bottom_bar.material_override = _mat_bar_active if is_active_scene else _mat_bar_preview


func toggle_open() -> bool:
	set_open(not is_open)
	return is_open


func set_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE)
	_tween.set_ease(Tween.EASE_OUT if is_open else Tween.EASE_IN)
	if is_open:
		visible = true
		scale = Vector3.ONE * 0.05
		_tween.tween_property(self, "scale", Vector3.ONE, 0.16)
	else:
		_tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.14)
		_tween.tween_callback(func() -> void:
			if not is_open:
				visible = false
		)
