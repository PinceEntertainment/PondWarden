extends CanvasLayer
## Interface : barre de ressources, barre de construction, fenêtre de gestion
## (prix, alevins, employés, finances, avis, objectifs), bilans et messages.

var main: Node2D

var money_label: Label
var day_label: Label
var health_bar: ProgressBar
var health_label: Label
var rep_label: Label
var clients_label: Label
var speed_buttons := {}
var tool_buttons := {}
var hint_label: Label
var notif_box: VBoxContainer
var report_panel: PanelContainer
var report_text: RichTextLabel
var help_panel: PanelContainer

var manage_panel: PanelContainer
var tabs: TabContainer
var price_labels := {}
var price_info: Label
var stock_rows := {}
var staff_checks := {}
var finance_text: RichTextLabel
var loan_button: Button
var reviews_text: RichTextLabel
var goals_text: RichTextLabel
var pond_text: RichTextLabel
var price_feedback := {}
var buy_adult := false           # onglet Alevins : acheter des alevins ou des adultes
var buy_qty := {}                # quantité choisie par espèce
var size_buttons := {}
var fisher_panel: PanelContainer
var fisher_text: RichTextLabel
var fisher_target: Node2D = null
var fisher_last := ""            # dernière fiche affichée (gardée quand le pêcheur part)
var refresh_timer := 0.0

const Pond := preload("res://scripts/pond.gd")
## Onglets de la fenêtre de gestion
enum TAB { PRIX, ALEVINS, ETANG, EMPLOYES, FINANCES, AVIS, OBJECTIFS }

## Outils de la barre du bas : identifiant, nom, description.
const TOOLS := [
	["observe", "Observer", "Regarder l'étang (clic droit ou Échap pour revenir ici)"],
	["dig", "Creuser", "Agrandir l'étang depuis la berge (glisser pour creuser plusieurs cases)"],
	["fill", "Remblayer", "Reboucher des cases d'eau (glisser pour en reboucher plusieurs)"],
	["ponton", "Ponton", "Un poste de pêche pour un pêcheur, sur la berge"],
	["plant", "Plantes", "Plantes aquatiques : améliorent la santé de l'eau chaque nuit"],
	["aerator", "Aérateur", "Oxygène l'eau : gros bonus de santé chaque nuit"],
	["bench", "Banc", "Confort : les pêcheurs proches sont plus satisfaits"],
	["bin", "Poubelle", "Chaque poubelle réduit les déchets laissés par les pêcheurs (jusqu'à -60 %)"],
	["boutique", "Boutique d'appâts", "Vend des appâts près de l'accueil (prix dans Gestion) et améliore le confort"],
	["buvette", "Buvette", "Vend des boissons pendant la pêche (prix dans Gestion) et améliore le confort"],
	["demolish", "Démolir", "Retire une construction (50 % remboursés)"],
]

## Noms affichés des postes de recettes et de dépenses.
const CATEGORY_NAMES := {
	"licence_nokill": "Licences no kill", "licence_kill": "Licences kill", "buvette": "Buvette",
	"boutique": "Boutique d'appâts", "amendes": "Amendes", "demolition": "Démolitions remboursées",
	"emprunt": "Emprunt bancaire",
	"construction": "Constructions", "alevins": "Alevins", "salaire_garde": "Salaire garde-pêche",
	"salaire_agent": "Salaire agent d'entretien", "salaire_accueil": "Salaire accueil",
	"entretien": "Entretien courant", "remboursement": "Remboursement d'emprunt",
}
const GREEN := "#9be38f"
const RED := "#f0a08a"
const GOLD := "#f0d08a"


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)

	_build_top_bar(root)
	_build_toolbar(root)
	_build_manage_panel(root)
	_build_fisher_panel(root)
	_build_report_panel(root)
	_build_help_panel(root)

	notif_box = VBoxContainer.new()
	notif_box.position = Vector2(6, 26)
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notif_box)

	Game.stats_changed.connect(_refresh)
	Game.notify.connect(show_notification)
	Game.unlocked.connect(func(_k): _refresh_tools())
	_refresh()
	_refresh_tools()
	update_tool_hint()


# ------------------------------------------------------------------ thème
func _panel_style(bg: Color, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0 else 0)
	sb.set_content_margin_all(4)
	return sb


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 10
	th.set_stylebox("panel", "PanelContainer", _panel_style(Color(0.10, 0.15, 0.22, 1.0), Color(0.25, 0.35, 0.45)))
	var btn := _panel_style(Color(0.16, 0.23, 0.32), Color(0.28, 0.38, 0.5))
	btn.set_content_margin_all(3)
	var hover := _panel_style(Color(0.22, 0.31, 0.42), Color(0.45, 0.6, 0.75))
	hover.set_content_margin_all(3)
	var pressed := _panel_style(Color(0.18, 0.36, 0.26), Color(0.45, 0.85, 0.5))
	pressed.set_content_margin_all(3)
	var disabled := _panel_style(Color(0.12, 0.14, 0.18), Color(0.2, 0.22, 0.26))
	disabled.set_content_margin_all(3)
	th.set_stylebox("normal", "Button", btn)
	th.set_stylebox("hover", "Button", hover)
	th.set_stylebox("pressed", "Button", pressed)
	th.set_stylebox("hover_pressed", "Button", pressed)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("disabled", "Button", disabled)
	th.set_color("font_color", "Label", Color(0.93, 0.93, 0.88))
	th.set_color("font_color", "Button", Color(0.93, 0.93, 0.88))
	th.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.55))
	th.set_constant("separation", "HBoxContainer", 4)
	th.set_constant("separation", "VBoxContainer", 3)
	var bar_bg := _panel_style(Color(0.08, 0.1, 0.12), Color(0.25, 0.3, 0.35))
	bar_bg.set_content_margin_all(0)
	var bar_fill := _panel_style(Color(0.35, 0.78, 0.45))
	bar_fill.set_content_margin_all(0)
	th.set_stylebox("background", "ProgressBar", bar_bg)
	th.set_stylebox("fill", "ProgressBar", bar_fill)
	var tab_sel := _panel_style(Color(0.18, 0.27, 0.38), Color(0.45, 0.6, 0.75))
	tab_sel.set_content_margin_all(3)
	var tab_un := _panel_style(Color(0.12, 0.17, 0.24), Color(0.25, 0.35, 0.45))
	tab_un.set_content_margin_all(3)
	th.set_stylebox("tab_selected", "TabContainer", tab_sel)
	th.set_stylebox("tab_unselected", "TabContainer", tab_un)
	th.set_stylebox("tab_hovered", "TabContainer", hover)
	th.set_stylebox("panel", "TabContainer", _panel_style(Color(0.12, 0.17, 0.24, 0.6)))
	th.set_font_size("font_size", "TabContainer", 9)
	return th


