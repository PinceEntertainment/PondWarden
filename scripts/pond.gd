extends RefCounted
## La population de poissons de l'étang, poisson par poisson.
##
## Chaque poisson a sa propre taille (longueur en cm) et sa propre « taille
## adulte » : la plupart finissent autour de la taille normale de leur espèce,
## quelques rares individus (environ 6 pour 1000) ont les gènes pour devenir
## légendaires (1,3 à 1,5 fois la longueur normale, jamais plus).
##
## Chaque nuit : croissance (selon la saison et la nourriture), prédation
## (les carnassiers mangent les poissons plus petits qu'eux), mortalité
## naturelle et, une fois par an, la reproduction des espèces qui frayent
## en étang.

## Données des espèces. Longueurs en cm, poids en grammes : poids = cond * L³ / 100.
##  linf      : longueur adulte normale (vers laquelle le poisson grandit)
##  k         : vitesse de croissance (par an)
##  mature    : longueur à partir de laquelle il se reproduit (0 = ne se reproduit pas en étang)
##  spawn     : mois du frai (0 = janvier)
##  fecundity : jeunes qui survivent par adulte et par an, dans de bonnes conditions
##  min_len   : taille minimale pour mordre à l'hameçon
##  legal     : taille légale de capture (0 = aucune) : en dessous, on relâche
##  mort      : mortalité naturelle par an
##  catch     : facilité à être pris
##  value     : plaisir procuré au pêcheur pour un poisson de taille normale
##  fry/adult : taille et prix (par poisson) chez le pisciculteur (prix 0 = pas vendu)
##  pred      : carnassier ; prey_ratio = taille maximale des proies par rapport à la sienne
##  cold      : préfère l'eau froide (souffre l'été, ne grandit pas au chaud)
const SPECIES := {
	"gardon": {"name": "Roach", "group": "blanc", "linf": 30.0, "k": 0.25, "cond": 1.2, "mature": 12.0,
		"spawn": 4, "fecundity": 10.0, "min_len": 10.0, "legal": 0.0, "mort": 0.25, "catch": 1.0, "value": 1.0,
		"fry_len": 6.0, "fry_price": 0.3, "adult_len": 18.0, "adult_price": 1.2,
		"desc": "The basic coarse fish. Breeds fast and feeds the predators."},
	"rotengle": {"name": "Rudd", "group": "blanc", "linf": 30.0, "k": 0.25, "cond": 1.3, "mature": 12.0,
		"spawn": 4, "fecundity": 8.0, "min_len": 10.0, "legal": 0.0, "mort": 0.25, "catch": 0.9, "value": 1.0,
		"fry_len": 6.0, "fry_price": 0.3, "adult_len": 18.0, "adult_price": 1.2,
		"desc": "Cousin of the roach, loves weed beds. Food for the predators."},
	"ablette": {"name": "Bleak", "group": "blanc", "linf": 18.0, "k": 0.4, "cond": 0.8, "mature": 9.0,
		"spawn": 4, "fecundity": 12.0, "min_len": 8.0, "legal": 0.0, "mort": 0.4, "catch": 1.2, "value": 0.6,
		"fry_len": 4.0, "fry_price": 0.2, "adult_len": 12.0, "adult_price": 0.6,
		"desc": "Small and lively, bites all the time. The perch's favourite prey."},
	"breme": {"name": "Bream", "group": "blanc", "linf": 60.0, "k": 0.15, "cond": 1.4, "mature": 25.0,
		"spawn": 4, "fecundity": 6.0, "min_len": 15.0, "legal": 0.0, "mort": 0.15, "catch": 0.8, "value": 2.0,
		"fry_len": 8.0, "fry_price": 0.6, "adult_len": 35.0, "adult_price": 5.0,
		"desc": "Caught in shoals on the feeder. Grows slowly."},
	"carassin": {"name": "Crucian carp", "group": "blanc", "linf": 35.0, "k": 0.22, "cond": 1.8, "mature": 14.0,
		"spawn": 4, "fecundity": 7.0, "min_len": 10.0, "legal": 0.0, "mort": 0.22, "catch": 0.9, "value": 1.2,
		"fry_len": 6.0, "fry_price": 0.4, "adult_len": 20.0, "adult_price": 2.0,
		"desc": "Very hardy, copes with poor water."},
	"tanche": {"name": "Tench", "group": "fond", "linf": 55.0, "k": 0.15, "cond": 1.5, "mature": 25.0,
		"spawn": 5, "fecundity": 5.0, "min_len": 15.0, "legal": 0.0, "mort": 0.15, "catch": 0.7, "value": 2.5,
		"fry_len": 8.0, "fry_price": 1.0, "adult_len": 35.0, "adult_price": 7.0,
		"desc": "Shy bottom feeder, loved by float anglers."},
	"carpe": {"name": "Carp", "group": "fond", "linf": 85.0, "k": 0.18, "cond": 1.6, "mature": 40.0,
		"spawn": 4, "fecundity": 4.0, "min_len": 20.0, "legal": 0.0, "mort": 0.12, "catch": 0.55, "value": 5.0,
		"fry_len": 12.0, "fry_price": 2.5, "adult_len": 50.0, "adult_price": 18.0,
		"desc": "Queen of the pond. Carp anglers come for her. Lives very long but breeds poorly in ponds: you need to restock."},
	"esturgeon": {"name": "Sturgeon", "group": "fond", "linf": 120.0, "k": 0.12, "cond": 0.5, "mature": 0.0,
		"spawn": 0, "fecundity": 0.0, "min_len": 40.0, "legal": 0.0, "mort": 0.05, "catch": 0.4, "value": 7.0,
		"fry_len": 25.0, "fry_price": 8.0, "adult_len": 70.0, "adult_price": 45.0,
		"desc": "Spectacular on the line. Does not breed in ponds."},
	"truite": {"name": "Rainbow trout", "group": "special", "linf": 60.0, "k": 0.35, "cond": 1.1,
		"mature": 0.0, "spawn": 0, "fecundity": 0.0, "min_len": 20.0, "legal": 0.0, "mort": 0.3, "catch": 1.3,
		"value": 2.5, "fry_len": 12.0, "fry_price": 0.8, "adult_len": 30.0, "adult_price": 4.0, "cold": true,
		"desc": "Bites easily, perfect for the kill license. Dies in summer when the water warms up."},
	"perche": {"name": "Perch", "group": "carnassier", "linf": 40.0, "k": 0.22, "cond": 1.3, "mature": 14.0,
		"spawn": 3, "fecundity": 5.0, "min_len": 12.0, "legal": 0.0, "mort": 0.22, "catch": 1.2, "value": 2.0,
		"fry_len": 6.0, "fry_price": 0.6, "adult_len": 22.0, "adult_price": 3.0, "pred": true, "prey_ratio": 0.35,
		"desc": "Small greedy predator, hunts small fish in packs."},
	"brochet": {"name": "Pike", "group": "carnassier", "linf": 100.0, "k": 0.2, "cond": 0.75, "mature": 45.0,
		"spawn": 2, "fecundity": 2.0, "min_len": 30.0, "legal": 60.0, "mort": 0.15, "catch": 0.6, "value": 5.0,
		"fry_len": 15.0, "fry_price": 3.0, "adult_len": 60.0, "adult_price": 25.0, "pred": true, "prey_ratio": 0.4,
		"desc": "The great hunter. Keeps coarse fish in check. Breeds little in ponds. Legal size: 60 cm."},
	"sandre": {"name": "Zander", "group": "carnassier", "linf": 80.0, "k": 0.2, "cond": 0.85, "mature": 40.0,
		"spawn": 3, "fecundity": 2.5, "min_len": 25.0, "legal": 50.0, "mort": 0.15, "catch": 0.55, "value": 4.5,
		"fry_len": 12.0, "fry_price": 3.0, "adult_len": 50.0, "adult_price": 22.0, "pred": true, "prey_ratio": 0.3,
		"desc": "Hunts at dusk, very good to eat. Legal size: 50 cm."},
	"blackbass": {"name": "Black bass", "group": "carnassier", "linf": 55.0, "k": 0.2, "cond": 1.4, "mature": 25.0,
		"spawn": 5, "fecundity": 2.0, "min_len": 18.0, "legal": 30.0, "mort": 0.2, "catch": 0.8, "value": 4.0,
		"fry_len": 8.0, "fry_price": 2.0, "adult_len": 32.0, "adult_price": 15.0, "pred": true, "prey_ratio": 0.35,
		"desc": "A fighter, loved by lure anglers. Legal size: 30 cm."},
	"silure": {"name": "Catfish", "group": "carnassier", "linf": 200.0, "k": 0.1, "cond": 0.6, "mature": 80.0,
		"spawn": 5, "fecundity": 1.0, "min_len": 50.0, "legal": 0.0, "mort": 0.06, "catch": 0.3, "value": 8.0,
		"fry_len": 20.0, "fry_price": 6.0, "adult_len": 100.0, "adult_price": 80.0, "pred": true, "prey_ratio": 0.5,
		"desc": "The giant. Draws a crowd but eats a huge amount of fish."},
	"anguille": {"name": "Eel", "group": "special", "linf": 90.0, "k": 0.08, "cond": 0.18, "mature": 0.0,
		"spawn": 0, "fecundity": 0.0, "min_len": 30.0, "legal": 0.0, "mort": 0.04, "catch": 0.5, "value": 3.0,
		"fry_len": 0.0, "fry_price": 0.0, "adult_len": 60.0, "adult_price": 0.0, "pred": true, "prey_ratio": 0.2,
		"protected": true,
		"desc": "Protected species: must be released. Cannot be bought and does not breed here."},
}
const ORDER := ["gardon", "rotengle", "ablette", "breme", "carassin", "tanche", "carpe", "esturgeon",
	"truite", "perche", "brochet", "sandre", "blackbass", "silure", "anguille"]
