extends Node2D
## Dessine les poissons qui nagent dans l'étang.
## Le nombre de sprites suit le stock (un sprite peut représenter plusieurs poissons).

const MAX_SPRITES := 90

var main: Node2D
var fish: Array = []        # chaque poisson : {sp, pos, target, speed, wait}
var water_cells: Array = []
var tex := {}
var resync_timer := 0.0


func _ready() -> void:
	for sp in Game.SPECIES_ORDER:
		tex[sp] = load("res://assets/sprites/fish_%s.png" % sp)
	Game.stats_changed.connect(func(): resync_timer = minf(resync_timer, 0.3))


func on_map_changed() -> void:
	water_cells.clear()
	for y in main.H:
		for x in main.W:
			if main.is_water(Vector2i(x, y)):
				water_cells.append(Vector2i(x, y))
	# Les poissons qui se retrouvent hors de l'eau sont replacés
	for f in fish:
		if not main.is_water(Vector2i((f.pos / main.TILE).floor())):
			f.pos = _random_point()
			f.target = _random_point()
	_resync()


func _random_point() -> Vector2:
	if water_cells.is_empty():
		return Vector2.ZERO
	var c: Vector2i = water_cells.pick_random()
	return Vector2(c * main.TILE) + Vector2(randf_range(3, 13), randf_range(3, 13))


## Ajuste le nombre de sprites à l'état du stock.
func _resync() -> void:
	var wanted := {}
	var total := 0
	for sp in Game.SPECIES_ORDER:
		var n := int(ceil(Game.stock[sp] / float(Game.SPECIES[sp].per_sprite)))
		wanted[sp] = n
		total += n
	if total > MAX_SPRITES:
		for sp in wanted:
			wanted[sp] = int(wanted[sp] * MAX_SPRITES / float(total))
	var have := {}
	for f in fish:
		have[f.sp] = have.get(f.sp, 0) + 1
	for sp in Game.SPECIES_ORDER:
		var diff: int = wanted[sp] - have.get(sp, 0)
		while diff > 0:
			var p := _random_point()
			fish.append({"sp": sp, "pos": p, "target": _random_point(),
				"speed": randf_range(4.0, 9.0), "wait": randf() * 2.0})
			diff -= 1
		while diff < 0:
			for i in fish.size():
				if fish[i].sp == sp:
					fish.remove_at(i)
					break
			diff += 1


func _process(delta: float) -> void:
	resync_timer -= delta
	if resync_timer <= 0.0:
		resync_timer = 1.0
		_resync()
	# Les poissons nagent même en pause, plus lentement : c'est plus vivant.
	var gd := maxf(Game.game_delta(delta), delta * 0.3)
	for f in fish:
		if f.wait > 0.0:
			f.wait -= gd
			continue
		var to: Vector2 = f.target - f.pos
		var d := to.length()
		if d < 1.0:
			f.target = _random_point()
			f.wait = randf() * 3.0
		else:
			f.pos += to / d * minf(d, f.speed * gd)
	queue_redraw()


func _draw() -> void:
	for f in fish:
		var t: Texture2D = tex[f.sp]
		var dir: Vector2 = f.target - f.pos
		var s := t.get_size()
		# On retourne le sprite selon le sens de nage (pas de rotation : ça garde le pixel art net)
		draw_set_transform(f.pos.round(), 0.0, Vector2(-1.0 if dir.x < 0.0 else 1.0, 1.0))
		draw_texture(t, (-s * 0.5).floor(), Color(1, 1, 1, 0.78))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