func _icon(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/sprites/icon_%s.png" % name)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(16, 16)
	return t


func _label(text: String = "", size: int = 10) -> Label:
	var l := Label.new()
	l.text = text
	if size != 10:
		l.add_theme_font_size_override("font_size", size)
	return l


func _small_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 9)
	b.pressed.connect(cb)
	return b


func _rich(size: int = 9) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.scroll_active = true
	rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", size)
	rt.add_theme_font_size_override("bold_font_size", size + 1)
	rt.add_theme_font_size_override("table_font_size", size)
	return rt


func _stars_bb(stars: float) -> String:
	var t := ""
	for i in 5:
		var full := stars >= i + 0.5
		t += "[img]res://assets/sprites/%s.png[/img]" % ("star_full" if full else "star_empty")
	return t


# ------------------------------------------------------------------ barre du haut
func _build_top_bar(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0, 22)
	var sb := _panel_style(Color(0.09, 0.13, 0.19, 0.95))
	sb.set_content_margin_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	bar.add_theme_stylebox_override("panel", sb)
	root.add_child(bar)
	var hb := HBoxContainer.new()
	bar.add_child(hb)

	hb.add_child(_icon("coin"))
	money_label = _label()
	money_label.custom_minimum_size.x = 50
	hb.add_child(money_label)

	hb.add_child(_icon("health"))
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(40, 8)
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_bar.show_percentage = false
	health_bar.tooltip_text = "Santé de l'étang"
	hb.add_child(health_bar)
	health_label = _label()
	health_label.custom_minimum_size.x = 28
	hb.add_child(health_label)

	hb.add_child(_icon("star"))
	rep_label = _label()
	rep_label.custom_minimum_size.x = 30
	rep_label.tooltip_text = "Note de l'étang : moyenne des avis des 30 derniers pêcheurs"
	rep_label.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(rep_label)

	hb.add_child(_icon("person"))
	clients_label = _label()
	clients_label.tooltip_text = "Pêcheurs présents / nombre de pontons"
	clients_label.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(clients_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	day_label = _label("", 9)
	hb.add_child(day_label)

	for s in [[0, "II"], [1, "x1"], [2, "x2"], [4, "x4"]]:
		var b := Button.new()
		b.text = s[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(20, 0)
		b.add_theme_font_size_override("font_size", 9)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Pause (Espace)" if s[0] == 0 else "Vitesse %s (touche %d)" % [s[1], [0, 1, 2, 0, 3][s[0]]]
		b.pressed.connect(func(): Game.set_speed(s[0]))
		hb.add_child(b)
		speed_buttons[s[0]] = b


# ------------------------------------------------------------------ barre de construction
func _build_toolbar(root: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	vb.offset_bottom = -3
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vb)

	var hint_panel := PanelContainer.new()
	hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hint_panel)
	hint_label = _label("", 9)
	hint_panel.add_child(hint_label)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	panel.add_child(hb)
	for t in TOOLS:
		var b := Button.new()
		b.icon = load("res://assets/sprites/icon_%s.png" % t[0])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(24, 24)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(func(): main.set_tool(t[0]))
		# Au survol, la barre d'aide décrit l'outil tout de suite (sans attendre l'infobulle)
		b.mouse_entered.connect(func(): _hover_hint(_tool_label(t) + " : " + t[2]
			+ (_lock_text(t[0]) if b.disabled else "")))
		b.mouse_exited.connect(update_tool_hint)
		hb.add_child(b)
		tool_buttons[t[0]] = b
	hb.add_child(VSeparator.new())
	for m in [["manage", "Gestion", "Gestion de l'étang : prix, alevins, poissons, employés (touche G)", TAB.PRIX],
			["fish", "", "Les poissons de l'étang : espèces, tailles, nourriture, records", TAB.ETANG],
			["finance", "", "Finances et bilans", TAB.FINANCES],
			["reviews", "", "Avis des pêcheurs", TAB.AVIS]]:
		var mb := Button.new()
		mb.icon = load("res://assets/sprites/icon_%s.png" % m[0])
		mb.text = m[1]
		mb.add_theme_font_size_override("font_size", 9)
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(24, 24)
		mb.tooltip_text = m[2]
		mb.pressed.connect(func(): open_manage(m[3]))
		mb.mouse_entered.connect(func(): _hover_hint(m[2]))
		mb.mouse_exited.connect(update_tool_hint)
		hb.add_child(mb)


func _hover_hint(text: String) -> void:
	hint_label.text = text


func _lock_text(key: String) -> String:
	var info: Dictionary = Game.unlock_info(key)
	return "" if info.is_empty() else " (débloqué à %.1f étoiles)" % info.stars


func _tool_label(t: Array) -> String:
	var cost: int = Game.COSTS.get(t[0], 0)
	return t[1] if cost == 0 else "%s (%d €)" % [t[1], cost]


## Met à jour les infobulles et grise les outils pas encore débloqués.
func _refresh_tools() -> void:
	for t in TOOLS:
		var b: Button = tool_buttons[t[0]]
		var info: Dictionary = Game.unlock_info(t[0])
		var locked := info.size() > 0 and not Game.is_unlocked(t[0])
		b.disabled = locked
		b.tooltip_text = _tool_label(t) + " : " + t[2]
		if locked:
			b.tooltip_text += "\nDébloqué quand l'étang atteint %.1f étoiles." % info.stars


func update_tool_hint() -> void:
	if hint_label == null:
		return
	for k in tool_buttons:
		tool_buttons[k].button_pressed = (k == main.tool)
	var text := ""
	for t in TOOLS:
		if t[0] == main.tool:
			text = _tool_label(t) + " : " + t[2]
	if main.tool != "observe" and main.in_map(main.hover_cell):
		var reason: String = main.check_tool(main.hover_cell)
		if reason != "":
			text = reason
	elif main.tool == "observe" and main.in_map(main.hover_cell):
		text = _describe_cell(main.hover_cell)
	hint_label.text = text


func _describe_cell(c: Vector2i) -> String:
	if main.in_accueil(c):
		return "Accueil : les pêcheurs y achètent leur licence" + ("" if Game.staff.accueil else " (personne pour les servir !)")
	if main.occ.has(c):
		var a: Vector2i = main.object_at(c)
		match main.objects[a]:
			"ponton":
				for f in main.fisher_root.get_children():
					if f.spot == a:
						return f.describe()
				return "Ponton libre"
			"plant":
				return "Plantes aquatiques"
			"aerator":
				return "Aérateur"
			"bench":
				return "Banc"
			"bin":
				return "Poubelle"
			"boutique":
				return "Boutique d'appâts : %d € l'achat" % Game.prices.boutique
			"buvette":
				return "Buvette : %d € la boisson" % Game.prices.buvette
	if main.is_water(c):
		return "Eau : environ %d poissons dans l'étang (%d cases)" % [int(Game.total_fish()), Game.water_tiles]
	if main.tile(c) == main.T.TREE:
		return "Arbres et buissons"
	if main.tile(c) == main.T.PATH:
		return "Chemin : les pêcheurs le préfèrent pour se déplacer"
	if main.is_bank(c):
		return "Berge : on peut y poser un ponton"
	return "Clique sur un pêcheur pour voir sa fiche, ou choisis un outil dans la barre du bas"


# ------------------------------------------------------------------ fenêtre de gestion
func _build_manage_panel(root: Control) -> void:
	manage_panel = PanelContainer.new()
	manage_panel.set_anchors_preset(Control.PRESET_CENTER)
	manage_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	manage_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	manage_panel.offset_top = -150
	manage_panel.offset_bottom = 124
	manage_panel.offset_left = -270
	manage_panel.offset_right = 270
	manage_panel.visible = false
	root.add_child(manage_panel)
	var vb := VBoxContainer.new()
	manage_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label("GESTION DE L'ÉTANG", 10)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var hint := _label("Échap pour fermer  ", 8)
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	head.add_child(hint)
	head.add_child(_small_button(" X ", func(): manage_panel.visible = false))

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(tabs)
	_build_prices_tab()
	_build_fish_tab()
	_build_pond_tab()
	_build_staff_tab()
	_build_finance_tab()
	_build_reviews_tab()
	_build_goals_tab()
	tabs.tab_changed.connect(func(_t): _refresh_manage())
	var icons := ["coin", "fish", "health", "person", "finance", "reviews", "star"]
	for i in icons.size():
		tabs.set_tab_icon(i, load("res://assets/sprites/icon_%s.png" % icons[i]))


func open_manage(tab: int) -> void:
	if manage_panel.visible and tabs.current_tab == tab:
		manage_panel.visible = false
		return
	manage_panel.visible = true
	tabs.current_tab = tab
	_refresh()
	_refresh_manage()


## Ferme la fenêtre ouverte la plus « haute ». Renvoie false s'il n'y en avait pas.
func close_top_panel() -> bool:
	if help_panel.visible or report_panel.visible:
		return false
	if manage_panel.visible:
		manage_panel.visible = false
		return true
	if fisher_panel.visible:
		main.select_fisher(null)
		return true
	return false


func _tab(name: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.name = name
	tabs.add_child(vb)
	return vb


func _build_prices_tab() -> void:
	var vb := _tab("Prix")
	vb.add_child(_note("C'est toi qui fixes les prix. Trop cher : des pêcheurs repartent ou laissent une mauvaise note. Pas assez cher : tu perds de l'argent."))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 4)
	vb.add_child(grid)
	for p in [["nokill", "Licence no kill (tout est relâché)"], ["kill", "Licence kill (garde le quota)"],
			["quota", "Quota de la licence kill"], ["buvette", "Boisson à la buvette"],
			["boutique", "Appâts à la boutique"]]:
		var l := _label(p[1], 9)
		l.custom_minimum_size.x = 170
		grid.add_child(l)
		grid.add_child(_small_button(" -5 ", func(): _change_price(p[0], -5)))
		grid.add_child(_small_button(" -1 ", func(): _change_price(p[0], -1)))
		var v := _label("", 10)
		v.custom_minimum_size.x = 44
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(v)
		price_labels[p[0]] = v
		grid.add_child(_small_button(" +1 ", func(): _change_price(p[0], 1)))
		grid.add_child(_small_button(" +5 ", func(): _change_price(p[0], 5)))
		var fb := _label("", 9)
		fb.custom_minimum_size.x = 150
		grid.add_child(fb)
		price_feedback[p[0]] = fb
	vb.add_child(HSeparator.new())
	price_info = _label("", 9)
	price_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	price_info.custom_minimum_size.x = 500
	vb.add_child(price_info)


func _note(text: String) -> Label:
	var l := _label(text, 9)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 500
	l.add_theme_color_override("font_color", Color(0.72, 0.77, 0.82))
	return l


func _change_price(key: String, d: int) -> void:
	if key == "quota":
		Game.kill_quota = clampi(Game.kill_quota + d, 0, 20)
	else:
		Game.prices[key] = clampi(Game.prices[key] + d, 0, 99)
	_refresh()


## Ce que les clients pensent d'un prix : texte et couleur.
func _price_opinion(key: String) -> Array:
	if key == "quota":
		var q := Game.kill_quota
		if q == 0:
			return ["licence kill sans intérêt", RED]
		return ["généreux" if q >= 6 else ("normal" if q >= 2 else "très strict"), "#c8d0d8"]
	var p: int = Game.prices[key]
	# Prix de référence : ce que le client moyen trouve « cher » (budget moyen pour la licence)
	var ref := 18.0 if key == "nokill" or key == "kill" else (7.0 if key == "buvette" else 11.0)
	var r := p / ref
	if p == 0:
		return ["gratuit !", GOLD]
	if r < 0.4:
		return ["bon marché", GREEN]
	if r < 0.65:
		return ["correct", GREEN]
	if r < 0.9:
		return ["un peu cher", GOLD]
	if r < 1.3:
		return ["cher : des clients renoncent", RED]
	return ["beaucoup trop cher", RED]


func _build_fish_tab() -> void:
	var vb := _tab("Alevins")
	vb.add_child(_note("Le pisciculteur vend des alevins (pas chers, mais il faut attendre qu'ils grandissent) ou des adultes (prêts à être pêchés). Choisis le nombre, puis Acheter."))
	var top := HBoxContainer.new()
	vb.add_child(top)
	top.add_child(_label("Acheter des :", 9))
	for opt in [[false, "Alevins"], [true, "Adultes"]]:
		var b := Button.new()
		b.text = opt[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 9)
		b.pressed.connect(func(): buy_adult = opt[0]; _refresh())
		top.add_child(b)
		size_buttons[opt[0]] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 1)
	scroll.add_child(list)
	# En-tête des colonnes
	var header := HBoxContainer.new()
	list.add_child(header)
	for col in [["", 18], ["Espèce", 80], ["Dans l'eau", 50], ["Prix · taille", 84], ["Quantité", 0]]:
		var hl := _label(col[0], 8)
		hl.custom_minimum_size.x = col[1]
		hl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.75))
		header.add_child(hl)
	for sp in Game.SPECIES_ORDER:
		var info: Dictionary = Game.SPECIES[sp]
		buy_qty[sp] = 50 if info.fry_price < 1.0 else (10 if info.fry_price < 5.0 else 1)
		var row := HBoxContainer.new()
		row.tooltip_text = info.desc
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(row)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/sprites/fish_%s.png" % sp)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(18, 12)
		row.add_child(ic)
		var name_l := _label(info.name, 9)
		name_l.custom_minimum_size.x = 80
		name_l.tooltip_text = info.desc
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		var have := _label("", 9)
		have.custom_minimum_size.x = 50
		row.add_child(have)
		var unit := _label("", 9)
		unit.custom_minimum_size.x = 84
		row.add_child(unit)
		var steps := HBoxContainer.new()
		steps.add_theme_constant_override("separation", 1)
		row.add_child(steps)
		for d in [-10, -1]:
			steps.add_child(_small_button("%d" % d, func(): _change_qty(sp, d)))
		var q := _label("", 10)
		q.custom_minimum_size.x = 30
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		steps.add_child(q)
		for d in [1, 10, 100]:
			steps.add_child(_small_button("+%d" % d, func(): _change_qty(sp, d)))
		var b := _small_button("", func(): Game.buy_fish(sp, buy_qty[sp], buy_adult))
		b.custom_minimum_size.x = 92
		row.add_child(b)
		var note := _label("", 8)
		note.add_theme_color_override("font_color", Color(0.65, 0.7, 0.75))
		row.add_child(note)
		stock_rows[sp] = {"have": have, "unit": unit, "qty": q, "button": b, "note": note, "row": row}