const GROUP_NAMES := {"blanc": "Coarse fish", "fond": "Bottom feeders", "special": "Special",
	"carnassier": "Predators"}

## Croissance accélérée par rapport à la réalité, pour qu'on la voie en jeu.
const GROWTH_BOOST := 3.0
const DAYS_PER_YEAR := 48.0
## Chance qu'un poisson naisse avec les gènes d'un futur géant.
const LEGEND_CHANCE := 0.006
## Au-delà de cette longueur (par rapport à la normale), le poisson est légendaire.
const LEGEND_RATIO := 1.25
## Nourriture des poissons non carnassiers : kilos par unité d'eau.
const FOOD_KG_PER_UNIT := 2.2
const MAX_PER_SPECIES := 1200
## Petit étang = petits poissons. Un étang de cette taille (en unités d'eau,
## environ 3 400 cases) laisse les poissons atteindre leur taille normale.
const FULL_SIZE_UNITS := 60.0

## Croissance selon le mois (0 = janvier) : rien en hiver, maximale l'été.
const WARM_GROWTH := [0.0, 0.1, 0.4, 0.8, 1.0, 1.0, 1.0, 1.0, 0.8, 0.5, 0.2, 0.0]
const COLD_GROWTH := [0.6, 0.7, 0.9, 1.0, 0.8, 0.3, 0.0, 0.0, 0.4, 0.8, 0.8, 0.6]
## Activité des poissons (envie de mordre) selon le mois.
const ACTIVITY := [0.45, 0.5, 0.75, 0.95, 1.0, 1.0, 0.9, 0.85, 1.0, 0.9, 0.65, 0.5]

