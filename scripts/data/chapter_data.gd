class_name ChapterData
extends Resource

@export var id: String = ""
@export var number: int = 0
@export var title: String = ""
@export var subtitle: String = ""
@export var station_type: String = ""
@export var focus_layer_index: int = -1
@export var default_explode: float = 0.0
@export_multiline var shloka_text: String = ""
@export var citation: String = ""
@export_multiline var narration_text: String = ""
@export_multiline var summary: String = ""
@export_multiline var animation_note: String = ""
@export var vrihi_numerator: int = 0
@export var vrihi_denominator: int = 1
@export var vrihi_grain_count: int = 0
@export var vrihi_note: String = ""
@export var disease_labels: PackedStringArray = PackedStringArray()
@export var disease_texture_paths: PackedStringArray = PackedStringArray()
@export var shloka_audio_path: String = ""
@export var narration_audio_path: String = ""
@export var cue_texts: Dictionary = {}


func has_shloka() -> bool:
	return not shloka_text.strip_edges().is_empty()


func has_diseases() -> bool:
	return not disease_texture_paths.is_empty()


func get_disease_count() -> int:
	return mini(disease_labels.size(), disease_texture_paths.size())


func get_cue_text(event_id: String) -> String:
	return str(cue_texts.get(event_id, ""))


func to_catalog_entry() -> Dictionary:
	return {
		"id": id,
		"number": number,
		"title": title,
		"subtitle": subtitle,
		"summary": summary,
		"station_type": station_type,
		"focus_layer_index": focus_layer_index,
		"scene_path": "res://scenes/main.tscn",
		"resource_path": resource_path,
		"available": true,
	}
