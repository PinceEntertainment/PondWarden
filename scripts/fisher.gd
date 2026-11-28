extends Node2D
## Un pêcheur : il arrive par l'entrée, choisit et paie sa licence à l'accueil
## (ou resquille), va pêcher sur un ponton, puis repart en laissant un avis.
##
## Chaque pêcheur a un profil : technique (coup, feeder, carpe, leurre),
## budget et honnêteté. Sa satisfaction dépend de ses prises, de la propreté,
## du confort et du prix, avec des priorités différentes selon sa technique.

enum S { TO_DESK, TO_SPOT, FISHING, LEAVING }

const WALK_SPEED := 28.0    # pixels par seconde à vitesse x1
const Look := preload("res://scripts/look.gd")

## Ce que chaque technique attend d'une journée de pêche.
##  weights : importance des prises, de la propreté, du confort et du prix
##  expect  : plaisir de prises attendu pour être pleinement content
##  likes   : plaisir procuré par chaque espèce (remplace la valeur de base)
const PROFILES := {
	"coup": {"label": "au coup", "weights": [0.45, 0.2, 0.15, 0.2], "expect": 5.0,
		"likes": {"gardon": 1.2, "perche": 1.5, "tanche": 2.0, "carpe": 3.0, "anguille": 2.0},
		"budget": [10, 22], "kill_pref": 0.6},
	"feeder": {"label": "au feeder", "weights": [0.4, 0.2, 0.25, 0.15], "expect": 6.0,
		"likes": {"gardon": 1.0, "perche": 1.0, "tanche": 2.5, "carpe": 4.0, "anguille": 2.0},
		"budget": [12, 25], "kill_pref": 0.5},
	"carpe": {"label": "à la carpe", "weights": [0.5, 0.2, 0.2, 0.1], "expect": 5.0,
		"likes": {"gardon": 0.2, "perche": 0.2, "tanche": 1.5, "carpe": 5.0, "anguille": 1.0},
		"budget": [15, 35], "kill_pref": 0.1},
	"leurre": {"label": "au leurre", "weights": [0.5, 0.25, 0.05, 0.2], "expect": 5.0,
		"likes": {"gardon": 0.3, "perche": 2.5, "tanche": 0.5, "carpe": 1.0, "anguille": 1.0},
		"budget": [10, 22], "kill_pref": 0.15},
}

const COMMENTS := {
	"catch_low": ["Pas une touche de la journée...", "Le poisson ne mord pas ici.", "Bredouille, encore."],
	"catch_mid": ["Quelques poissons, sans plus.", "Ça mordait mollement.", "Pas grand-chose au bout de la ligne."],
	"catch_high": ["Belles prises, je reviendrai !", "Ça mordait bien aujourd'hui.", "Quelle journée de pêche !"],
	"clean_low": ["L'eau sent mauvais...", "Des déchets partout sur les berges.", "L'étang est mal entretenu."],
	"clean_high": ["Étang très propre, bravo.", "Une eau superbe."],
	"comfort_low": ["Il manque une buvette.", "Pas un banc pour se reposer...", "Rien pour acheter des appâts."],
	"comfort_high": ["Bien installé, rien ne manque.", "Super équipements !"],
	"price_low": ["Trop cher pour ce que c'est.", "La licence coûte un bras !"],
	"price_high": ["Prix très correct.", "Licence pas chère, top."],
	"queue": ["Personne à l'accueil, j'ai attendu..."],
	"carp": ["Une belle carpe ce matin !"],
}

var main: Node2D
var spot := Vector2i(-1, -1)
var state := S.TO_DESK
var path := PackedVector2Array()
var path_i := 0
var stay_hours := 0.0
var fished_hours := 0.0
var catches := 0
var carp_caught := 0
var joy := 0.0              # plaisir accumulé (selon les poissons pris et le profil)
var price_paid := 0
var bob := 0.0
var bite_flash := 0.0
var reviewed := false