func _change_qty(sp: String, d: int) -> void:
	var q: int = buy_qty[sp]
	# Depuis 1, les boutons +10 et +100 donnent un compte rond
	if d >= 10 and q == 1:
		q = d
	else:
		q += d
	buy_qty[sp] = clampi(q, 1, 1000)
	_refresh()


func _build_pond_tab() -> void:
	var vb := _tab("Étang")
	pond_text = _rich(9)
	vb.add_child(pond_text)


func _build_staff_tab() -> void:
	var vb := _tab("Employés")
	vb.add_child(_label("Les salaires sont payés à la fin de chaque journée.", 8))
	for role in Game.STAFF:
		var info: Dictionary = Game.STAFF[role]
		var cb := CheckButton.new()
		cb.text = "%s : %d € par jour" % [info.name, info.wage]
		cb.add_theme_font_size_override("font_size", 9)
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = Game.staff[role]
		cb.toggled.connect(func(on): Game.set_staff(role, on))
		vb.add_child(cb)
		staff_checks[role] = cb
		var d := _label("      " + info.desc, 8)
		d.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
		vb.add_child(d)


func _build_finance_tab() -> void:
	var vb := _tab("Finances")
	finance_text = _rich(8)
	vb.add_child(finance_text)
	loan_button = _small_button("Emprunter %d € (remboursé %d € par jour pendant %d jours)" % [
		Game.LOAN_AMOUNT, Game.LOAN_DAILY, Game.LOAN_DAYS], func(): Game.take_loan(); _refresh_manage())
	vb.add_child(loan_button)


