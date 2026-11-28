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
const SECONDS_PER_HOUR := 8.0       # secondes réelles par heure de jeu, à vitesse x1 (journée ≈ 2 min)
const DAYS_PER_MONTH := 4           # une boucle = une journée, 4 journées = un mois
const MONTHS_PER_YEAR := 12         # 48 journées = une saison de pêche
const START_MONTH := 2              # la partie commence en mars, à l'ouverture
const MONTH_NAMES := ["January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December"]

# ------------------------------------------------------------------ argent
const START_MONEY := 2000
const DAILY_UPKEEP := 20            # entretien courant fixe, par journée

## Prix fixés par le jeu pour les constructions.
## Ce que rapporte chaque déchet ramassé (consigne des canettes et bouteilles, ferraille...).
const TRASH_REWARD := 4
const COSTS := {
	"dig": 1, "fill": 1,
	"ponton": 200, "plant": 15, "aerator": 400,
	"bench": 40, "bin": 30, "boutique": 800, "buvette": 1500,
}

## Amendes (encaissées seulement si le garde-pêche constate l'infraction).
const FINES := {"sans_licence": 150, "sur_prise": 50, "protegee": 150, "maille": 80}
const FINE_NAMES := {"sans_licence": "fishing without a license", "sur_prise": "keeping too many fish",
	"protegee": "keeping a protected species", "maille": "keeping an undersized fish"}

## Employés : salaire par journée.
const STAFF := {
	"garde": {"name": "Warden", "wage": 70,
		"desc": "Patrols, checks licenses and catches, hands out fines."},
	"agent": {"name": "Groundskeeper", "wage": 60,
		"desc": "Picks up litter: the pond's health goes up every night."},
	"accueil": {"name": "Reception", "wage": 50,
		"desc": "Sells licenses. Without one, some anglers leave and waiting annoys them."},
}

## Emprunt bancaire proposé quand la trésorerie est basse.
const LOAN_AMOUNT := 1000
const LOAN_DAILY := 110             # remboursé en 10 journées (1 100 € au total)
const LOAN_DAYS := 10

## Une « unité d'eau » regroupe plusieurs cases d'eau (l'étang de départ en compte ~57).
const CELLS_PER_UNIT := 56.0

## Les espèces et leur biologie sont décrites dans pond.gd.
const Pond := preload("res://scripts/pond.gd")
const I18n := preload("res://scripts/i18n.gd")
const SPECIES: Dictionary = Pond.SPECIES
const SPECIES_ORDER: Array = Pond.ORDER

## Déblocages selon la note de l'étang (atteinte au moins une fois, avec
## assez d'avis pour être fiable).
const MIN_REVIEWS_FOR_UNLOCK := 8
const UNLOCKS := [
	{"key": "boutique", "stars": 3.0, "text": "Bait shop (building)"},
	{"key": "brochet", "stars": 3.0, "text": "Pike at the fish farm"},
	{"key": "truite", "stars": 3.0, "text": "Rainbow trout at the fish farm"},
	{"key": "buvette", "stars": 3.5, "text": "Snack bar (building)"},
	{"key": "aerator", "stars": 3.5, "text": "Aerator (building)"},
	{"key": "sandre", "stars": 3.5, "text": "Zander and black bass at the fish farm"},
	{"key": "competitrice", "stars": 4.0, "text": "Sophie the competitor becomes a regular"},
	{"key": "esturgeon", "stars": 4.0, "text": "Sturgeon at the fish farm"},
	{"key": "silure", "stars": 4.5, "text": "Catfish at the fish farm"},
	{"key": "renommee", "stars": 4.5, "text": "Famous pond: +30% visitors"},
]
## Espèces qui demandent un déblocage (sinon elles sont en vente dès le début).
const SPECIES_UNLOCK := {"brochet": "brochet", "truite": "truite", "sandre": "sandre",
	"blackbass": "sandre", "esturgeon": "esturgeon", "silure": "silure"}

## Envie de venir pêcher selon le mois (0 = janvier).
const SEASON_DEMAND := [0.4, 0.5, 0.85, 1.0, 1.1, 1.2, 1.3, 1.3, 1.05, 0.85, 0.55, 0.4]
## Répartition des arrivées dans la journée (de 6 h à 17 h) : pic le matin, reprise l'après-midi.
const HOURLY_PROFILE := [1.6, 1.8, 1.5, 1.1, 0.8, 0.6, 0.5, 0.8, 1.1, 1.0, 0.8, 0.5]
## Pêcheurs par journée pour un étang à 3 étoiles, en été, avec des prix normaux.
const BASE_DAILY_VISITORS := 14.0

