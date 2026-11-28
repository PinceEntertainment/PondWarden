extends Node
## État global de la partie (chargé automatiquement sous le nom « Game »).
##
## Argent, calendrier, prix fixés par le joueur, employés, stock de poissons,
## santé de l'étang, avis des pêcheurs, déblocages, bilans et historique.
## Toutes les valeurs d'équilibrage sont regroupées en haut du fichier pour
## être faciles à modifier pendant les tests (grille indicative du concept).

signal stats_changed
signal day_ended(report: Dictionary)
signal day_started
signal notify(text: String, color: Color)
signal review_added(review: Dictionary)
signal unlocked(key: String)

# ------------------------------------------------------------------ temps
const DAY_START_HOUR := 6.0
const DAY_END_HOUR := 22.0
const LAST_ARRIVAL_HOUR := 18.0
const SECONDS_PER_HOUR := 6.0       # secondes réelles par heure de jeu, à vitesse x1
const DAYS_PER_MONTH := 4           # une boucle = une journée, 4 journées = un mois
const MONTHS_PER_YEAR := 12         # 48 journées = une saison de pêche
const MONTH_NAMES := ["Janvier", "Février", "Mars", "Avril", "Mai", "Juin", "Juillet", "Août",
	"Septembre", "Octobre", "Novembre", "Décembre"]

# ------------------------------------------------------------------ argent
const START_MONEY := 2000
const DAILY_UPKEEP := 20            # entretien courant fixe, par journée

## Prix fixés par le jeu pour les constructions.
const COSTS := {
	"dig": 1, "fill": 1,
	"ponton": 200, "plant": 15, "aerator": 400,
	"bench": 40, "bin": 30, "boutique": 800, "buvette": 1500,
}

## Amendes (encaissées seulement si le garde-pêche constate l'infraction).
const FINES := {"sans_licence": 150, "sur_prise": 50, "protegee": 150}
const FINE_NAMES := {"sans_licence": "pêche sans licence", "sur_prise": "prise excessive",
	"protegee": "espèce protégée gardée"}

## Employés : salaire par journée.
const STAFF := {
	"garde": {"name": "Garde-pêche", "wage": 70,
		"desc": "Fait des rondes, contrôle licences et prises, dresse les amendes."},
	"agent": {"name": "Agent d'entretien", "wage": 60,
		"desc": "Ramasse les déchets : la santé de l'étang remonte chaque nuit."},
	"accueil": {"name": "Accueil", "wage": 50,
		"desc": "Vend les licences. Sans lui, des clients repartent et l'attente agace."},
}

## Emprunt bancaire proposé quand la trésorerie est basse.
const LOAN_AMOUNT := 1000
const LOAN_DAILY := 110             # remboursé en 10 journées (1 100 € au total)
const LOAN_DAYS := 10

## Une « unité d'eau » regroupe plusieurs cases d'eau. Les capacités des
## espèces sont données par unité d'eau (l'étang de départ en compte ~57).
const CELLS_PER_UNIT := 56.0

## Les espèces du prototype.
##  price    : prix d'achat d'un alevin (0 = ne s'achète pas)
##  batch    : nombre d'alevins achetés par clic
##  repro    : croissance par journée quand il reste de la place
##  capacity : nombre de poissons qu'une unité d'eau peut nourrir
##  value    : plaisir procuré au pêcheur quand il en prend un
##  catch    : facilité à être pris (par poisson)
##  protected: doit être relâché (amende si gardé)
const SPECIES := {
	"gardon": {"name": "Gardon", "price": 1, "batch": 20, "repro": 0.10, "capacity": 6.0,
		"value": 1.0, "catch": 1.0, "protected": false},
	"tanche": {"name": "Tanche", "price": 4, "batch": 5, "repro": 0.05, "capacity": 1.5,
		"value": 2.0, "catch": 0.9, "protected": false},
	"perche": {"name": "Perche", "price": 3, "batch": 5, "repro": 0.06, "capacity": 1.2,
		"value": 2.0, "catch": 1.3, "protected": false},
	"carpe": {"name": "Carpe", "price": 15, "batch": 1, "repro": 0.03, "capacity": 0.6,
		"value": 5.0, "catch": 0.7, "protected": false},
	"anguille": {"name": "Anguille", "price": 0, "batch": 0, "repro": 0.04, "capacity": 0.15,
		"value": 3.0, "catch": 0.6, "protected": true},
}
const SPECIES_ORDER := ["gardon", "tanche", "perche", "carpe", "anguille"]