var look: Dictionary = {}
var regular_id := ""        # vide pour un client de passage
var display_name := ""      # nom affiché (habitués seulement)
var poacher := false        # le braconnier : pas de licence, garde tout

var budget := 15
var honest := true
var license := ""           # "nokill", "kill" ou "none" (resquilleur)
var kept_count := 0
var infractions: Array = [] # infractions commises (voir Game.FINES)
var inspected := false
var waited := false         # personne à l'accueil
var bought_drink := false


func start() -> void:
	if look.is_empty():
		look = Look.random_look()
	var prof: Dictionary = PROFILES[look.technique]
	budget = randi_range(prof.budget[0], prof.budget[1])
	position = main.cell_center(main.entrance)
	if stay_hours <= 0.0:
		stay_hours = randf_range(2.0, 6.0)
	if regular_id != "":
		honest = not poacher
	else:
		honest = randf() < 0.85
	# Un malhonnête sur deux resquille : il file au ponton sans licence.
	if poacher or (not honest and randf() < 0.5):
		license = "none"
		infractions.append("sans_licence")
		Game.report.licenses.none += 1
		state = S.TO_SPOT
		_go_to(spot)
	else:
		_go_to(main.accueil_door)
	if display_name != "":
		main.float_text(position + Vector2(0, -8), display_name + " arrive", Color(1, 0.85, 0.6))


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


## À l'accueil : choix de la licence selon le profil et le budget.
func _at_desk() -> bool:
	if not Game.staff.accueil:
		if randf() < 0.3:
			Game.report.lost += 1
			Game.report.lost_queue += 1
			main.float_text(position, "Personne à l'accueil !", Color(1, 0.6, 0.5))
			return false
		waited = true
	var prof: Dictionary = PROFILES[look.technique]
	var pref := "kill" if randf() < prof.kill_pref and Game.kill_quota > 0 else "nokill"
	var other := "nokill" if pref == "kill" else "kill"
	if Game.prices[pref] <= budget:
		license = pref
	elif Game.prices[other] <= budget:
		license = other
	else:
		Game.report.lost += 1
		Game.report.lost_price += 1
		main.float_text(position, "Trop cher !", Color(1, 0.6, 0.5))
		return false
	price_paid = Game.prices[license]
	Game.earn(price_paid, "licence_" + license)
	Game.report.licenses[license] += 1
	Game.report.clients += 1
	main.float_text(position, "+%d €" % price_paid, Color(1, 0.9, 0.4))
	# La boutique d'appâts est juste à côté de l'accueil
	if Game.has_boutique and randf() < clampf(0.65 - (Game.prices.boutique - 5) * 0.08, 0.0, 0.9):
		Game.earn(Game.prices.boutique, "boutique")
	return true


func _arrived() -> void:
	match state:
		S.TO_DESK:
			if not _at_desk():
				state = S.LEAVING
				_go_to(main.entrance)
				return
			# Le ponton a peut-être été démoli entre-temps
			if main.objects.get(spot, "") != "ponton":
				leave()
				return
			state = S.TO_SPOT
			_go_to(spot)
		S.TO_SPOT:
			if main.objects.get(spot, "") != "ponton":
				leave()
				return
			if license == "none":
				Game.report.clients += 1
			state = S.FISHING
			position += Vector2(main.water_dir(spot)) * 18.0   # au bout du ponton
		S.LEAVING:
			queue_free()


## Garde-t-il le poisson ? Les honnêtes respectent la licence et le règlement.
func _decide_keep(sp: String) -> bool:
	if Game.SPECIES[sp].protected:
		if not honest and randf() < 0.5:
			infractions.append("protegee")
			return true
		return false
	match license:
		"none":
			return randf() < 0.7
		"kill":
			if kept_count < Game.kill_quota:
				return randf() < 0.8
			if not honest and randf() < 0.6:
				infractions.append("sur_prise")
				return true
			return false
		_:  # no kill : tout est relâché
			if not honest and randf() < 0.3:
				infractions.append("sur_prise")
				return true
			return false