# ------------------------------------------------------------------ état
var money: int = START_MONEY
var day: int = 1
var hour: float = DAY_START_HOUR
var speed: int = 1                  # 0 = pause, sinon 1, 2 ou 4
var day_running: bool = true
var health: float = 40.0            # santé de l'étang, de 0 à 100 (l'étang racheté est négligé)
var pond = Pond.new()
var stock: Dictionary = {}          # nombre de poissons par espèce (mis à jour depuis pond)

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
var cover: int = 0                  # touffes de roseaux (abri pour les jeunes poissons)
var has_buvette: bool = false
var has_boutique: bool = false
var fishers_present: int = 0
var pontons: int = 0

var trash_count: int = 0           # déchets sur les berges (fournis par la carte)
## Études piscicoles : ce que le joueur sait de ses poissons.
const SURVEYS := {
	"quick": {"name": "Quick survey", "desc": "A few nets for one night: shows the common species and a rough count.",
		"cost": 80, "error": 0.4},
	"full": {"name": "Full inventory", "desc": "Electrofishing by experts: every species, count, average and biggest size.",
		"cost": 300, "error": 0.12},
}
var survey: Dictionary = {}         # dernière étude : {day, level, data: {sp: {n, avg, max}}, load}
var known: Dictionary = {}          # espèces déjà vues au bout d'une ligne : sp -> jour

var reviews: Array = []             # dernières notes (1 à 5), pour la note de l'étang
var review_log: Array = []          # derniers avis complets, le plus récent en premier
var report: Dictionary = {}         # bilan de la journée en cours
var history: Array = []             # bilans des journées passées


func _ready() -> void:
	I18n.setup()
	_sync_stock()
	_reset_report()


## Chance qu'une espèce vive dans l'étang racheté, et nombre par unité d'eau (min, max).
const WILD_POND := {
	"gardon": [1.0, 4.0, 9.0], "rotengle": [0.6, 1.0, 4.0], "ablette": [0.5, 1.0, 5.0],
	"breme": [0.45, 0.3, 1.2], "carassin": [0.5, 0.5, 2.5], "tanche": [0.4, 0.2, 0.8],
	"carpe": [0.65, 0.1, 0.5], "perche": [0.7, 0.4, 1.5], "brochet": [0.35, 0.05, 0.15],
	"sandre": [0.12, 0.05, 0.15], "blackbass": [0.08, 0.1, 0.3], "silure": [0.06, 0.03, 0.06],
	"anguille": [0.5, 0.1, 0.25],
}


## Peuple l'étang de départ au hasard : le joueur ne sait pas ce qu'il contient.
## Appelé par la carte une fois l'étang creusé (on connaît alors sa taille).
func init_pond() -> void:
	var units := water_units()
	for sp in WILD_POND:
		var w: Array = WILD_POND[sp]
		if randf() > w[0]:
			continue
		var n := maxi(1, int(round(units * randf_range(w[1], w[2]))))
		var info: Dictionary = SPECIES[sp]
		var cap: float = info.linf * Pond.size_scale(sp, units)
		# Un mélange de jeunes et d'adultes de tailles variées
		for k in n:
			var l := randf_range(info.fry_len, cap * 0.95)
			pond.add_fish(sp, 1, l, 0.0)
	pond.recount_all()
	_sync_stock()
	report.stock_start = stock.duplicate()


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
func month_index(d: int = day) -> int:            # 0 = janvier
	return (int((d - 1) / DAYS_PER_MONTH) + START_MONTH) % MONTHS_PER_YEAR


func year(d: int = day) -> int:                   # une année de jeu va de mars à février
	return int((d - 1) / (DAYS_PER_MONTH * MONTHS_PER_YEAR)) + 1


func day_in_month(d: int = day) -> int:
	return (d - 1) % DAYS_PER_MONTH + 1


func season(d: int = day) -> String:
	var m := month_index(d)
	return [tr("Winter"), tr("Winter"), tr("Spring"), tr("Spring"), tr("Spring"), tr("Summer"), tr("Summer"), tr("Summer"),
		tr("Autumn"), tr("Autumn"), tr("Autumn"), tr("Winter")][m]


func date_text(d: int = day) -> String:
	return tr("%s, day %d/%d · Year %d") % [tr(MONTH_NAMES[month_index(d)]), day_in_month(d), DAYS_PER_MONTH, year(d)]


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
		notify.emit(tr("A loan is already running."), Color(1, 0.6, 0.5))
		return false
	earn(LOAN_AMOUNT, "emprunt")
	loan_days_left = LOAN_DAYS
	notify.emit(tr("The bank lends you $%d.") % LOAN_AMOUNT, Color(0.7, 1, 0.7))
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


func _sync_stock() -> void:
	for sp in SPECIES_ORDER:
		stock[sp] = float(pond.count(sp))