## Déblocages selon la note de l'étang (atteinte au moins une fois, avec
## assez d'avis pour être fiable).
const MIN_REVIEWS_FOR_UNLOCK := 8
const UNLOCKS := [
	{"key": "boutique", "stars": 3.0, "text": "Boutique d'appâts (construction)"},
	{"key": "tanche", "stars": 3.0, "text": "Alevins de tanche"},
	{"key": "buvette", "stars": 3.5, "text": "Buvette (construction)"},
	{"key": "aerator", "stars": 3.5, "text": "Aérateur (construction)"},
	{"key": "competitrice", "stars": 4.0, "text": "Sophie la compétitrice devient une habituée"},
	{"key": "renommee", "stars": 4.5, "text": "Étang réputé : +30 % de visiteurs"},
]

# ------------------------------------------------------------------ état
var money: int = START_MONEY
var day: int = 1
var hour: float = DAY_START_HOUR
var speed: int = 1                  # 0 = pause, sinon 1, 2 ou 4
var day_running: bool = true
var health: float = 75.0            # santé de l'étang, de 0 à 100
var stock: Dictionary = {"gardon": 80.0, "tanche": 0.0, "perche": 8.0, "carpe": 4.0, "anguille": 3.0}

## Prix fixés par le joueur
var prices := {"nokill": 8, "kill": 15, "buvette": 3, "boutique": 5}
var kill_quota: int = 3             # poissons gardés par pêcheur avec la licence kill
var staff := {"garde": false, "agent": false, "accueil": true}

var loan_days_left: int = 0
var unlocked_keys: Dictionary = {}

# Fournis par la carte (main.gd)
var water_tiles: int = 0
var plants: int = 0
var aerators: int = 0
var benches: int = 0
var bins: int = 0
var has_buvette: bool = false
var has_boutique: bool = false
var fishers_present: int = 0
var pontons: int = 0

var reviews: Array = []             # dernières notes (1 à 5), pour la note de l'étang
var review_log: Array = []          # derniers avis complets, le plus récent en premier
var report: Dictionary = {}         # bilan de la journée en cours
var history: Array = []             # bilans des journées passées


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


# ------------------------------------------------------------------ calendrier
func month_index(d: int = day) -> int:            # 0 à 11
	return int((d - 1) / DAYS_PER_MONTH) % MONTHS_PER_YEAR


func year(d: int = day) -> int:
	return int((d - 1) / (DAYS_PER_MONTH * MONTHS_PER_YEAR)) + 1


func day_in_month(d: int = day) -> int:
	return (d - 1) % DAYS_PER_MONTH + 1


func season(d: int = day) -> String:
	var m := month_index(d)
	return ["Hiver", "Hiver", "Printemps", "Printemps", "Printemps", "Été", "Été", "Été",
		"Automne", "Automne", "Automne", "Hiver"][m]


func date_text(d: int = day) -> String:
	return "%s, jour %d/%d · An %d" % [MONTH_NAMES[month_index(d)], day_in_month(d), DAYS_PER_MONTH, year(d)]


# ------------------------------------------------------------------ argent
func can_afford(amount: int) -> bool:
	return money >= amount


## Toute dépense passe par ici, avec une catégorie pour les bilans.
func spend(amount: int, category: String) -> void:
	money -= amount
	report.expenses[category] = report.expenses.get(category, 0) + amount
	stats_changed.emit()


## Toute recette passe par ici, avec une catégorie pour les bilans.
func earn(amount: int, category: String) -> void:
	money += amount
	report.income[category] = report.income.get(category, 0) + amount
	stats_changed.emit()


