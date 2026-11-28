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

const Pond := preload("res://scripts/pond.gd")

## Ce que chaque technique attend d'une journée de pêche.
##  weights : importance des prises, de la propreté, du confort et du prix
##  expect  : plaisir de prises attendu pour être pleinement content
##  target  : attirance de chaque espèce pour cette technique (appâts, leurres) ;
##            sert aussi de plaisir : un carpiste se moque des gardons
const PROFILES := {
	"coup": {"who": "Float angler", "a_who": "a float angler", "how": "float fishing", "weights": [0.45, 0.2, 0.15, 0.2], "expect": 5.0,
		"target": {"gardon": 1.2, "rotengle": 1.1, "ablette": 1.3, "breme": 0.9, "carassin": 1.0,
			"tanche": 0.8, "carpe": 0.4, "esturgeon": 0.1, "truite": 0.8, "perche": 0.6, "brochet": 0.05,
			"sandre": 0.05, "blackbass": 0.1, "silure": 0.02, "anguille": 0.4},
		"budget": [10, 22], "kill_pref": 0.45},
	"feeder": {"who": "Feeder angler", "a_who": "a feeder angler", "how": "feeder fishing", "weights": [0.4, 0.2, 0.25, 0.15], "expect": 6.0,
		"target": {"gardon": 0.8, "rotengle": 0.7, "ablette": 0.4, "breme": 1.4, "carassin": 1.0,
			"tanche": 1.2, "carpe": 0.9, "esturgeon": 0.5, "truite": 0.4, "perche": 0.3, "brochet": 0.02,
			"sandre": 0.05, "blackbass": 0.05, "silure": 0.1, "anguille": 0.5},
		"budget": [12, 25], "kill_pref": 0.35},
	"carpe": {"who": "Carp angler", "a_who": "a carp angler", "how": "carp fishing", "weights": [0.5, 0.2, 0.2, 0.1], "expect": 6.0,
		"target": {"gardon": 0.05, "rotengle": 0.05, "ablette": 0.0, "breme": 0.2, "carassin": 0.2,
			"tanche": 0.4, "carpe": 2.5, "esturgeon": 1.5, "truite": 0.0, "perche": 0.0, "brochet": 0.0,
			"sandre": 0.0, "blackbass": 0.0, "silure": 0.4, "anguille": 0.2},
		"budget": [15, 35], "kill_pref": 0.1},
	"leurre": {"who": "Lure angler", "a_who": "a lure angler", "how": "lure fishing", "weights": [0.5, 0.25, 0.05, 0.2], "expect": 6.0,
		"target": {"gardon": 0.02, "rotengle": 0.02, "ablette": 0.02, "breme": 0.0, "carassin": 0.0,
			"tanche": 0.0, "carpe": 0.0, "esturgeon": 0.0, "truite": 1.0, "perche": 1.8, "brochet": 2.2,
			"sandre": 1.8, "blackbass": 2.2, "silure": 1.0, "anguille": 0.0},
		"budget": [10, 22], "kill_pref": 0.15},
}

const COMMENTS := {
	"catch_low": ["Not a single bite all day...", "The fish don't bite here.", "Skunked again."],
	"catch_mid": ["A few fish, nothing more.", "Slow bites today.", "Not much on the line."],
	"catch_high": ["Great catches, I'll be back!", "They were biting well today.", "What a fishing day!"],
	"clean_low": ["The water smells bad...", "Litter all over the banks.", "The pond is poorly kept."],
	"clean_high": ["Very clean pond, well done.", "Beautiful water."],
	"comfort_low": ["It needs a snack bar.", "Not a single bench to rest on...", "Nowhere to buy bait."],
	"comfort_high": ["Comfy spot, nothing missing.", "Great facilities!"],
	"price_low": ["Too expensive for what it is.", "The license costs an arm and a leg!"],
	"price_high": ["Very fair price.", "Cheap license, great."],
	"queue": ["Nobody at reception, I had to wait..."],
	"legend": ["I landed a monster, unforgettable!", "The fish of my life, right here!"],
	"big": ["A really nice fish today!"],
}

