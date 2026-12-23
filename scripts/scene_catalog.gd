class_name SceneCatalog
extends RefCounted

const SCENES: Array[Dictionary] = [
	{
		"id": "welcome",
		"number": 1,
		"title": "Welcome",
		"subtitle": "Twacha Sharir Hub",
		"summary": "Overview of the floating human anatomy chamber. Walk closer to bring the body down to study scale and point at any chapter label to explore.",
		"scene_path": "res://scenes/main.tscn",
	},
	{
		"id": "intro_twacha",
		"number": 2,
		"title": "Introduction to Twacha",
		"subtitle": "Concept of Skin in Ayurveda",
		"summary": "Introduces Twacha as the outermost protective and sensory envelope, its origin in fetal development, and its relationship with Bhrajaka Pitta.",
		"scene_path": "",
	},
	{
		"id": "seven_layers",
		"number": 3,
		"title": "Seven Layers",
		"subtitle": "Sapta Twacha Overview",
		"summary": "Compares the seven classical Ayurvedic skin layers from superficial to deep alongside modern epidermal, dermal, and subcutaneous anatomy.",
		"scene_path": "",
	},
	{
		"id": "vrihi_pramana",
		"number": 4,
		"title": "Vrihi Pramana",
		"subtitle": "Classical Thickness Scale",
		"summary": "Explains Acharya Sushruta's relative thickness unit based on a barley grain (Vrihi) used to measure each skin layer.",
		"scene_path": "",
	},
	{
		"id": "avabhasini",
		"number": 5,
		"title": "Avabhasini",
		"subtitle": "Layer 1 • 1/18 Vrihi",
		"summary": "The outermost reflective layer governing complexion, luster, and surface glow; site of Sidhma and Padmakantaka.",
		"scene_path": "",
	},
	{
		"id": "lohita",
		"number": 6,
		"title": "Lohita",
		"subtitle": "Layer 2 • 1/16 Vrihi",
		"summary": "Second superficial layer associated with subtle vascular hue and pigment; site of Tilakalaka, Nyaccha, and Vyanga.",
		"scene_path": "",
	},
	{
		"id": "shweta",
		"number": 7,
		"title": "Shweta",
		"subtitle": "Layer 3 • 1/12 Vrihi",
		"summary": "Third layer providing pale structural translucency and barrier support; site of Charmadala, Ajagallika, and Mashaka.",
		"scene_path": "",
	},
	{
		"id": "tamra",
		"number": 8,
		"title": "Tamra",
		"subtitle": "Layer 4 • 1/8 Vrihi",
		"summary": "Fourth copper-toned layer involved in immune reactivity and pigment distribution; site of Kilasa and Kushtha.",
		"scene_path": "",
	},
	{
		"id": "vedini",
		"number": 9,
		"title": "Vedini",
		"subtitle": "Layer 5 • 1/5 Vrihi",
		"summary": "Fifth sensory layer carrying touch, pain, and thermal perception; site of Kushtha and Visarpa.",
		"scene_path": "",
	},
	{
		"id": "rohini",
		"number": 10,
		"title": "Rohini",
		"subtitle": "Layer 6 • 1 Vrihi",
		"summary": "Sixth regenerative layer responsible for healing and tissue repair; site of Granthi, Apachi, Arbuda, and Shlipada.",
		"scene_path": "",
	},
	{
		"id": "mamsadhara",
		"number": 11,
		"title": "Mamsadhara",
		"subtitle": "Layer 7 • 2 Vrihi",
		"summary": "Deepest supporting layer anchoring the integument to underlying muscle; site of Bhagandara, Vidradhi, and Arsha.",
		"scene_path": "",
	},
	{
		"id": "summary",
		"number": 12,
		"title": "Summary",
		"subtitle": "Review & Quick Reference",
		"summary": "Recap of all seven Twacha layers, their thicknesses, clinical associations, and key anatomical takeaways.",
		"scene_path": "",
	},
]


static func get_count() -> int:
	return SCENES.size()


static func get_scene(index: int) -> Dictionary:
	if index < 0 or index >= SCENES.size():
		return {}
	return SCENES[index]


static func is_available(entry: Dictionary) -> bool:
	var path: String = str(entry.get("scene_path", ""))
	return not path.is_empty() and ResourceLoader.exists(path)