func take_loan() -> bool:
	if loan_days_left > 0:
		notify.emit("Un emprunt est déjà en cours.", Color(1, 0.6, 0.5))
		return false
	earn(LOAN_AMOUNT, "emprunt")
	loan_days_left = LOAN_DAYS
	notify.emit("La banque vous prête %d €." % LOAN_AMOUNT, Color(0.7, 1, 0.7))
	return true


func set_staff(role: String, hired: bool) -> void:
	staff[role] = hired
	stats_changed.emit()


func wages_per_day() -> int:
	var t := 0
	for r in staff:
		if staff[r]:
			t += STAFF[r].wage
	return t


# ------------------------------------------------------------------ poissons
func water_units() -> float:
	return water_tiles / CELLS_PER_UNIT


func total_fish() -> float:
	var t := 0.0
	for sp in SPECIES_ORDER:
		t += stock[sp]
	return t


func can_buy_species(sp: String) -> bool:
	if SPECIES[sp].price <= 0:
		return false
	if sp == "tanche":
		return is_unlocked("tanche")
	return true


func buy_fish(sp: String) -> bool:
	var info: Dictionary = SPECIES[sp]
	if not can_buy_species(sp):
		return false
	var cost: int = info.price * info.batch
	if not can_afford(cost):
		notify.emit("Pas assez d'argent pour rempoissonner.", Color(1, 0.5, 0.4))
		return false
	spend(cost, "alevins")
	stock[sp] += info.batch
	stats_changed.emit()
	return true


## Un pêcheur tente sa chance pendant `hours` heures de jeu.
## Renvoie l'espèce prise, ou "" si rien n'a mordu.
func try_catch(hours: float) -> String:
	if water_tiles <= 0:
		return ""
	var density := total_fish() / water_units()
	# Probabilité de touche par heure : dépend du nombre de poissons par unité
	# d'eau et de la santé de l'eau.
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
	report.catches += 1
	if kept:
		report.kept += 1
		stock[sp] = maxf(0.0, stock[sp] - 1.0)
	stats_changed.emit()


# ------------------------------------------------------------------ avis et note
## Note de l'étang : uniquement la moyenne des avis des derniers clients.
func reputation() -> float:
	if reviews.is_empty():
		return 3.0
	var s := 0.0
	for r in reviews:
		s += r
	return s / reviews.size()


## review : {name, stars, comment, technique, day, hour, details}
func add_review(review: Dictionary) -> void:
	review.day = day
	review.hour = hour
	reviews.append(review.stars)
	if reviews.size() > 30:
		reviews.pop_front()
	review_log.push_front(review)
	if review_log.size() > 60:
		review_log.pop_back()
	report.reviews.append(review.stars)
	review_added.emit(review)
	_check_unlocks()
	stats_changed.emit()


func is_unlocked(key: String) -> bool:
	return unlocked_keys.has(key)


func unlock_info(key: String) -> Dictionary:
	for u in UNLOCKS:
		if u.key == key:
			return u
	return {}


func _check_unlocks() -> void:
	if reviews.size() < MIN_REVIEWS_FOR_UNLOCK:
		return
	var rep := reputation()
	for u in UNLOCKS:
		if rep >= u.stars and not unlocked_keys.has(u.key):
			unlocked_keys[u.key] = day
			notify.emit("Débloqué (%.1f étoiles) : %s" % [u.stars, u.text], Color(1, 0.9, 0.4))
			unlocked.emit(u.key)


## Nombre moyen de pêcheurs qui veulent venir par heure de jeu.
## Dépend de la note, et d'un prix de licence raisonnable.
func arrival_rate() -> float:
	var cheapest := mini(prices.nokill, prices.kill)
	var price_factor := clampf(1.7 - cheapest / 14.0, 0.05, 1.6)
	var rep_factor := pow(reputation() / 3.0, 1.5)
	var bonus := 1.3 if is_unlocked("renommee") else 1.0
	return 1.4 * price_factor * rep_factor * bonus