## Petites phrases pendant la pêche, affichées dans une bulle.
const THOUGHTS := {
	"catch_small": ["Too small, back you go!", "So tiny...", "Still counts."],
	"catch_ok": ["Nice catch!", "Fish on!", "There we go!", "Nice one, me."],
	"catch_big": ["Superb %s!", "Wow, look at that!", "Huge!"],
	"catch_legend": ["A MONSTER!!", "Unbelievable!!", "The fish of my life!"],
	"record": ["Pond record!"],
	"nothing": ["No bites...", "Still nothing.", "Are they asleep or what?", "Come on, bite..."],
	"dirty": ["The water stinks...", "It's dirty here.", "Yuck, a plastic bag."],
	"thirsty": ["I'm thirsty...", "A snack bar would be nice."],
	"drink": ["Nice little drink!", "Coffee by the water..."],
	"crowded": ["A bit crowded here.", "Busy day today."],
	"no_bench": ["My back hurts...", "Not one bench?"],
	"expensive": ["Pricey license...", "Hope it's worth the price."],
	"happy": ["So peaceful...", "Lovely day!", "I love this place.", "Ah, fishing..."],
	"waited": ["Nobody at reception earlier..."],
	"bored": ["Right, leaving soon.", "Just a little longer..."],
}

var main: Node2D
var spot := Vector2i(-1, -1)
var state := S.TO_DESK
var path := PackedVector2Array()
var path_i := 0
var stay_hours := 0.0
var fished_hours := 0.0
var catches := 0
var catch_log: Array = []   # prises : {sp, l, g, kept, legend, record, hour}
var biggest_ratio := 0.0    # plus beau poisson de la session (poids / poids normal)
var hours_since_bite := 0.0
var thought_timer := 0.0    # heures de jeu avant la prochaine pensée
var bubble: PanelContainer
var bubble_label: Label
var bubble_time := 0.0      # secondes réelles d'affichage restantes
var selected := false       # sélectionné par le joueur (fiche ouverte)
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
		main.float_text(position + Vector2(0, -8), display_name + tr(" arrives"), Color(1, 0.85, 0.6))
	thought_timer = randf_range(0.8, 2.0)
	_make_bubble()


func _make_bubble() -> void:
	bubble = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.96, 0.9, 0.95)
	sb.border_color = Color(0.3, 0.3, 0.3)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.z_index = 30
	bubble.z_as_relative = false
	bubble_label = Label.new()
	bubble_label.add_theme_font_size_override("font_size", 8)
	bubble_label.add_theme_color_override("font_color", Color(0.15, 0.15, 0.2))
	bubble.add_child(bubble_label)
	bubble.visible = false
	add_child(bubble)


## Affiche une petite phrase au-dessus de la tête, couleur du cadre selon l'humeur.
func say(text: String, mood := -1.0) -> void:
	if bubble == null:
		return
	if mood < 0.0:
		mood = current_mood()
	bubble_label.text = text
	var sb := bubble.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = Color(0.35, 0.7, 0.35) if mood >= 0.6 else (Color(0.8, 0.65, 0.2) if mood >= 0.4 else Color(0.85, 0.3, 0.25))
	bubble.reset_size()
	var sz := bubble.get_combined_minimum_size()
	bubble.size = sz
	bubble.position = Vector2(-sz.x / 2.0, -10.0 - sz.y)
	bubble.visible = true
	bubble_time = 3.0


func _thought(key: String, fill := "") -> String:
	var t: String = tr(THOUGHTS[key].pick_random())
	return t % fill if t.contains("%s") else t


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


func _physics_process(delta: float) -> void:
	# La bulle s'efface en temps réel, même en accéléré
	if bubble != null and bubble.visible:
		bubble_time -= delta
		if bubble_time <= 0.0:
			bubble.visible = false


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
			main.float_text(position, tr("Nobody at reception!"), Color(1, 0.6, 0.5))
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
		main.float_text(position, tr("Too expensive!"), Color(1, 0.6, 0.5))
		return false
	price_paid = Game.prices[license]
	Game.earn(price_paid, "licence_" + license)
	Game.report.licenses[license] += 1
	Game.report.clients += 1
	main.float_text(position, tr("+$%d") % price_paid, Color(1, 0.9, 0.4))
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


