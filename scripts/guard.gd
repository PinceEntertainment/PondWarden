extends Node2D
## Le garde-pêche : il fait des rondes de ponton en ponton, contrôle chaque
## pêcheur une fois (licence, quota, espèces protégées) et dresse les amendes.
## Sans garde, les tricheurs ne sont jamais pris.

const Look := preload("res://scripts/look.gd")
const WALK_SPEED := 32.0
const CHECK_HOURS := 0.25   # durée d'un contrôle

var main: Node2D
var path := PackedVector2Array()
var path_i := 0
var target: Node2D = null   # pêcheur visé
var wait := 0.0
var look := {
	"skin": Look.SKINS[2], "hair": Look.HAIRS[1], "hat": "cap", "hat_color": Color(0.20, 0.32, 0.22),
	"jacket": "plain", "jacket_color": Color(0.28, 0.40, 0.25), "pants": Color(0.22, 0.26, 0.2),
	"technique": "coup", "accessory": "none", "kid": false,
}


func start() -> void:
	position = main.cell_center(main.accueil_door)


func _go_to(c: Vector2i) -> void:
	var from := Vector2i((position / main.TILE).floor())
	path = main.find_path(from, c)
	path_i = 0


func _process(delta: float) -> void:
	var gd: float = Game.game_delta(delta)
	if gd <= 0.0:
		return
	queue_redraw()
	if wait > 0.0:
		wait -= gd / Game.SECONDS_PER_HOUR
		if wait <= 0.0 and is_instance_valid(target) and target.is_fishing():
			target.inspect()
			target = null
		return
	if path_i < path.size():
		_walk(gd)
		if path_i >= path.size():
			if is_instance_valid(target) and target.is_fishing():
				wait = CHECK_HOURS
			else:
				target = null
				wait = 0.3       # petite pause avant la prochaine ronde
		return
	_choose_target()


func _walk(gd: float) -> void:
	var step := WALK_SPEED * gd
	while step > 0.0 and path_i < path.size():
		var t := path[path_i]
		var d := position.distance_to(t)
		if d <= step:
			position = t
			step -= d
			path_i += 1
		else:
			position += (t - position) / d * step
			step = 0.0


## Prochain pêcheur à contrôler : le plus proche qui n'a pas encore été vu.
func _choose_target() -> void:
	var best: Node2D = null
	var best_d := INF
	for f in main.fisher_root.get_children():
		if f.is_fishing() and not f.inspected:
			var d := position.distance_to(f.position)
			if d < best_d:
				best_d = d
				best = f
	if best != null:
		target = best
		_go_to(best.spot)
		if path.is_empty():
			best.inspected = true      # ponton inaccessible : on passe
			target = null
		return
	# Personne à contrôler : il se promène sur un chemin
	var tries := 0
	while tries < 30:
		var c := Vector2i(randi_range(0, main.W - 1), randi_range(0, main.H - 1))
		if main.tile(c) == main.T.PATH:
			_go_to(c)
			return
		tries += 1
	wait = 0.5


func _draw() -> void:
	Look.draw_person(self, look, Vector2(-3, -7))
	# Insigne jaune sur la poitrine
	draw_rect(Rect2(Vector2(-1, -3), Vector2(1, 1)), Color(1, 0.85, 0.2))