func _build_reviews_tab() -> void:
	var vb := _tab("Avis")
	reviews_text = _rich(8)
	vb.add_child(reviews_text)


func _build_goals_tab() -> void:
	var vb := _tab("Objectifs")
	goals_text = _rich(9)
	vb.add_child(goals_text)


func _lines_bb(d: Dictionary, color: String, sign: String) -> String:
	var t := ""
	var keys := d.keys()
	keys.sort()
	for k in keys:
		t += "    %s : [color=%s]%s%d €[/color]\n" % [CATEGORY_NAMES.get(k, k), color, sign, d[k]]
	if keys.is_empty():
		t += "    -\n"
	return t


func _refresh_manage() -> void:
	if not manage_panel.visible:
		return
	match tabs.current_tab:
		TAB.ETANG:
			_refresh_pond()
		TAB.FINANCES:
			_refresh_finance()
		TAB.AVIS:
			_refresh_reviews()
		TAB.OBJECTIFS:
			_refresh_goals()


func _refresh_finance() -> void:
	var r: Dictionary = Game.report
	var t := "[b]Aujourd'hui (jour %d)[/b]\n" % Game.day
	t += "  [color=%s]Recettes : +%d €[/color]\n" % [GREEN, Game.total(r.income)]
	t += _lines_bb(r.income, GREEN, "+")
	t += "  [color=%s]Dépenses : -%d €[/color]" % [RED, Game.total(r.expenses)]
	if Game.day_running:
		t += " (+ salaires %d € et entretien %d € ce soir)" % [Game.wages_per_day(), Game.DAILY_UPKEEP]
	t += "\n"
	t += _lines_bb(r.expenses, RED, "-")
	if Game.loan_days_left > 0:
		t += "  Emprunt en cours : encore %d jours à %d €\n" % [Game.loan_days_left, Game.LOAN_DAILY]
	t += "\n[b]Historique des journées[/b]\n"
	if Game.history.is_empty():
		t += "  Aucune journée terminée pour l'instant.\n"
	else:
		t += "[table=6][cell][b]Jour  [/b][/cell][cell][b]Recettes  [/b][/cell][cell][b]Dépenses  [/b][/cell][cell][b]Résultat  [/b][/cell][cell][b]Pêcheurs  [/b][/cell][cell][b]Note[/b][/cell]"
		for i in range(Game.history.size() - 1, maxi(-1, Game.history.size() - 13), -1):
			var d: Dictionary = Game.history[i]
			var res: int = d.income_total - d.expenses_total
			t += "[cell]%d[/cell][cell][color=%s]+%d[/color][/cell][cell][color=%s]-%d[/color][/cell][cell][color=%s]%+d[/color][/cell][cell]%d[/cell][cell]%.1f[/cell]" % [
				d.day, GREEN, d.income_total, RED, d.expenses_total, GREEN if res >= 0 else RED, res, d.clients, d.rating]
		t += "[/table]\n"
	# Mois terminés
	var months := []
	for d in Game.history:
		if d.has("month_summary"):
			months.append(d.month_summary)
	if months.size() > 0:
		t += "\n[b]Mois terminés[/b]\n[table=5][cell][b]Mois  [/b][/cell][cell][b]Recettes  [/b][/cell][cell][b]Dépenses  [/b][/cell][cell][b]Résultat  [/b][/cell][cell][b]Note[/b][/cell]"
		for m in months:
			var res: int = m.income_total - m.expenses_total
			t += "[cell]%s[/cell][cell]+%d[/cell][cell]-%d[/cell][cell][color=%s]%+d[/color][/cell][cell]%.1f → %.1f[/cell]" % [
				m.title.replace("Bilan du mois : ", ""), m.income_total, m.expenses_total, GREEN if res >= 0 else RED, res,
				m.rating_start, m.rating_end]
		t += "[/table]\n"
	finance_text.text = t
	loan_button.disabled = Game.loan_days_left > 0