## Un pêcheur laisse quelques déchets en repartant. Les poubelles en limitent la quantité.
func litter(amount: float) -> void:
	var reduction := minf(bins * 0.15, 0.6)
	health = clampf(health - amount * (1.0 - reduction), 0.0, 100.0)
	stats_changed.emit()


func add_fine(kind: String) -> int:
	var amount: int = FINES[kind]
	earn(amount, "amendes")
	report.fines_list.append(kind)
	return amount


# ------------------------------------------------------------------ journée
func _reset_report() -> void:
	report = {
		"income": {}, "expenses": {},
		"clients": 0, "lost": 0, "lost_price": 0, "lost_queue": 0,
		"licenses": {"nokill": 0, "kill": 0, "none": 0},
		"catches": 0, "kept": 0, "poached": 0, "reviews": [], "regulars": [],
		"fines_list": [],
		"stock_start": stock.duplicate(), "health_start": health,
		"money_start": money,
	}


func total(d: Dictionary) -> int:
	var t := 0
	for k in d:
		t += d[k]
	return t


func end_day() -> void:
	day_running = false
	# Salaires, entretien courant, remboursement d'emprunt
	for r in staff:
		if staff[r]:
			spend(STAFF[r].wage, "salaire_" + r)
	spend(DAILY_UPKEEP, "entretien")
	if loan_days_left > 0:
		spend(LOAN_DAILY, "remboursement")
		loan_days_left -= 1
	_simulate_ecology()
	report.day = day
	report.stock_end = stock.duplicate()
	report.health_end = health
	report.money_end = money
	report.rating = reputation()
	report.income_total = total(report.income)
	report.expenses_total = total(report.expenses)
	history.append(report)
	if day % DAYS_PER_MONTH == 0:
		report.month_summary = summarize(history.slice(-DAYS_PER_MONTH))
		report.month_summary.title = "Bilan du mois : %s, an %d" % [MONTH_NAMES[month_index()], year()]
	if day % (DAYS_PER_MONTH * MONTHS_PER_YEAR) == 0:
		report.year_summary = summarize(history.slice(-DAYS_PER_MONTH * MONTHS_PER_YEAR))
		report.year_summary.title = "Bilan de la saison de pêche %d" % year()
	day_ended.emit(report)


## Additionne plusieurs bilans journaliers (pour les bilans mensuels et annuels).
func summarize(days: Array) -> Dictionary:
	var s := {"income": {}, "expenses": {}, "clients": 0, "lost": 0, "catches": 0, "kept": 0,
		"fines": 0, "days": days.size(), "rating_start": 3.0, "rating_end": 3.0,
		"health_start": 0.0, "health_end": 0.0, "money_start": 0, "money_end": 0}
	if days.is_empty():
		return s
	for d in days:
		for k in d.income:
			s.income[k] = s.income.get(k, 0) + d.income[k]
		for k in d.expenses:
			s.expenses[k] = s.expenses.get(k, 0) + d.expenses[k]
		s.clients += d.clients
		s.lost += d.lost
		s.catches += d.catches
		s.kept += d.kept
		s.fines += d.fines_list.size()
	s.rating_start = days[0].get("rating_start", days[0].rating)
	s.rating_end = days[-1].rating
	s.health_start = days[0].health_start
	s.health_end = days[-1].health_end
	s.money_start = days[0].money_start
	s.money_end = days[-1].money_end
	s.income_total = total(s.income)
	s.expenses_total = total(s.expenses)
	return s


func start_next_day() -> void:
	day += 1
	hour = DAY_START_HOUR
	_reset_report()
	report.rating_start = reputation()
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
		load += stock[sp] / (SPECIES[sp].capacity * w) / SPECIES_ORDER.size() * 4.0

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
	if staff.agent:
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

	if money < 0 and loan_days_left == 0:
		events.append("Trésorerie négative : la banque propose un emprunt (menu Gestion > Finances).")
	report.events = events
	stats_changed.emit()