## fish[espèce] = tableau de poissons {l: longueur, m: taille adulte propre (en fraction de linf)}
## Un poisson aux gènes de géant (m >= 1,3) grandit deux fois plus vite et meurt moins souvent.
var fish: Dictionary = {}
var catchable: Dictionary = {}       # nombre de poissons assez grands pour mordre, par espèce
var records: Dictionary = {}         # plus gros poisson pris par espèce : {kg, cm, by, day}


func _init() -> void:
	for sp in ORDER:
		fish[sp] = []
		catchable[sp] = 0


# ------------------------------------------------------------------ outils
static func weight_g(sp: String, l: float) -> float:
	return SPECIES[sp].cond * l * l * l / 100.0


static func weight_text(g: float) -> String:
	if g < 1000.0:
		return "%d g" % int(round(g))
	var t := "%.1f kg" % (g / 1000.0)
	return t.replace(".", ",") if TranslationServer.get_locale().begins_with("fr") else t


static func is_legend(sp: String, l: float) -> bool:
	return l >= SPECIES[sp].linf * LEGEND_RATIO


static func can_buy(sp: String, adult: bool) -> bool:
	var info: Dictionary = SPECIES[sp]
	return (info.adult_price if adult else info.fry_price) > 0.0


## Crée un poisson de longueur l, avec sa taille adulte tirée au sort.
func _new_fish(sp: String, l: float) -> Dictionary:
	var m := clampf(randfn(1.0, 0.07), 0.85, 1.15)
	if randf() < LEGEND_CHANCE:
		m = randf_range(1.3, 1.5)
	var linf: float = SPECIES[sp].linf
	m = maxf(m, l / linf + 0.02)
	return {"l": l, "m": m}