func _refresh_pond() -> void:
	var pond = Game.pond
	var units := maxf(Game.water_units(), 1.0)
	var cap: float = pond.food_capacity_kg(units, Game.health, Game.plants, Game.aerators)
	var peaceful: float = pond.biomass_kg(true)
	var load := peaceful / maxf(cap, 1.0)
	var load_col := GREEN if load < 1.0 else (GOLD if load < 1.3 else RED)
	var t := "[b]L'étang : %d poissons, %s au total[/b]   [color=#a0a8b0]%s · eau %d %%[/color]\n" % [
		pond.total_count(), Pond.weight_text(pond.biomass_kg() * 1000.0), Game.season(), int(Game.health)]
	t += "Nourriture des poissons non carnassiers : [color=%s]%d %% utilisée[/color] (%s sur %s possibles). " % [
		load_col, int(load * 100), Pond.weight_text(peaceful * 1000.0), Pond.weight_text(cap * 1000.0)]
	t += "[color=#a0a8b0]Au-delà de 100 %, les poissons grandissent mal et l'eau se dégrade. Plantes, aérateur et santé de l'eau augmentent la nourriture.[/color]\n"
	t += "[table=7][cell][b]Espèce  [/b][/cell][cell][b]Nombre  [/b][/cell][cell][b]Pêchables  [/b][/cell][cell][b]Adultes  [/b][/cell][cell][b]Taille moy.  [/b][/cell][cell][b]Plus gros  [/b][/cell][cell][b]Frai[/b][/cell]"
	for sp in Game.SPECIES_ORDER:
		var st: Dictionary = pond.stats(sp)
		var info: Dictionary = Game.SPECIES[sp]
		if st.count == 0 and not Game.can_buy_species(sp):
			continue
		var col := "#e8e8e0" if st.count > 0 else "#707880"
		var big := "-"
		if st.count > 0:
			big = "%d cm" % int(st.max)
			if Pond.is_legend(sp, st.max):
				big = "[color=%s]%d cm ★[/color]" % [GOLD, int(st.max)]
		var spawn: String = "ne se reproduit pas" if info.mature <= 0.0 else Game.MONTH_NAMES[info.spawn].to_lower()
		t += "[cell][color=%s]%s%s[/color]  [/cell][cell]%d[/cell][cell]%d[/cell][cell]%s[/cell][cell]%s[/cell][cell]%s[/cell][cell][color=#a0a8b0]%s[/color][/cell]" % [
			col, info.name, " (C)" if info.get("pred", false) else "", st.count, st.catchable,
			("%d" % st.adults) if info.mature > 0.0 else "-",
			("%d cm" % int(st.avg)) if st.count > 0 else "-", big, spawn]
	t += "[/table]\n[color=#a0a8b0](C) = carnassier : il mange les poissons plus petits que lui. ★ = taille légendaire.[/color]\n"
	if not Game.history.is_empty():
		var last: Dictionary = Game.history[-1]
		var parts := []
		for k in [["born", "nés"], ["eaten", "mangés par les carnassiers"], ["died", "morts naturellement"]]:
			var n := 0
			for sp in last.get(k[0], {}):
				n += last[k[0]][sp]
			if n > 0:
				parts.append("%d %s" % [n, k[1]])
		if parts.size() > 0:
			t += "Dernière nuit : %s.\n" % ", ".join(parts)
	t += "\n[b]Records de l'étang[/b] (plus gros poissons pris)\n"
	if pond.records.is_empty():
		t += "  Aucun pour l'instant.\n"
	for sp in Game.SPECIES_ORDER:
		if pond.records.has(sp):
			var r: Dictionary = pond.records[sp]
			t += "  %s : %d cm, %s, par %s (jour %d)%s\n" % [Game.SPECIES[sp].name, int(round(r.cm)),
				Pond.weight_text(r.g), r.by, r.day, ("  [color=%s]★ légendaire[/color]" % GOLD) if Pond.is_legend(sp, r.cm) else ""]
	pond_text.text = t


