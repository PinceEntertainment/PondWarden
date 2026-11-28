extends Node2D
## Un pêcheur : il arrive par l'entrée, paie sa licence à l'accueil,
## va pêcher sur un ponton, puis repart en laissant un avis.

enum S { TO_DESK, TO_SPOT, FISHING, LEAVING }

const WALK_SPEED := 28.0    # pixels par seconde à vitesse x1

var main: Node2D
var spot := Vector2i(-1, -1)
var state := S.TO_DESK
var path := PackedVector2Array()
var path_i := 0
var stay_hours := 0.0
var fished_hours := 0.0
var catches := 0
var joy := 0.0              # plaisir accumulé (selon les poissons pris)
var price_paid := 0
var tex: Texture2D
var bob := 0.0
var bite_flash := 0.0
var reviewed := false


func start() -> void:
	tex = load("res://assets/sprites/fisher_%d.png" % randi_range(0, 3))
	position = main.cell_center(main.entrance)
	stay_hours = randf_range(2.0, 6.0)
	_go_to(main.accueil_door)


func _go_to(c: Vector2i) -> void:
	var from := Vector2i((position / main.TILE).floor())
	path = main.find_path(from, c)
	path_i = 0
	if path.is_empty():
		path = PackedVector2Array([main.cell_center(c)])


func _process(delta: float) -> void:
	var gd: float = Game.game_delta(delta)
	if gd <= 0.0:
		return
	match state:
		S.TO_DESK, S.TO_SPOT, S.LEAVING:
			if _walk(gd):
				_arrived()
		S.FISHING:
			_fish(gd)
	bob += gd
	bite_flash = maxf(0.0, bite_flash - gd)
	queue_redraw()


## Avance le long du chemin. Renvoie true une fois arrivé.
func _walk(gd: float) -> bool:
	var step := WALK_SPEED * gd
	while step > 0.0 and path_i < path.size():
		var target := path[path_i]
		var d := position.distance_to(target)
		if d <= step:
			position = target
			step -= d
			path_i += 1
		else:
			position += (target - position) / d * step
			step = 0.0
	return path_i >= path.size()


func _arrived() -> void:
	match state:
		S.TO_DESK:
			# Paiement de la licence
			price_paid = Game.license_price
			Game.earn(price_paid, "licenses")
			Game.report.clients = Game.report.get("clients", 0) + 1
			main.float_text(position, "+%d €" % price_paid, Color(1, 0.9, 0.4))
			# Le ponton a peut-être été démoli entre-temps
			if main.objects.get(spot, "") != "ponton":
				_give_review()
				state = S.LEAVING
				_go_to(main.entrance)
				return
			state = S.TO_SPOT
			_go_to(spot)
		S.TO_SPOT:
			state = S.FISHING
			position += Vector2(main.water_dir(spot)) * 18.0   # au bout du ponton
		S.LEAVING:
			queue_free()


func _fish(gd: float) -> void:
	var hours: float = gd / Game.SECONDS_PER_HOUR
	fished_hours += hours
	var sp: String = Game.try_catch(hours)
	if sp != "":
		catches += 1
		joy += Game.SPECIES[sp].value
		var kept := randf() < Game.KEEP_CHANCE
		Game.register_catch(sp, kept)
		bite_flash = 1.5
		var txt: String = Game.SPECIES[sp].name + (" (gardé)" if kept else "")
		main.float_text(position + Vector2(0, -6), txt, Color(0.75, 0.95, 1))
	if fished_hours >= stay_hours or Game.hour >= Game.DAY_END_HOUR - 1.0:
		leave()


func leave() -> void:
	if state == S.LEAVING:
		return
	_give_review()
	if state == S.FISHING:
		Game.litter(0.6)
	if state == S.FISHING:
		position = main.cell_center(spot)   # revient sur la berge avant de repartir
	state = S.LEAVING
	spot = Vector2i(-99, -99)
	_go_to(main.entrance)


## Note de 1 à 5 étoiles selon les prises, le prix et la propreté de l'étang.
func _give_review() -> void:
	if reviewed:
		return
	reviewed = true
	var score := 2.5
	score += minf(joy, 10.0) * 0.3                      # le plaisir des prises
	score -= maxf(0.0, price_paid - 8.0) * 0.12           # trop cher ?
	score += (Game.health - 60.0) / 40.0                  # étang propre ou sale
	if catches == 0:
		score -= 0.8
	var stars := clampf(score, 1.0, 5.0)
	Game.add_review(stars)
	var face := "Super !" if stars >= 4.0 else ("Bof..." if stars < 2.5 else "Pas mal")
	main.float_text(position + Vector2(0, -10), "%s %.1f/5" % [face, stars],
		Color(1, 0.9, 0.5) if stars >= 2.5 else Color(1, 0.6, 0.5))


func _draw() -> void:
	if tex == null:
		return
	var off := Vector2(-3, -7)
	if state == S.FISHING:
		var d: Vector2i = main.water_dir(spot)
		var tip := Vector2(d) * 6.0 + Vector2(2, -3)
		var float_pos := Vector2(d) * 13.0 + Vector2(sin(bob * 0.7) * 1.5, sin(bob * 1.3))
		if bite_flash > 0.0:
			float_pos.y += sin(bob * 12.0) * 1.5
		draw_line(Vector2(2, -3), tip, Color(0.35, 0.22, 0.1), 1.0)
		draw_line(tip, float_pos, Color(0.9, 0.9, 0.9, 0.6), 1.0)
		draw_rect(Rect2(float_pos - Vector2(1, 1), Vector2(2, 2)), Color(0.95, 0.25, 0.2))
		draw_rect(Rect2(float_pos - Vector2(1, 2), Vector2(2, 1)), Color(1, 1, 1))
		if bite_flash > 0.0:
			draw_arc(float_pos, 3.0 + fmod(bob * 4.0, 3.0), 0, TAU, 12, Color(1, 1, 1, 0.5), 1.0)
	draw_texture(tex, off)