## Garde-t-il le poisson ? Les honnêtes respectent la licence, la taille
## légale et les espèces protégées.
func _decide_keep(sp: String, l: float) -> bool:
	var info: Dictionary = Game.SPECIES[sp]
	if info.get("protected", false):
		if not honest and randf() < 0.5:
			infractions.append("protegee")
			return true
		return false
	var undersize: bool = info.legal > 0.0 and l < info.legal
	# Les grands poissons « sportifs » sont presque toujours relâchés
	var keep_wish := 0.25 if sp in ["carpe", "esturgeon", "silure"] else 0.65
	match license:
		"none":
			if randf() < 0.7:
				if undersize:
					infractions.append("maille")
				return true
			return false
		"kill":
			if undersize:
				if not honest and randf() < 0.5:
					infractions.append("maille")
					return true
				return false
			if kept_count < Game.kill_quota:
				return randf() < keep_wish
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
	hours_since_bite += hours
	# Une boisson à la buvette, si elle existe et que le prix est raisonnable
	if Game.has_buvette and not bought_drink and fished_hours > stay_hours * 0.4:
		bought_drink = true
		if randf() < clampf(0.75 - (Game.prices.buvette - 3) * 0.12, 0.0, 0.95):
			Game.earn(Game.prices.buvette, "buvette")
			if randf() < 0.5:
				say(_thought("drink"))
	# Le carpiste pose deux cannes : un peu plus de chances de touche
	var prof: Dictionary = PROFILES[look.technique]
	var c: Dictionary = Game.try_catch(hours * (1.4 if look.technique == "carpe" else 1.0), prof.target)
	if not c.is_empty():
		_on_catch(c)
	thought_timer -= hours
	if thought_timer <= 0.0:
		thought_timer = randf_range(1.2, 3.0)
		if not (bubble != null and bubble.visible):
			say(_pick_thought())
	if fished_hours >= stay_hours or Game.hour >= Game.DAY_END_HOUR - 1.0:
		leave()


func _on_catch(c: Dictionary) -> void:
	var sp: String = c.sp
	var l: float = c.l
	var info: Dictionary = Game.SPECIES[sp]
	var g := Pond.weight_g(sp, l)
	var ratio := g / Pond.weight_g(sp, info.adult_len)
	var legend := Pond.is_legend(sp, l)
	catches += 1
	hours_since_bite = 0.0
	var like: float = clampf(PROFILES[look.technique].target.get(sp, 0.2), 0.3, 1.5)
	var size_factor := clampf(sqrt(ratio), 0.4, 2.5)
	joy += info.value * size_factor * like + (6.0 if legend else 0.0)
	biggest_ratio = maxf(biggest_ratio, ratio)
	var kept := _decide_keep(sp, l)
	if kept:
		kept_count += 1
	var who: String = display_name if display_name != "" else tr(PROFILES[look.technique].a_who)
	var res: Dictionary = Game.register_catch(c, kept, who)
	if poacher and kept:
		Game.report.poached += 1
	catch_log.append({"sp": sp, "l": l, "g": g, "kept": kept, "legend": legend, "record": res.record,
		"hour": Game.hour})
	bite_flash = 1.5
	var name_l: String = tr(info.name).to_lower()
	var txt := tr("%s %d cm, %s%s") % [tr(info.name), int(round(l)), Pond.weight_text(g), tr(" (kept)") if kept else ""]
	if legend:
		main.float_text(position + Vector2(0, -6), tr("LEGENDARY! ") + txt, Color(1, 0.8, 0.2))
		Game.notify.emit(tr("Legendary catch: %s of %d cm (%s) by %s!") % [name_l, int(round(l)),
			Pond.weight_text(g), who], Color(1, 0.85, 0.3))
		say(_thought("catch_legend", name_l), 1.0)
		return
	main.float_text(position + Vector2(0, -6), txt, Color(0.75, 0.95, 1))
	if res.record:
		say(_thought("record"), 1.0)
	elif ratio >= 1.8:
		say(_thought("catch_big", name_l), 0.9)
	elif randf() < 0.45:
		say(_thought("catch_small" if ratio < 0.5 else "catch_ok", name_l))