func _refresh_reviews() -> void:
	var t := "[b]Note de l'étang : %.1f / 5[/b]  %s  (moyenne des %d derniers avis)\n" % [
		Game.reputation(), _stars_bb(Game.reputation()), Game.reviews.size()]
	t += "[color=#a0a8b0]La note ne dépend que de la satisfaction des pêcheurs : prises, propreté, confort et prix, avec des priorités différentes selon leur technique.[/color]\n\n"
	if Game.review_log.is_empty():
		t += "Pas encore d'avis : attends que les premiers pêcheurs repartent.\n"
	for rv in Game.review_log:
		var h := int(rv.hour)
		var det: Dictionary = rv.details
		t += "%s [b]%s[/b] [color=#a0a8b0](jour %d, %02dh)[/color]\n" % [_stars_bb(rv.stars), rv.name, rv.day, h]
		t += "    « %s »  [color=#a0a8b0]prises %d%%, propreté %d%%, confort %d%%, prix %d%%[/color]\n" % [
			rv.comment, int(det.catch * 100), int(det.clean * 100), int(det.comfort * 100), int(det.price * 100)]
	reviews_text.text = t


func _refresh_goals() -> void:
	var t := "[b]Ce que la note de l'étang débloque[/b]\n"
	t += "[color=#a0a8b0]Il faut au moins %d avis pour que la note compte. Un déblocage est définitif.[/color]\n\n" % Game.MIN_REVIEWS_FOR_UNLOCK
	for u in Game.UNLOCKS:
		var ok := Game.is_unlocked(u.key)
		t += "%s  %.1f étoiles : %s  %s\n" % [_stars_bb(u.stars), u.stars, u.text,
			("[color=%s]débloqué[/color]" % GREEN) if ok else "[color=#a0a8b0]verrouillé[/color]"]
	goals_text.text = t


# ------------------------------------------------------------------ fiche d'un pêcheur
func _build_fisher_panel(root: Control) -> void:
	fisher_panel = PanelContainer.new()
	fisher_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fisher_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fisher_panel.offset_left = -176
	fisher_panel.offset_right = -4
	fisher_panel.offset_top = 26
	fisher_panel.offset_bottom = 250
	fisher_panel.visible = false
	root.add_child(fisher_panel)
	var vb := VBoxContainer.new()
	fisher_panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label("FICHE DU PÊCHEUR", 9)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_small_button(" X ", func(): main.select_fisher(null)))
	fisher_text = _rich(8)
	vb.add_child(fisher_text)


func show_fisher(f: Node2D) -> void:
	fisher_target = f
	fisher_last = ""
	fisher_panel.visible = f != null
	_refresh_fisher()


func _refresh_fisher() -> void:
	if not fisher_panel.visible:
		return
	if not is_instance_valid(fisher_target) or fisher_target.is_queued_for_deletion() \
			or fisher_target.state == fisher_target.S.LEAVING:
		if not fisher_last.contains("Il est reparti"):
			fisher_last += "\n[i]Il est reparti.[/i]"
		fisher_text.text = fisher_last
		return
	var f := fisher_target
	var mood: float = f.current_mood()
	var mood_txt := "ravi" if mood >= 0.75 else ("content" if mood >= 0.6 else ("mitigé" if mood >= 0.45 else "mécontent"))
	var mood_col := GREEN if mood >= 0.6 else (GOLD if mood >= 0.45 else RED)
	var t := "[b]%s[/b]\n" % f.who_text()
	t += "%s · budget %d €\n" % [f.license_text().capitalize(), f.budget]
	if f.state == f.S.FISHING:
		t += "Pêche depuis %s (reste ~%s)\n" % [_hours_text(f.fished_hours), _hours_text(maxf(0.0, f.stay_hours - f.fished_hours))]
	else:
		t += "En route vers son ponton\n"
	t += "Humeur : [color=%s]%s (%d %%)[/color]\n" % [mood_col, mood_txt, int(mood * 100)]
	if f.bubble != null and f.bubble.visible:
		t += "[i]« %s »[/i]\n" % f.bubble_label.text
	t += "\n[b]Prises : %d[/b]\n" % f.catch_log.size()
	if f.catch_log.is_empty():
		t += "[color=#a0a8b0]Rien pour l'instant.[/color]\n"
	for i in range(f.catch_log.size() - 1, -1, -1):
		var c: Dictionary = f.catch_log[i]
		var line := "%02dh  %s %d cm, %s" % [int(c.hour), Game.SPECIES[c.sp].name, int(round(c.l)), Pond.weight_text(c.g)]
		if c.kept:
			line += " [color=%s](gardé)[/color]" % GOLD
		if c.legend:
			line = "[color=%s]★ %s[/color]" % [GOLD, line]
		elif c.record:
			line += " [color=%s]record ![/color]" % GREEN
		t += line + "\n"
	fisher_last = t
	fisher_text.text = t