## Ajoute un poisson déjà légendaire (pour la légende de l'étang de départ).
func add_legend(sp: String, ratio: float) -> void:
	var linf: float = SPECIES[sp].linf
	fish[sp].append({"l": linf * ratio, "m": ratio + 0.05})
	recount(sp)


func add_fish(sp: String, count: int, length: float, spread := 0.15) -> void:
	var arr: Array = fish[sp]
	for i in count:
		arr.append(_new_fish(sp, length * randf_range(1.0 - spread, 1.0 + spread)))
	recount(sp)


func count(sp: String) -> int:
	return fish[sp].size()


func total_count() -> int:
	var t := 0
	for sp in ORDER:
		t += fish[sp].size()
	return t


func recount(sp: String) -> void:
	var n := 0
	var min_len: float = SPECIES[sp].min_len
	for f in fish[sp]:
		if f.l >= min_len:
			n += 1
	catchable[sp] = n


func recount_all() -> void:
	for sp in ORDER:
		recount(sp)


func biomass_kg(peaceful_only := false) -> float:
	var g := 0.0
	for sp in ORDER:
		if peaceful_only and SPECIES[sp].get("pred", false):
			continue
		for f in fish[sp]:
			g += weight_g(sp, f.l)
	return g / 1000.0


## Statistiques d'une espèce pour l'interface : nombre, pêchables, taille moyenne, plus gros.
func stats(sp: String) -> Dictionary:
	var arr: Array = fish[sp]
	var s := {"count": arr.size(), "catchable": catchable[sp], "avg": 0.0, "max": 0.0, "adults": 0}
	var mature: float = SPECIES[sp].mature
	for f in arr:
		s.avg += f.l
		s.max = maxf(s.max, f.l)
		if mature > 0.0 and f.l >= mature:
			s.adults += 1
	if arr.size() > 0:
		s.avg /= arr.size()
	return s


## Fraction de la taille normale qu'une espèce peut atteindre dans cet étang.
## Les grandes espèces souffrent plus du manque de place que les petites.
static func size_scale(sp: String, units: float) -> float:
	var room := clampf(sqrt(units / FULL_SIZE_UNITS), 0.45, 1.0)
	var big := clampf(SPECIES[sp].linf / 100.0, 0.3, 1.0)
	return lerpf(1.0, room, big)


func food_capacity_kg(units: float, health: float, plants: int, aerators: int) -> float:
	var c := units * FOOD_KG_PER_UNIT * (0.5 + health / 100.0)
	c *= 1.0 + minf(plants, 30) * 0.01
	if aerators > 0:
		c *= 1.15
	return c


