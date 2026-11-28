extends Node
## État global de la partie (chargé automatiquement sous le nom « Game »).
##
## Contient l'argent, le temps, le stock de poissons, la santé de l'étang,
## la note des clients et le bilan de la journée en cours.
## Toutes les valeurs d'équilibrage sont regroupées ici pour être faciles
## à modifier pendant les tests.

signal stats_changed
signal day_ended(report: Dictionary)
signal day_started
signal notify(text: String, color: Color)

# ------------------------------------------------------------------ réglages
const START_MONEY := 2000
const DAY_START_HOUR := 6.0
const DAY_END_HOUR := 22.0
const LAST_ARRIVAL_HOUR := 18.0
const SECONDS_PER_HOUR := 6.0       # secondes réelles par heure de jeu, à vitesse x1
const DAILY_UPKEEP := 20            # entretien courant fixe, par journée
const CLEANER_WAGE := 60            # salaire de l'agent d'entretien, par journée
const DEFAULT_LICENSE := 10
const KEEP_CHANCE := 0.35           # chance qu'un pêcheur garde un poisson pris

const COSTS := {
	"dig": 1,
	"fill": 1,
	"ponton": 150,
	"plant": 15,
	"aerator": 400,
}

## Une « unité d'eau » regroupe plusieurs cases d'eau. Les capacités des
## espèces sont données par unité d'eau (l'étang de départ en compte ~57).
const CELLS_PER_UNIT := 56.0

## Les espèces du prototype.
##  price    : prix d'achat d'un poisson pour rempoissonner
##  batch    : nombre de poissons achetés par clic
##  repro    : croissance par journée quand il reste de la place
##  capacity : nombre de poissons qu'une unité d'eau peut nourrir
##  value    : plaisir procuré au pêcheur quand il en prend un
##  catch    : facilité à être pris (par poisson)
const SPECIES := {
	"gardon": {"name": "Gardon", "price": 1, "batch": 20, "repro": 0.10, "capacity": 6.0,
		"value": 1.0, "catch": 1.0},
	"tanche": {"name": "Tanche", "price": 4, "batch": 5, "repro": 0.05, "capacity": 1.5,
		"value": 2.0, "catch": 0.9},
	"perche": {"name": "Perche", "price": 3, "batch": 5, "repro": 0.06, "capacity": 1.2,
		"value": 2.0, "catch": 1.3},
	"carpe": {"name": "Carpe", "price": 15, "batch": 1, "repro": 0.03, "capacity": 0.6,
		"value": 5.0, "catch": 0.7},
}
const SPECIES_ORDER := ["gardon", "tanche", "perche", "carpe"]

# ------------------------------------------------------------------ état
var money: int = START_MONEY
var day: int = 1
var hour: float = DAY_START_HOUR
var speed: int = 1                  # 0 = pause, sinon 1, 2 ou 4
var day_running: bool = true
var license_price: int = DEFAULT_LICENSE
var health: float = 75.0            # santé de l'étang, de 0 à 100
var stock: Dictionary = {"gardon": 80.0, "tanche": 0.0, "perche": 8.0, "carpe": 4.0}
var cleaner_hired: bool = false

# Fournis par la carte (main.gd)
var water_tiles: int = 0
var plants: int = 0
var aerators: int = 0
var fishers_present: int = 0
var pontons: int = 0

var reviews: Array = []             # dernières notes des clients (1 à 5)
var report: Dictionary = {}


func _ready() -> void:
	_reset_report()


func _process(delta: float) -> void:
	if not day_running or speed == 0:
		return
	hour += delta * speed / SECONDS_PER_HOUR
	if hour >= DAY_END_HOUR:
		hour = DAY_END_HOUR
		end_day()


## Temps de jeu écoulé, en tenant compte de la pause et de l'accélération.
func game_delta(delta: float) -> float:
	if not day_running:
		return 0.0
	return delta * speed


func set_speed(s: int) -> void:
	speed = s
	stats_changed.emit()


# ------------------------------------------------------------------ argent
func can_afford(amount: int) -> bool:
	return money >= amount


func spend(amount: int, category: String) -> void:
	money -= amount
	report[category] = report.get(category, 0) + amount
	stats_changed.emit()


func earn(amount: int, category: String) -> void:
	money += amount
	report[category] = report.get(category, 0) + amount
	stats_changed.emit()


# ------------------------------------------------------------------ poissons
func water_units() -> float:
	return water_tiles / CELLS_PER_UNIT


func total_fish() -> float:
	var t := 0.0
	for sp in SPECIES_ORDER:
		t += stock[sp]
	return t


func buy_fish(sp: String) -> bool:
	var info: Dictionary = SPECIES[sp]
	var cost: int = info.price * info.batch
	if not can_afford(cost):
		notify.emit("Pas assez d'argent pour rempoissonner.", Color(1, 0.5, 0.4))
		return false
	spend(cost, "stocking")
	stock[sp] += info.batch
	stats_changed.emit()
	return true