func _hours_text(h: float) -> String:
	var hh := int(h)
	var mm := int((h - hh) * 60.0) / 10 * 10
	return "%dh%02d" % [hh, mm]


# ------------------------------------------------------------------ bilan de fin de journée
func _build_report_panel(root: Control) -> void:
	report_panel = PanelContainer.new()
	report_panel.set_anchors_preset(Control.PRESET_CENTER)
	report_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	report_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	report_panel.offset_left = -180
	report_panel.offset_right = 180
	report_panel.offset_top = -150
	report_panel.offset_bottom = 120
	report_panel.visible = false
	root.add_child(report_panel)
	var vb := VBoxContainer.new()
	report_panel.add_child(vb)
	report_text = _rich(8)
	vb.add_child(report_text)
	var b := Button.new()
	b.text = "Commencer la journée suivante"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		report_panel.visible = false
		Game.start_next_day())
	vb.add_child(b)


func _summary_bb(s: Dictionary) -> String:
	var res: int = s.income_total - s.expenses_total
	var t := "\n[center][b][color=%s]%s[/color][/b][/center]\n" % [GOLD, s.title.to_upper()]
	t += "  %d journées · %d pêcheurs · %d prises (%d gardées) · %d amendes\n" % [s.days, s.clients, s.catches, s.kept, s.fines]
	t += "  [color=%s]Recettes : +%d €[/color]\n" % [GREEN, s.income_total] + _lines_bb(s.income, GREEN, "+")
	t += "  [color=%s]Dépenses : -%d €[/color]\n" % [RED, s.expenses_total] + _lines_bb(s.expenses, RED, "-")
	t += "  Résultat : [color=%s]%+d €[/color]   Trésorerie : %d € → %d €\n" % [GREEN if res >= 0 else RED, res, s.money_start, s.money_end]
	t += "  Note de l'étang : %.1f → %.1f  %s\n" % [s.rating_start, s.rating_end, _stars_bb(s.rating_end)]
	t += "  Santé de l'étang : %d %% → %d %%\n" % [int(s.health_start), int(s.health_end)]
	return t


func show_report(r: Dictionary) -> void:
	var result: int = r.money_end - r.money_start
	var t := "[center][b]BILAN DU JOUR %d[/b]  [color=#a0a8b0]%s[/color][/center]\n" % [r.day, Game.date_text(r.day)]
	t += "[b]Recettes[/b]  [color=%s]+%d €[/color]\n" % [GREEN, r.income_total] + _lines_bb(r.income, GREEN, "+")
	t += "[b]Dépenses[/b]  [color=%s]-%d €[/color]\n" % [RED, r.expenses_total] + _lines_bb(r.expenses, RED, "-")
	t += "[b]Résultat[/b]  [color=%s]%+d €[/color]   (trésorerie %d €)\n" % [GREEN if result >= 0 else RED, result, r.money_end]
	t += "[b]Pêcheurs[/b]\n"
	t += "    Venus : %d   (no kill %d, kill %d, sans licence %d)\n" % [r.clients, r.licenses.nokill, r.licenses.kill, r.licenses.none]
	if r.lost > 0:
		t += "    Repartis : %d   (pas de ponton libre %d, trop cher %d, personne à l'accueil %d)\n" % [
			r.lost, r.lost - r.lost_price - r.lost_queue, r.lost_price, r.lost_queue]
	var revs: Array = r.reviews
	var avg := 0.0
	for x in revs:
		avg += x
	if revs.size() > 0:
		avg /= revs.size()
	t += "    Prises : %d dont %d gardées   Note du jour : %s\n" % [r.catches, r.kept,
		("%.1f/5 (%d avis)" % [avg, revs.size()]) if revs.size() > 0 else "-"]
	if r.regulars.size() > 0:
		t += "    Habitués venus : %s\n" % ", ".join(r.regulars)
	if r.fines_list.size() > 0:
		var names := []
		for k in r.fines_list:
			names.append(Game.FINE_NAMES[k])
		t += "    [color=%s]Amendes dressées : %s[/color]\n" % [GOLD, ", ".join(names)]
	if r.poached > 0:
		t += "    [color=%s]Le braconnier a emporté %d poisson(s) sans être pris.[/color]\n" % [RED, r.poached]
	t += "[b]Étang[/b]\n"
	t += "    Santé : %d %% → %d %%\n" % [int(r.health_start), int(r.health_end)]
	var parts := []
	for sp in Game.SPECIES_ORDER:
		var a := int(r.stock_start.get(sp, 0))
		var b := int(r.stock_end.get(sp, 0))
		if a == 0 and b == 0:
			continue
		parts.append("%s %d → [color=%s]%d[/color]" % [Game.SPECIES[sp].name, a, GREEN if b >= a else RED, b])
	t += "    Poissons : " + ", ".join(parts) + "\n"
	var nb := {"born": 0, "eaten": 0, "died": 0}
	for k in nb:
		for sp in r.get(k, {}):
			nb[k] += r[k][sp]
	t += "    Cette nuit : %d naissances, %d mangés par les carnassiers, %d morts naturelles\n" % [nb.born, nb.eaten, nb.died]
	for lg in r.get("legends", []):
		t += "    [color=%s]★ Prise légendaire : %s de %d cm par %s[/color]\n" % [GOLD,
			Game.SPECIES[lg.sp].name.to_lower(), int(round(lg.l)), lg.by]
	for e in r.get("events", []):
		t += "[color=%s]• %s[/color]\n" % [GOLD, e]
	if r.has("month_summary"):
		t += _summary_bb(r.month_summary)
	if r.has("year_summary"):
		t += _summary_bb(r.year_summary)
	report_text.text = t
	report_text.scroll_to_line(0)
	report_panel.visible = true