func total_fish() -> float:
	return float(pond.total_count())


func species_unlocked(sp: String) -> bool:
	return not SPECIES_UNLOCK.has(sp) or is_unlocked(SPECIES_UNLOCK[sp])


func can_buy_species(sp: String, adult := false) -> bool:
	return Pond.can_buy(sp, adult) and species_unlocked(sp)


func fish_price(sp: String, adult: bool, n: int) -> int:
	var info: Dictionary = SPECIES[sp]
	var unit: float = info.adult_price if adult else info.fry_price
	return int(ceil(unit * n - 0.001))


## Achat chez le pisciculteur : `n` poissons, alevins ou adultes.
func buy_fish(sp: String, n: int, adult: bool) -> bool:
	if n <= 0 or not can_buy_species(sp, adult):
		return false
	var cost := fish_price(sp, adult, n)
	if not can_afford(cost):
		notify.emit(tr("Not enough money for this purchase."), Color(1, 0.5, 0.4))
		return false
	spend(cost, "alevins")
	var info: Dictionary = SPECIES[sp]
	pond.add_fish(sp, n, info.adult_len if adult else info.fry_len)
	report.stocked[sp] = report.stocked.get(sp, 0) + n
	_sync_stock()
	notify.emit(tr("%d %s (%s) released into the pond ($%d).") % [n, tr(info.name).to_lower(),
		tr("adults") if adult else tr("fry"), cost], Color(0.7, 0.9, 1))
	stats_changed.emit()
	return true


## Un pêcheur tente sa chance pendant `hours` heures de jeu. `target` donne,
## par espèce, l'attirance de sa technique (appâts, leurres...).
## Renvoie {} si rien n'a mordu, sinon {sp, l, i} : l'espèce, la longueur et l'index du poisson.
func try_catch(hours: float, target: Dictionary) -> Dictionary:
	if water_tiles <= 0:
		return {}
	var weights := {}
	var sum := 0.0
	for sp in SPECIES_ORDER:
		var w: float = pond.catchable[sp] * SPECIES[sp].catch * target.get(sp, 0.2)
		weights[sp] = w
		sum += w
	if sum <= 0.0:
		return {}
	# Probabilité de touche par heure : selon la densité de poissons qui
	# intéressent cette technique, la santé de l'eau et la saison.
	var density := sum / water_units()
	var per_hour := clampf(0.1 + density * 0.3, 0.0, 1.4) * (0.4 + health / 166.0)
	per_hour *= Pond.ACTIVITY[month_index()]
	if randf() > per_hour * hours:
		return {}
	var r := randf() * sum
	var pick: String = SPECIES_ORDER[0]
	for sp in SPECIES_ORDER:
		r -= weights[sp]
		if r <= 0.0:
			pick = sp
			break
	var i: int = pond.pick_catchable(pick)
	if i < 0:
		return {}
	return {"sp": pick, "l": pond.fish[pick][i].l, "i": i}


## Le poisson pris est gardé (retiré de l'étang) ou relâché.
## Commande une étude piscicole. Le résultat est une estimation, pas le compte exact.
func do_survey(level: String) -> bool:
	var info: Dictionary = SURVEYS[level]
	if not can_afford(info.cost):
		notify.emit(tr("Not enough money for this survey."), Color(1, 0.5, 0.4))
		return false
	spend(info.cost, "etude")
	var data := {}
	for sp in SPECIES_ORDER:
		var st: Dictionary = pond.stats(sp)
		if st.count == 0:
			continue
		# Une espèce rare peut passer entre les mailles du filet
		var detect := 1.0 - exp(-st.count / (12.0 if level == "quick" else 2.0))
		if randf() > detect:
			continue
		var est := float(st.count) * randf_range(1.0 - info.error, 1.0 + info.error)
		var entry := {"n": maxi(1, int(round(est)))}
		if level == "full":
			entry.avg = st.avg
			entry.max = st.max
		data[sp] = entry
		if not known.has(sp):
			known[sp] = day
	var units := maxf(water_units(), 1.0)
	survey = {"day": day, "level": level, "data": data,
		"load": pond.biomass_kg(true) / maxf(pond.food_capacity_kg(units, health, plants, aerators), 1.0)}
	notify.emit(tr("Survey done: %d species found. See Management > Pond.") % data.size(), Color(0.7, 0.9, 1))
	stats_changed.emit()
	return true


## Estimation du nombre de poissons d'une espèce : -1 si inconnu.
func estimate(sp: String) -> int:
	if survey.is_empty() or not survey.data.has(sp):
		return -1
	return survey.data[sp].n