## Un pêcheur tente sa chance pendant `hours` heures de jeu.
## Renvoie l'espèce prise, ou "" si rien n'a mordu.
func try_catch(hours: float) -> String:
	if water_tiles <= 0:
		return ""
	var density := total_fish() / water_units()
	# Probabilité de touche par heure : dépend du nombre de poissons par case
	# et de la santé de l'eau.
	var per_hour := clampf(0.12 + density * 0.35, 0.0, 1.5) * (0.4 + health / 166.0)
	if randf() > per_hour * hours:
		return ""
	var weights := {}
	var sum := 0.0
	for sp in SPECIES_ORDER:
		var w: float = stock[sp] * SPECIES[sp].catch
		weights[sp] = w
		sum += w
	if sum < 1.0:
		return ""
	var r := randf() * sum
	for sp in SPECIES_ORDER:
		r -= weights[sp]
		if r <= 0.0:
			return sp
	return SPECIES_ORDER[0]


func register_catch(sp: String, kept: bool) -> void:
	report.catches = report.get("catches", 0) + 1
	if kept:
		report.kept = report.get("kept", 0) + 1
		stock[sp] = maxf(0.0, stock[sp] - 1.0)
	stats_changed.emit()


# ------------------------------------------------------------------ clients
func reputation() -> float:
	if reviews.is_empty():
		return 3.0
	var s := 0.0
	for r in reviews:
		s += r
	return s / reviews.size()


func add_review(stars: float) -> void:
	reviews.append(stars)
	if reviews.size() > 25:
		reviews.pop_front()
	report.reviews = report.get("reviews", []) + [stars]
	stats_changed.emit()


## Nombre moyen de pêcheurs qui veulent venir par heure de jeu.
func arrival_rate() -> float:
	var price_factor := clampf(1.7 - license_price / 14.0, 0.05, 1.6)
	var rep_factor := pow(reputation() / 3.0, 1.5)
	return 1.4 * price_factor * rep_factor


## Un pêcheur dépose quelques déchets en repartant.
func litter(amount: float) -> void:
	health = clampf(health - amount, 0.0, 100.0)
	stats_changed.emit()


# ------------------------------------------------------------------ journée
func _reset_report() -> void:
	report = {
		"licenses": 0, "clients": 0, "lost": 0, "catches": 0, "kept": 0,
		"stocking": 0, "build": 0, "refund": 0, "reviews": [],
		"stock_start": stock.duplicate(), "health_start": health,
		"money_start": money,
	}


func end_day() -> void:
	day_running = false
	# Salaires et entretien
	if cleaner_hired:
		spend(CLEANER_WAGE, "wages")
	spend(DAILY_UPKEEP, "upkeep")
	_simulate_ecology()
	report.day = day
	report.stock_end = stock.duplicate()
	report.health_end = health
	report.money_end = money
	day_ended.emit(report)


func start_next_day() -> void:
	day += 1
	hour = DAY_START_HOUR
	_reset_report()
	day_running = true
	day_started.emit()
	stats_changed.emit()


## Évolution de l'étang pendant la nuit : reproduction, prédation, santé.
func _simulate_ecology() -> void:
	var events: Array = []
	var w := maxf(water_units(), 1.0)
	var health_factor := 0.4 + health / 100.0 * 0.8

	# Charge totale : somme des poissons rapportée à ce que l'étang peut nourrir
	var load := 0.0
	for sp in SPECIES_ORDER:
		load += stock[sp] / (SPECIES[sp].capacity * w)

	# Reproduction (croissance logistique, ralentie si l'étang est plein)
	for sp in SPECIES_ORDER:
		var n: float = stock[sp]
		if n < 2.0:
			continue
		var growth: float = n * SPECIES[sp].repro * health_factor * (1.0 - load)
		stock[sp] = maxf(0.0, n + growth)

	# Les perches mangent des gardons
	var perch: float = stock.perche
	if perch > 0.0:
		var eaten := minf(stock.gardon * 0.4, perch * 0.5)
		stock.gardon -= eaten
		if stock.gardon < perch * 1.5:
			stock.perche *= 0.9
			events.append("Les perches manquent de gardons à manger.")

	# Santé de l'eau
	var change := 1.0
	if cleaner_hired:
		change += 9.0
	change += minf(plants, 24) * 0.2
	if aerators > 0:
		change += 4.0
	if load > 1.2:
		change -= (load - 1.2) * 10.0
		events.append("Trop de poissons : l'eau se dégrade.")
	health = clampf(health + change, 0.0, 100.0)

	if health < 30.0:
		for sp in SPECIES_ORDER:
			var loss := 0.03 if sp == "tanche" else 0.10
			stock[sp] *= (1.0 - loss)
		events.append("Eau en mauvais état : des poissons sont morts.")

	report.events = events
	stats_changed.emit()