# ------------------------------------------------------------------ aide de départ
func _build_help_panel(root: Control) -> void:
	help_panel = PanelContainer.new()
	help_panel.set_anchors_preset(Control.PRESET_CENTER)
	help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	help_panel.custom_minimum_size = Vector2(340, 0)
	root.add_child(help_panel)
	var vb := VBoxContainer.new()
	help_panel.add_child(vb)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.add_theme_font_size_override("normal_font_size", 9)
	rt.add_theme_font_size_override("bold_font_size", 9)
	rt.text = "[center][b]POND WARDEN — prototype[/b][/center]\n" \
		+ "Tu gères un étang de pêche. Les pêcheurs arrivent, prennent une licence à l'accueil " \
		+ "(no kill ou kill), s'installent sur un ponton libre, pêchent puis repartent en laissant un avis.\n\n" \
		+ "• [b]Pontons[/b] : un pêcheur par ponton. Pas de ponton libre = client perdu.\n" \
		+ "• [b]Poissons[/b] : chaque poisson a sa taille, grandit, se reproduit au printemps et les carnassiers mangent les plus petits. Quelques rares deviennent légendaires.\n" \
		+ "• [b]Clique sur un pêcheur[/b] pour voir son humeur et ses prises.\n" \
		+ "• [b]Gestion[/b] (icônes en bas à droite) : prix des licences et des commerces, alevins, " \
		+ "employés, finances, avis et objectifs.\n" \
		+ "• [b]Garde-pêche[/b] : sans lui, les resquilleurs et les tricheurs ne paient jamais d'amende.\n" \
		+ "• [b]Santé de l'étang[/b] : baisse avec les déchets. Agent d'entretien, poubelles, plantes et aérateur la protègent.\n" \
		+ "• [b]Note[/b] : moyenne des avis. Plus elle monte, plus il vient de monde, et elle débloque du contenu.\n" \
		+ "• Une journée = un bilan. 4 journées = un mois, 48 = une saison de pêche.\n\n" \
		+ "Raccourcis : Espace = pause, 1/2/3 = vitesse, G = gestion, Échap = fermer, clic droit = annuler l'outil."
	vb.add_child(rt)
	var b := Button.new()
	b.text = "C'est parti !"
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): help_panel.visible = false; Game.set_speed(1))
	vb.add_child(b)
	Game.speed = 0


# ------------------------------------------------------------------ messages
func show_notification(text: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 9)
	l.add_theme_color_override("font_color", color)
	p.add_child(l)
	notif_box.add_child(p)
	while notif_box.get_child_count() > 4:
		notif_box.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


# ------------------------------------------------------------------ rafraîchissement
func _refresh() -> void:
	money_label.text = "%d €" % Game.money
	money_label.add_theme_color_override("font_color", Color(1, 0.55, 0.5) if Game.money < 0 else Color(0.95, 0.9, 0.6))
	health_bar.value = Game.health
	var fill := health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = Color(0.35, 0.78, 0.45) if Game.health >= 50 else (Color(0.9, 0.7, 0.3) if Game.health >= 30 else Color(0.9, 0.35, 0.3))
	health_label.text = "%d %%" % int(Game.health)
	rep_label.text = "%.1f" % Game.reputation()
	for s in speed_buttons:
		speed_buttons[s].button_pressed = (s == Game.speed)
	for k in price_labels:
		price_labels[k].text = ("%d" % Game.kill_quota) if k == "quota" else ("%d €" % Game.prices[k])
		var op: Array = _price_opinion(k)
		price_feedback[k].text = op[0]
		price_feedback[k].add_theme_color_override("font_color", Color(op[1]))
	if price_info:
		var shops := []
		if not Game.has_buvette:
			shops.append("buvette")
		if not Game.has_boutique:
			shops.append("boutique")
		var daily := Game.expected_daily_visitors()
		price_info.text = "Pêcheurs attendus aujourd'hui : environ %d (selon la note, le prix de la licence la moins chère et la saison : %s). Il en vient surtout le matin et en début d'après-midi. Un pêcheur occupe un ponton 2 à 6 heures : prévois assez de pontons (%d actuellement)." % [
			int(round(daily)), Game.season().to_lower(), Game.pontons]
		if shops.size() > 0:
			price_info.text += " Pas encore construit : %s." % ", ".join(shops)
	for k in size_buttons:
		size_buttons[k].set_pressed_no_signal(k == buy_adult)
	for sp in stock_rows:
		var row: Dictionary = stock_rows[sp]
		var info: Dictionary = Game.SPECIES[sp]
		var n: int = Game.pond.count(sp)
		row.have.text = "%d" % n
		var price: float = info.adult_price if buy_adult else info.fry_price
		var length: float = info.adult_len if buy_adult else info.fry_len
		row.qty.text = "%d" % buy_qty[sp]
		if price <= 0.0:
			row.unit.text = "-"
			row.button.text = "Pas en vente"
			row.button.disabled = true
			row.note.text = "protégée" if info.get("protected", false) else ""
			continue
		row.unit.text = ("%s € · %d cm" % [("%.2f" % price).replace(".", ","), int(length)]).replace(",00", "")
		var cost: int = Game.fish_price(sp, buy_adult, buy_qty[sp])
		row.button.text = "Acheter : %d €" % cost
		var ok := Game.species_unlocked(sp)
		row.button.disabled = not ok or cost > Game.money
		row.note.text = "" if ok else "à %.1f ★" % Game.unlock_info(Game.SPECIES_UNLOCK[sp]).stars
	for role in staff_checks:
		staff_checks[role].set_pressed_no_signal(Game.staff[role])


func _process(delta: float) -> void:
	var h := int(Game.hour)
	var m := int((Game.hour - h) * 60.0) / 10 * 10
	day_label.text = "%s · %s   %02d:%02d" % [Game.season(), Game.date_text(), h, m]
	clients_label.text = "%d/%d" % [Game.fishers_present, Game.pontons]
	refresh_timer -= delta
	if refresh_timer <= 0.0:
		refresh_timer = 0.3
		_refresh_manage()
		_refresh_fisher()