func _fish(gd: float) -> void:
	var hours: float = gd / Game.SECONDS_PER_HOUR
	fished_hours += hours
	# Une boisson à la buvette, si elle existe et que le prix est raisonnable
	if Game.has_buvette and not bought_drink and fished_hours > stay_hours * 0.4:
		bought_drink = true
		if randf() < clampf(0.75 - (Game.prices.buvette - 3) * 0.12, 0.0, 0.95):
			Game.earn(Game.prices.buvette, "buvette")
	# Le carpiste pose deux cannes : un peu plus de chances de touche
	var sp: String = Game.try_catch(hours * (1.4 if look.technique == "carpe" else 1.0))
	if sp != "":
		catches += 1
		joy += PROFILES[look.technique].likes[sp]
		if sp == "carpe":
			carp_caught += 1
		var kept := _decide_keep(sp)
		if kept:
			kept_count += 1
		Game.register_catch(sp, kept)
		if poacher and kept:
			Game.report.poached += 1
		bite_flash = 1.5
		var txt: String = Game.SPECIES[sp].name + (" (gardé)" if kept else "")
		main.float_text(position + Vector2(0, -6), txt, Color(0.75, 0.95, 1))
	if fished_hours >= stay_hours or Game.hour >= Game.DAY_END_HOUR - 1.0:
		leave()


## Contrôle du garde-pêche. Renvoie le montant des amendes.
func inspect() -> int:
	if inspected:
		return 0
	inspected = true
	var kinds := {}
	for k in infractions:
		kinds[k] = true
	var total := 0
	for k in kinds:
		total += Game.add_fine(k)
	if total > 0:
		var names := []
		for k in kinds:
			names.append(Game.FINE_NAMES[k])
		main.float_text(position + Vector2(0, -12), "Amende +%d € (%s)" % [total, ", ".join(names)],
			Color(1, 0.75, 0.3))
		Game.notify.emit("Amende : %s, +%d €" % [", ".join(names), total], Color(1, 0.85, 0.5))
		reviewed = true          # un tricheur pris ne laisse pas d'avis
		leave()
	return total


func is_fishing() -> bool:
	return state == S.FISHING


func leave() -> void:
	if state == S.LEAVING:
		return
	_give_review()
	if state == S.FISHING:
		Game.litter(0.6)
		position = main.cell_center(spot)   # revient sur la berge avant de repartir
	state = S.LEAVING
	spot = Vector2i(-99, -99)
	_go_to(main.entrance)


## Calcule la satisfaction (0 à 1) et ses quatre composantes.
func satisfaction() -> Dictionary:
	var prof: Dictionary = PROFILES[look.technique]
	var c_catch := clampf(joy / prof.expect, 0.0, 1.0)
	var c_clean := clampf((Game.health - 20.0) / 70.0, 0.0, 1.0)
	var c_comfort := 0.3
	if main.bench_near(spot if spot.x >= 0 else Vector2i((position / main.TILE).floor()), 14):
		c_comfort += 0.2
	if Game.has_buvette:
		c_comfort += 0.25
	if Game.has_boutique:
		c_comfort += 0.25
	if waited:
		c_comfort -= 0.3
	c_comfort = clampf(c_comfort, 0.0, 1.0)
	# Le prix compte par rapport au budget : payer la moitié de son budget est normal.
	var c_price := 1.0
	if budget > 0:
		c_price = clampf(1.0 - (price_paid - budget * 0.4) / (budget * 0.8), 0.0, 1.0)
	var w: Array = prof.weights
	var s: float = c_catch * w[0] + c_clean * w[1] + c_comfort * w[2] + c_price * w[3]
	return {"total": s, "catch": c_catch, "clean": c_clean, "comfort": c_comfort, "price": c_price}


