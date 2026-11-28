extends RefCounted
## L'apparence des pêcheurs, composée de pièces : peau, cheveux, chapeau,
## veste, pantalon et accessoire. Les habitués ont une tenue fixe.
##
## Un pêcheur mesure 6 x 9 pixels (un enfant 6 x 7). Tout est dessiné pixel
## par pixel : pas besoin d'images, et on peut combiner les pièces à volonté.

const SKINS := [Color(0.95, 0.82, 0.70), Color(0.88, 0.71, 0.55), Color(0.75, 0.54, 0.37),
	Color(0.55, 0.35, 0.23), Color(0.37, 0.23, 0.15)]
const HAIRS := [Color(0.16, 0.12, 0.09), Color(0.42, 0.29, 0.17), Color(0.79, 0.63, 0.31),
	Color(0.60, 0.60, 0.60), Color(0.91, 0.91, 0.91), Color(0.63, 0.25, 0.16)]
const HATS := ["none", "cap", "bob", "bonnet"]
const HAT_COLORS := [Color(0.79, 0.29, 0.23), Color(0.23, 0.31, 0.48), Color(0.88, 0.76, 0.29),
	Color(0.31, 0.48, 0.23), Color(0.91, 0.88, 0.82)]
const JACKETS := ["plain", "plain", "vest", "raincoat"]
const JACKET_COLORS := [Color(0.25, 0.44, 0.71), Color(0.42, 0.60, 0.23), Color(0.71, 0.40, 0.25),
	Color(0.54, 0.35, 0.69), Color(0.35, 0.35, 0.37)]
const PANTS := [Color(0.23, 0.23, 0.35), Color(0.29, 0.23, 0.16), Color(0.16, 0.29, 0.23),
	Color(0.35, 0.35, 0.38)]
const VEST := Color(0.48, 0.48, 0.30)
const RAINCOAT := Color(0.91, 0.78, 0.20)

## Technique de pêche -> accessoires possibles. Elle change aussi les lignes :
## le carpiste pose deux cannes, le pêcheur au leurre lance et ramène.
const TECHNIQUES := {
	"coup": ["none", "bucket", "chair"],
	"feeder": ["cooler", "bucket", "chair"],
	"carpe": ["umbrella", "chair"],
	"leurre": ["none", "none"],
}


static func random_look() -> Dictionary:
	var tech: String = TECHNIQUES.keys().pick_random()
	var look := {
		"skin": SKINS.pick_random(),
		"hair": HAIRS.pick_random(),
		"hat": HATS.pick_random(),
		"hat_color": HAT_COLORS.pick_random(),
		"jacket": JACKETS.pick_random(),
		"jacket_color": JACKET_COLORS.pick_random(),
		"pants": PANTS.pick_random(),
		"technique": tech,
		"accessory": TECHNIQUES[tech].pick_random(),
		"kid": false,
	}
	if look.jacket == "raincoat" and randf() < 0.5:
		look.hat = "bob"                      # le ciré va bien avec un chapeau de pluie
		look.hat_color = RAINCOAT
	if tech == "leurre" and randf() < 0.6:
		look.jacket = "vest"                  # gilet à poches pour les leurres
	return look


## Les habitués : toujours la même tenue, pour qu'on les reconnaisse.
static func regulars() -> Dictionary:
	return {
		"papi": {"name": TranslationServer.translate("Grandpa Marcel"), "role": TranslationServer.translate("the early-bird grandpa"),
			"look": {"skin": SKINS[0], "hair": HAIRS[4], "hat": "bob", "hat_color": Color(0.85, 0.80, 0.62),
				"jacket": "vest", "jacket_color": Color(0.85, 0.85, 0.80), "pants": PANTS[1],
				"technique": "coup", "accessory": "chair", "kid": false}},
		"carpiste": {"name": "Kévin", "role": TranslationServer.translate("the carp angler"),
			"look": {"skin": SKINS[1], "hair": HAIRS[0], "hat": "cap", "hat_color": Color(0.30, 0.36, 0.20),
				"jacket": "plain", "jacket_color": Color(0.24, 0.32, 0.18), "pants": Color(0.30, 0.36, 0.20),
				"technique": "carpe", "accessory": "umbrella", "kid": false}},
		"braconnier": {"name": TranslationServer.translate("The poacher"), "role": TranslationServer.translate("fishing without a license"),
			"look": {"skin": SKINS[2], "hair": HAIRS[0], "hat": "bonnet", "hat_color": Color(0.12, 0.12, 0.14),
				"jacket": "plain", "jacket_color": Color(0.18, 0.18, 0.20), "pants": Color(0.15, 0.15, 0.17),
				"technique": "coup", "accessory": "bucket", "kid": false}},
		"competitrice": {"name": "Sophie", "role": TranslationServer.translate("the competitor"),
			"look": {"skin": SKINS[3], "hair": HAIRS[1], "hat": "cap", "hat_color": Color(0.95, 0.95, 0.95),
				"jacket": "plain", "jacket_color": Color(0.85, 0.20, 0.30), "pants": PANTS[0],
				"technique": "feeder", "accessory": "cooler", "kid": false}},
		"enfant": {"name": "Léo", "role": TranslationServer.translate("the young apprentice"),
			"look": {"skin": SKINS[0], "hair": HAIRS[2], "hat": "cap", "hat_color": Color(0.20, 0.55, 0.85),
				"jacket": "plain", "jacket_color": Color(0.95, 0.55, 0.15), "pants": PANTS[0],
				"technique": "coup", "accessory": "none", "kid": true}},
	}