## Ce qui lui passe par la tête, selon le déroulement de sa session.
func _pick_thought() -> String:
	var options: Array = []
	if hours_since_bite > 1.5:
		options += ["nothing", "nothing"]
	if Game.health < 45.0 or Game.trash_count > 15:
		options += ["dirty", "dirty"]
	if not Game.has_buvette and fished_hours > 2.0:
		options.append("thirsty")
	if waited:
		options.append("waited")
	if spot.x >= 0 and not main.bench_near(spot, 14) and fished_hours > 1.5:
		options.append("no_bench")
	var near := 0
	for f in get_parent().get_children():
		if f != self and f.position.distance_to(position) < 20.0:
			near += 1
	if near >= 2:
		options.append("crowded")
	if budget > 0 and price_paid > budget * 0.75:
		options.append("expensive")
	if fished_hours > stay_hours * 0.85:
		options.append("bored")
	if current_mood() >= 0.6 or options.is_empty():
		options += ["happy", "happy"]
	return _thought(options.pick_random())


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
			names.append(tr(Game.FINE_NAMES[k]))
		main.float_text(position + Vector2(0, -12), tr("Fine +$%d (%s)") % [total, ", ".join(names)],
			Color(1, 0.75, 0.3))
		Game.notify.emit(tr("Fine: %s, +$%d") % [", ".join(names), total], Color(1, 0.85, 0.5))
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
		main.add_trash_near(spot)
		position = main.cell_center(spot)   # revient sur la berge avant de repartir
	state = S.LEAVING
	spot = Vector2i(-99, -99)
	_go_to(main.entrance)


## Calcule la satisfaction (0 à 1) et ses quatre composantes.
func satisfaction(progress := 1.0) -> Dictionary:
	var prof: Dictionary = PROFILES[look.technique]
	var c_catch := clampf(joy / (prof.expect * progress), 0.0, 1.0)
	var c_clean := clampf((Game.health - 20.0) / 70.0 - minf(Game.trash_count, 40) / 80.0, 0.0, 1.0)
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


## Humeur du moment (0 à 1) : les prises sont jugées par rapport au temps déjà passé.
func current_mood() -> float:
	if state != S.FISHING:
		return satisfaction(1.0).total if state == S.LEAVING else 0.6
	var progress := clampf(fished_hours / maxf(stay_hours, 0.5), 0.35, 1.0)
	return satisfaction(progress).total


func _pick_comment(sat: Dictionary) -> String:
	if waited and randf() < 0.5:
		return tr(COMMENTS.queue.pick_random())
	for c in catch_log:
		if c.legend:
			return tr(COMMENTS.legend.pick_random())
	if biggest_ratio >= 2.0 and sat.total > 0.55:
		return tr(COMMENTS.big.pick_random())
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
			return tr(COMMENTS.catch_mid.pick_random())
		return tr(COMMENTS[worst + "_low"].pick_random())
	var best := "catch"
	var best_score := -99.0
	for i in 4:
		var score: float = sat[keys[i]] * w[i]
		if score > best_score:
			best_score = score
			best = keys[i]
	return tr(COMMENTS[best + "_high"].pick_random())


## Avis de 1 à 5 étoiles, avec un commentaire court.
func _give_review() -> void:
	if reviewed or poacher:
		return
	reviewed = true
	var sat := satisfaction()
	var stars := clampf(1.0 + 4.0 * sat.total, 1.0, 5.0)
	var comment := _pick_comment(sat)
	var who: String = display_name if display_name != "" else tr(PROFILES[look.technique].who)
	Game.add_review({"name": who, "stars": stars, "comment": comment, "technique": look.technique,
		"license": license, "catches": catches, "details": sat, "regular": regular_id})
	main.float_text(position + Vector2(-10, -10), tr("%.1f/5 “%s”") % [stars, comment],
		Color(1, 0.9, 0.5) if stars >= 2.5 else Color(1, 0.6, 0.5))


## Description courte pour l'outil Observer.
func describe() -> String:
	var who: String = ("%s (%s)" % [display_name, Look.regulars()[regular_id].role]) if regular_id != "" else tr("An angler")
	return tr("%s, %s, %s: %d catch(es). Click to see their card.") % [who, tr(PROFILES[look.technique].how),
		license_text(), catches]


func license_text() -> String:
	return {"nokill": tr("no-kill license"), "kill": tr("kill license"), "none": tr("no license!"),
		"": tr("no license yet")}[license]


func who_text() -> String:
	if regular_id != "":
		return "%s (%s)" % [display_name, Look.regulars()[regular_id].role]
	return tr(PROFILES[look.technique].who)


func _draw() -> void:
	if look.is_empty():
		return
	if selected:
		# Petite flèche jaune au-dessus du pêcheur sélectionné
		var y := -16.0 + sin(bob * 3.0) * 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(-2, y), Vector2(2, y), Vector2(0, y + 2)]),
			Color(1, 0.85, 0.2))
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
		lines = [-0.6, 0.6]
	for spread in lines:
		var dir := d.rotated(spread)
		var hand := Vector2(2, -3)
		if look.technique == "carpe":
			hand += side * signf(spread) * 4.0     # deux cannes posées bien écartées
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
