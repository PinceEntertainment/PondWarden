extends Node2D
## La vie de l'étang, suggérée sans jamais montrer les poissons :
## des ronds dans l'eau, des bulles et, de temps en temps, une éclaboussure.
## Plus il y a de poissons, plus l'eau s'anime.

const MAX_EFFECTS := 40

var main: Node2D
var water_cells: Array = []
var effects: Array = []     # chaque effet : {kind, pos, age, life}
var spawn_acc := 0.0


func on_map_changed() -> void:
	water_cells.clear()
	for y in main.H:
		for x in main.W:
			var c := Vector2i(x, y)
			# On évite les cases du bord : les remous se voient mieux au large.
			if main.is_water(c) and main.is_water(c + Vector2i(3, 0)) and main.is_water(c - Vector2i(3, 0)) \
					and main.is_water(c + Vector2i(0, 3)) and main.is_water(c - Vector2i(0, 3)):
				water_cells.append(c)
	effects = effects.filter(func(e): return main.is_water(Vector2i((e.pos / main.TILE).floor())))


func _random_point() -> Vector2:
	var c: Vector2i = water_cells.pick_random()
	return Vector2(c * main.TILE) + Vector2(randf_range(0, main.TILE), randf_range(0, main.TILE))


## Choisit une espèce au hasard, en proportion du stock.
func _random_species() -> String:
	var total: float = Game.total_fish()
	var r := randf() * total
	for sp in Game.SPECIES_ORDER:
		r -= Game.stock[sp]
		if r <= 0.0:
			return sp
	return "gardon"


func _process(delta: float) -> void:
	# En pause, l'eau continue de vivre doucement.
	var gd := maxf(Game.game_delta(delta), delta * 0.4)
	var total: float = Game.total_fish()
	if not water_cells.is_empty() and total >= 1.0:
		# Environ un signe de vie toutes les 3 secondes pour 10 poissons.
		spawn_acc += gd * clampf(total * 0.035, 0.1, 5.0)
		while spawn_acc >= 1.0 and effects.size() < MAX_EFFECTS:
			spawn_acc -= 1.0
			_spawn()
		spawn_acc = minf(spawn_acc, 1.0)
	for e in effects:
		e.age += gd
	effects = effects.filter(func(e): return e.age < e.life)
	queue_redraw()


func _spawn() -> void:
	var sp := _random_species()
	var pos := _random_point()
	var kind := "ripple"
	match sp:
		"carpe":
			kind = "bubbles" if randf() < 0.6 else "ripple"    # les carpes fouillent le fond
		"tanche":
			kind = "bubbles" if randf() < 0.4 else "ripple"
		"perche":
			kind = "splash" if randf() < 0.25 else "ripple"    # une perche chasse en surface
		_:
			kind = "splash" if randf() < 0.05 else "ripple"
	var life := 2.5
	if kind == "bubbles":
		life = 3.0
	elif kind == "splash":
		life = 1.2
	effects.append({"kind": kind, "pos": pos, "age": 0.0, "life": life,
		"seed": randf() * 10.0})


func _draw() -> void:
	for e in effects:
		var k: float = e.age / e.life           # de 0 (début) à 1 (fin)
		var p: Vector2 = e.pos
		match e.kind:
			"ripple":
				# Deux ronds qui s'élargissent et s'effacent
				for i in 2:
					var kk := k - i * 0.25
					if kk > 0.0:
						_ellipse(p, 1.0 + kk * 6.0, Color(0.85, 0.94, 1.0, 0.45 * (1.0 - kk)))
			"bubbles":
				# Trois petites bulles qui apparaissent l'une après l'autre
				for i in 3:
					var appear := i * 0.25
					if k > appear and k < appear + 0.55:
						var off := Vector2(sin(e.seed + i * 2.1) * 2.5, cos(e.seed + i * 1.7) * 1.5)
						var a := 0.8 * (1.0 - (k - appear) / 0.55)
						draw_rect(Rect2((p + off).floor(), Vector2(1, 1)), Color(0.9, 0.97, 1.0, a))
			"splash":
				# Une éclaboussure : quelques gouttes projetées puis un rond
				if k < 0.5:
					var kk := k / 0.5
					for i in 4:
						var ang: float = e.seed + i * TAU / 4.0
						var dpos := Vector2(cos(ang), sin(ang) * 0.6) * (1.0 + kk * 3.5)
						dpos.y -= sin(kk * PI) * 2.0
						draw_rect(Rect2((p + dpos).floor(), Vector2(1, 1)), Color(1, 1, 1, 0.9 * (1.0 - kk)))
				_ellipse(p, 1.0 + k * 7.0, Color(0.9, 0.97, 1.0, 0.55 * (1.0 - k)))


## Un rond dans l'eau, un peu aplati pour donner l'impression de perspective.
func _ellipse(center: Vector2, r: float, col: Color) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, col, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