static func _px(ci: CanvasItem, o: Vector2, x: int, y: int, w: int, h: int, col: Color) -> void:
	ci.draw_rect(Rect2(o + Vector2(x, y), Vector2(w, h)), col)


## Dessine le pêcheur, `o` étant le coin haut-gauche de son sprite.
static func draw_person(ci: CanvasItem, look: Dictionary, o: Vector2) -> void:
	var kid: bool = look.kid
	var body_h := 2 if kid else 4
	var skin: Color = look.skin
	var jacket: Color = look.jacket_color
	if look.jacket == "raincoat":
		jacket = RAINCOAT
	var legs_y := 3 + body_h
	# ombre
	_px(ci, o, 1, legs_y + 1, 4, 1, Color(0.08, 0.16, 0.08, 0.35))
	# jambes
	_px(ci, o, 2, legs_y, 1, 1, look.pants)
	_px(ci, o, 3, legs_y, 1, 1, look.pants)
	# corps
	match look.jacket:
		"vest":
			_px(ci, o, 1, 3, 4, body_h, VEST)
			_px(ci, o, 2, 3, 2, 1, jacket)             # le t-shirt dépasse au col
			if not kid:
				_px(ci, o, 1, 5, 1, 1, VEST.darkened(0.3))   # poches
				_px(ci, o, 4, 5, 1, 1, VEST.darkened(0.3))
		"raincoat":
			_px(ci, o, 1, 3, 4, body_h, RAINCOAT)
			_px(ci, o, 1, 3 + body_h - 1, 4, 1, RAINCOAT.darkened(0.2))
		_:
			_px(ci, o, 1, 3, 4, body_h, jacket)
			_px(ci, o, 1, 3 + body_h - 1, 4, 1, jacket.darkened(0.2))
	# bras (manches de la veste, mains en couleur de peau)
	var sleeve: Color = VEST if look.jacket == "vest" else jacket
	_px(ci, o, 0, 3, 1, 1, sleeve)
	_px(ci, o, 5, 3, 1, 1, sleeve)
	_px(ci, o, 0, 4, 1, 1, skin)
	_px(ci, o, 5, 4, 1, 1, skin)
	# tête
	_px(ci, o, 2, 2, 2, 1, skin)
	var hc: Color = look.hat_color
	match look.hat:
		"cap":
			_px(ci, o, 1, 2, 1, 1, look.hair)
			_px(ci, o, 4, 2, 1, 1, look.hair)
			_px(ci, o, 1, 0, 4, 2, hc)
			_px(ci, o, 5, 1, 1, 1, hc.darkened(0.25))   # visière
		"bob":
			_px(ci, o, 1, 2, 1, 1, look.hair)
			_px(ci, o, 4, 2, 1, 1, look.hair)
			_px(ci, o, 1, 0, 4, 1, hc)
			_px(ci, o, 0, 1, 6, 1, hc.darkened(0.15))
		"bonnet":
			_px(ci, o, 1, 0, 4, 2, hc)
			_px(ci, o, 1, 2, 1, 1, hc)
			_px(ci, o, 4, 2, 1, 1, hc)
			_px(ci, o, 2, -1, 2, 1, hc.lightened(0.3))  # pompon
		_:
			_px(ci, o, 2, 0, 2, 1, look.hair)
			_px(ci, o, 1, 1, 4, 1, look.hair)
			_px(ci, o, 1, 2, 1, 1, look.hair)
			_px(ci, o, 4, 2, 1, 1, look.hair)


## Accessoire posé derrière le pêcheur (parapluie, chaise) : à dessiner avant lui.
## `back` pointe vers la berge, `side` sur le côté.
static func draw_accessory_behind(ci: CanvasItem, look: Dictionary, base: Vector2, back: Vector2, side: Vector2) -> void:
	match look.accessory:
		"umbrella":
			# Grand parapluie vert du carpiste, ouvert derrière lui
			var c := base + back * 5.0
			ci.draw_circle(c, 6.5, Color(0.16, 0.30, 0.16))
			ci.draw_circle(c - Vector2(1, 1), 5.0, Color(0.22, 0.40, 0.20))
			ci.draw_rect(Rect2(c.floor(), Vector2(1, 1)), Color(0.12, 0.2, 0.12))
		"chair":
			var c2 := (base + back * 1.5 - Vector2(3, 1)).floor()
			ci.draw_rect(Rect2(c2, Vector2(6, 4)), Color(0.20, 0.38, 0.25))
			ci.draw_rect(Rect2(c2 + Vector2(0, 3), Vector2(6, 1)), Color(0.35, 0.35, 0.35))


## Accessoire posé à côté du pêcheur (glacière, seau) : à dessiner après lui.
static func draw_accessory_side(ci: CanvasItem, look: Dictionary, base: Vector2, back: Vector2, side: Vector2) -> void:
	var c := (base + side * 5.0 + back * 2.0).floor()
	match look.accessory:
		"cooler":
			ci.draw_rect(Rect2(c - Vector2(2, 1), Vector2(4, 3)), Color(0.92, 0.92, 0.92))
			ci.draw_rect(Rect2(c - Vector2(2, 1), Vector2(4, 1)), Color(0.25, 0.45, 0.80))
		"bucket":
			ci.draw_rect(Rect2(c - Vector2(1, 1), Vector2(3, 3)), Color(0.55, 0.60, 0.65))
			ci.draw_rect(Rect2(c - Vector2(1, 1), Vector2(3, 1)), Color(0.35, 0.55, 0.75))