func _pick_comment(sat: Dictionary) -> String:
	if waited and randf() < 0.5:
		return COMMENTS.queue.pick_random()
	if carp_caught > 0 and look.technique == "carpe" and sat.total > 0.6:
		return COMMENTS.carp.pick_random()
	var keys := ["catch", "clean", "comfort", "price"]
	var w: Array = PROFILES[look.technique].weights
	if sat.total < 0.6:
		# On se plaint de ce qui compte le plus et qui allait le moins bien
		var worst := "catch"
		var worst_score := 99.0
		for i in 4:
			var score: float = sat[keys[i]] - w[i]
			if score < worst_score:
				worst_score = score
				worst = keys[i]
		if worst == "catch" and catches > 0:
			return COMMENTS.catch_mid.pick_random()
		return COMMENTS[worst + "_low"].pick_random()
	var best := "catch"
	var best_score := -99.0
	for i in 4:
		var score: float = sat[keys[i]] * w[i]
		if score > best_score:
			best_score = score
			best = keys[i]
	return COMMENTS[best + "_high"].pick_random()


## Avis de 1 à 5 étoiles, avec un commentaire court.
func _give_review() -> void:
	if reviewed or poacher:
		return
	reviewed = true
	var sat := satisfaction()
	var stars := clampf(1.0 + 4.0 * sat.total, 1.0, 5.0)
	var comment := _pick_comment(sat)
	var who: String = display_name if display_name != "" else "Pêcheur " + PROFILES[look.technique].label
	Game.add_review({"name": who, "stars": stars, "comment": comment, "technique": look.technique,
		"license": license, "catches": catches, "details": sat, "regular": regular_id})
	main.float_text(position + Vector2(-10, -10), "%.1f/5 « %s »" % [stars, comment],
		Color(1, 0.9, 0.5) if stars >= 2.5 else Color(1, 0.6, 0.5))


## Description courte pour l'outil Observer.
func describe() -> String:
	var who: String = ("%s (%s)" % [display_name, Look.regulars()[regular_id].role]) if regular_id != "" else "Un pêcheur"
	var lic := {"nokill": "licence no kill", "kill": "licence kill", "none": "sans licence !", "": "pas encore de licence"}
	return "%s pêche %s, %s : %d prise(s)" % [who, PROFILES[look.technique].label, lic[license], catches]


func _draw() -> void:
	if look.is_empty():
		return
	var kid: bool = look.kid
	var off := Vector2(-3, -5 if kid else -7)
	if state != S.FISHING:
		Look.draw_person(self, look, off)
		return
	var d := Vector2(main.water_dir(spot))
	var back := -d
	var side := Vector2(-d.y, d.x)
	Look.draw_accessory_behind(self, look, Vector2.ZERO, back, side)
	# Lignes : deux cannes posées pour le carpiste, une ligne qui va et vient au leurre
	var lines := [0.0]
	if look.technique == "carpe":
		lines = [-0.35, 0.35]
	for spread in lines:
		var dir := d.rotated(spread)
		var hand := Vector2(2, -3)
		var tip := hand + dir * 6.0
		var reach := 13.0
		if look.technique == "leurre":
			reach = 6.0 + absf(sin(bob * 0.5)) * 12.0       # on lance puis on ramène
		var float_pos := tip + dir * reach + Vector2(sin(bob * 0.7) * 1.0, sin(bob * 1.3) * 0.8)
		if bite_flash > 0.0:
			float_pos.y += sin(bob * 12.0) * 1.5
		draw_line(hand, tip, Color(0.35, 0.22, 0.1), 1.0)
		draw_line(tip, float_pos, Color(0.9, 0.9, 0.9, 0.55), 1.0)
		if look.technique != "leurre":
			draw_rect(Rect2((float_pos - Vector2(1, 1)).floor(), Vector2(2, 2)), Color(0.95, 0.25, 0.2))
			draw_rect(Rect2((float_pos - Vector2(1, 2)).floor(), Vector2(2, 1)), Color(1, 1, 1))
		if bite_flash > 0.0:
			draw_arc(float_pos, 3.0 + fmod(bob * 4.0, 3.0), 0, TAU, 12, Color(1, 1, 1, 0.5), 1.0)
	Look.draw_person(self, look, off)
	Look.draw_accessory_side(self, look, Vector2.ZERO, back, side)