func register_catch(c: Dictionary, kept: bool, who: String) -> Dictionary:
	report.catches += 1
	if not known.has(c.sp):
		known[c.sp] = day
	var res := {"record": false, "legend": Pond.is_legend(c.sp, c.l)}
	res.record = pond.note_record(c.sp, c.l, who, day)
	if res.legend:
		report.legends.append({"sp": c.sp, "l": c.l, "by": who})
	if kept:
		report.kept += 1
		# L'index a pu changer si un autre poisson a été retiré entre-temps
		var arr: Array = pond.fish[c.sp]
		var i: int = c.i
		if i >= arr.size() or absf(arr[i].l - c.l) > 0.001:
			i = -1
			for j in arr.size():
				if absf(arr[j].l - c.l) < 0.001:
					i = j
					break
		pond.remove_at(c.sp, i)
		_sync_stock()
	stats_changed.emit()
	return res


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
			notify.emit(tr("Unlocked (%.1f stars): %s") % [u.stars, tr(u.text)], Color(1, 0.9, 0.4))
			unlocked.emit(u.key)


## Nombre de pêcheurs attendus sur la journée : selon la note, le prix de la
## licence la moins chère et la saison.
func expected_daily_visitors(d: int = day) -> float:
	var cheapest := mini(prices.nokill, prices.kill)
	var price_factor := clampf(1.7 - cheapest / 14.0, 0.05, 1.6)
	var rep_factor := pow(reputation() / 3.0, 1.5)
	var bonus := 1.3 if is_unlocked("renommee") else 1.0
	return BASE_DAILY_VISITORS * price_factor * rep_factor * bonus * SEASON_DEMAND[month_index(d)]


## Pêcheurs qui arrivent par heure de jeu, à l'heure actuelle.
func arrival_rate() -> float:
	var h := int(hour - DAY_START_HOUR)
	if h < 0 or h >= HOURLY_PROFILE.size():
		return 0.0
	var sum := 0.0
	for x in HOURLY_PROFILE:
		sum += x
	return expected_daily_visitors() * HOURLY_PROFILE[h] / sum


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
		"fines_list": [], "legends": [], "stocked": {},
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
		report.month_summary.title = tr("Month report: %s, year %d") % [tr(MONTH_NAMES[month_index()]), year()]
	if day % (DAYS_PER_MONTH * MONTHS_PER_YEAR) == 0:
		report.year_summary = summarize(history.slice(-DAYS_PER_MONTH * MONTHS_PER_YEAR))
		report.year_summary.title = tr("Fishing season report %d") % year()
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


## Évolution de l'étang pendant la nuit : croissance, prédation, reproduction, santé.
func _simulate_ecology() -> void:
	var next_day := day + 1
	var first := day_in_month(next_day) == 1
	var night: Dictionary = pond.simulate_night(month_index(next_day), first, water_units(), health,
		plants, aerators, cover)
	_sync_stock()
	# On ne parle que des espèces que le joueur connaît déjà
	var events: Array = night.events.duplicate()
	for sp in night.born:
		if known.has(sp):
			events.append(tr("The %s spawned this spring.") % tr(SPECIES[sp].name).to_lower())
	for sp in night.crowded:
		if known.has(sp):
			events.append(tr("%s: the pond is overcrowded, no young survived.") % tr(SPECIES[sp].name))
	for sp in night.hungry:
		if known.has(sp):
			events.append(tr("Not enough fish to hunt for the %s.") % tr(SPECIES[sp].name).to_lower())
	report.born = night.born
	report.eaten = night.eaten
	report.died = night.died
	report.load = night.load

	# Santé de l'eau
	var change := 1.0
	if staff.agent:
		change += 9.0
	# Les déchets laissés sur les berges salissent l'eau
	change -= minf(trash_count, 60) * 0.05
	change += minf(plants, 24) * 0.2
	if aerators > 0:
		change += 4.0
	if night.load > 1.2:
		change -= (night.load - 1.2) * 10.0
		events.append(tr("Too many fish for the available food: the water is getting worse."))
	# Les carpes fouillent la vase et troublent l'eau
	var carp_kg := 0.0
	for f in pond.fish.carpe:
		carp_kg += Pond.weight_g("carpe", f.l) / 1000.0
	change -= clampf(carp_kg / maxf(water_units(), 1.0) - 2.0, 0.0, 3.0)
	health = clampf(health + change, 0.0, 100.0)
	if health < 30.0:
		events.append(tr("Water in bad shape: some fish died."))
	var month := month_index(next_day)
	if month == 5 and first and pond.count("truite") > 0:
		events.append(tr("Summer is coming: the trout suffer in the warm water."))

	if money < 0 and loan_days_left == 0:
		events.append(tr("Negative balance: the bank offers a loan (Management > Finances)."))
	report.events = events
	stats_changed.emit()