# ------------------------------------------------------------------ pêche
## Tire un poisson pêchable de l'espèce (au hasard). Renvoie son index, ou -1.
func pick_catchable(sp: String) -> int:
	var arr: Array = fish[sp]
	if catchable[sp] <= 0 or arr.is_empty():
		return -1
	var min_len: float = SPECIES[sp].min_len
	for i in 40:
		var j := randi() % arr.size()
		if arr[j].l >= min_len:
			return j
	for j in arr.size():
		if arr[j].l >= min_len:
			return j
	return -1


func remove_at(sp: String, i: int) -> void:
	var arr: Array = fish[sp]
	if i < 0 or i >= arr.size():
		return
	if arr[i].l >= SPECIES[sp].min_len:
		catchable[sp] = maxi(0, catchable[sp] - 1)
	arr[i] = arr[arr.size() - 1]
	arr.pop_back()


func note_record(sp: String, l: float, who: String, day: int) -> bool:
	var g := weight_g(sp, l)
	if not records.has(sp):
		records[sp] = {"g": g, "cm": l, "by": who, "day": day}
		return false              # la première prise d'une espèce n'est pas encore un « record »
	if g > records[sp].g:
		records[sp] = {"g": g, "cm": l, "by": who, "day": day}
		return true
	return false


# ------------------------------------------------------------------ la nuit
## Une nuit dans l'étang. Renvoie ce qui s'est passé : naissances, poissons
## mangés, morts, et des messages pour le bilan.
func simulate_night(month: int, first_day_of_month: bool, units: float, health: float,
		plants: int, aerators: int, cover: int) -> Dictionary:
	var out := {"born": {}, "eaten": {}, "died": {}, "events": [], "load": 0.0, "hungry": [],
		"no_adults": [], "crowded": []}
	units = maxf(units, 1.0)
	var capacity := food_capacity_kg(units, health, plants, aerators)
	var peaceful := biomass_kg(true)
	out.load = peaceful / maxf(capacity, 1.0)
	# Nourriture disponible pour les poissons non carnassiers
	var food := clampf(1.6 - out.load, 0.0, 1.0)

	# 1. Les carnassiers mangent (environ 1 % de leur poids par jour, moins en hiver)
	var preds_hungry := {}
	var temp_warm: float = WARM_GROWTH[month]
	var predator_food := {}       # espèce -> fraction des besoins satisfaite
	for sp in ORDER:
		if not SPECIES[sp].get("pred", false) or fish[sp].is_empty():
			continue
		var need := 0.0
		var max_prey := 0.0
		for f in fish[sp]:
			need += weight_g(sp, f.l) * 0.012 * (0.3 + temp_warm * 0.7)
			max_prey = maxf(max_prey, f.l * SPECIES[sp].prey_ratio)
		var got := _hunt(need, max_prey, sp, out.eaten)
		var ratio := clampf(got / maxf(need, 1.0), 0.0, 1.0)
		# Insectes, écrevisses et larves : de quoi grandir doucement même sans poissons
		predator_food[sp] = 0.4 + 0.6 * ratio
		if ratio < 0.25:
			preds_hungry[sp] = true

	# 2. Croissance et mortalité naturelle
	for sp in ORDER:
		var info: Dictionary = SPECIES[sp]
		var arr: Array = fish[sp]
		if arr.is_empty():
			continue
		var temp: float = COLD_GROWTH[month] if info.get("cold", false) else WARM_GROWTH[month]
		var f_food: float = predator_food.get(sp, 1.0) if info.get("pred", false) else food
		var rate: float = 1.0 - exp(-info.k * GROWTH_BOOST / DAYS_PER_YEAR)
		var mort: float = info.mort / DAYS_PER_YEAR
		if health < 30.0:
			mort += (0.01 if sp == "carassin" or sp == "tanche" else 0.03)
		if info.get("cold", false) and month >= 5 and month <= 7:
			mort += 0.06 if health < 70.0 else 0.03        # l'eau chaude tue les truites
		var starving: bool = info.get("pred", false) and preds_hungry.has(sp)
		if out.load > 1.4 and not info.get("pred", false):
			mort += (out.load - 1.4) * 0.03                # trop de poissons pour la nourriture
		var linf: float = info.linf * size_scale(sp, units)
		var died := 0
		var i := arr.size() - 1
		while i >= 0:
			var fsh: Dictionary = arr[i]
			# Les très vieux géants finissent par mourir
			var giant: bool = fsh.m >= 1.3
			var old_age := 0.004 if fsh.l > linf * fsh.m * 0.97 else 0.0
			# Un gros carnassier sans proies finit par dépérir
			var hunger := 0.008 if starving and fsh.l > linf * 0.4 else 0.0
			if randf() < (mort * 0.4 if giant else mort) + old_age + hunger:
				arr[i] = arr[arr.size() - 1]
				arr.pop_back()
				died += 1
			else:
				# Un poisson déjà trop grand pour cet étang ne rétrécit pas : il arrête de grandir
				fsh.l += maxf(0.0, linf * fsh.m - fsh.l) * rate * temp * f_food * (2.0 if giant else 1.0)
			i -= 1
		if died > 0:
			out.died[sp] = died

	# 3. Reproduction : une fois par an, au début du mois du frai
	if first_day_of_month:
		var cover_factor := clampf(0.35 + minf(plants, 20) * 0.03 + minf(cover, 60) * 0.006, 0.35, 1.2)
		var room := clampf(1.2 - out.load, 0.0, 1.0)
		var water := clampf(health / 80.0, 0.2, 1.0)
		for sp in ORDER:
			var info: Dictionary = SPECIES[sp]
			if info.mature <= 0.0 or info.spawn != month:
				continue
			var adults := 0
			for f in fish[sp]:
				if f.l >= info.mature:
					adults += 1
			if adults < 2:
				if fish[sp].size() > 0 and adults < 2:
					out.no_adults.append(sp)
				continue
			var young := int(adults * info.fecundity * cover_factor * room * water * randf_range(0.7, 1.3))
			young = mini(young, MAX_PER_SPECIES - fish[sp].size())
			if young > 0:
				var arr: Array = fish[sp]
				for k in young:
					arr.append(_new_fish(sp, randf_range(2.5, 4.5)))
				out.born[sp] = young
				pass
			elif room <= 0.0:
				out.crowded.append(sp)

	if out.load > 1.2:
		out.events.append(tr("The fish are short of food: they grow poorly."))
	for sp in preds_hungry:
		out.hungry.append(sp)
	recount_all()
	return out


## Les carnassiers d'une espèce chassent : ils mangent des poissons plus petits
## que `max_prey` (en cm), jusqu'à avoir mangé `need` grammes. Renvoie les grammes mangés.
func _hunt(need: float, max_prey: float, hunter: String, eaten: Dictionary) -> float:
	var got := 0.0
	var tries := 0
	var total := total_count()
	while got < need and tries < 400 and total > 0:
		tries += 1
		# Une proie au hasard parmi tous les poissons : les espèces nombreuses
		# sont plus souvent croisées que les rares
		var r := randi() % total
		var sp: String = ORDER[0]
		for s2 in ORDER:
			r -= fish[s2].size()
			if r < 0:
				sp = s2
				break
		var arr: Array = fish[sp]
		if arr.is_empty():
			continue
		var j := randi() % arr.size()
		var prey: Dictionary = arr[j]
		if prey.l > max_prey:
			continue
		# Les poissons de fond et les anguilles sont plus difficiles à attraper
		if SPECIES[sp].group != "blanc" and randf() < 0.6:
			continue
		if sp == hunter and randf() < 0.7:
			continue                # le cannibalisme reste rare
		got += weight_g(sp, prey.l)
		arr[j] = arr[arr.size() - 1]
		arr.pop_back()
		total -= 1
		eaten[sp] = eaten.get(sp, 0) + 1
	return got
