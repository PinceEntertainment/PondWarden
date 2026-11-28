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
var survey_buttons := {}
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
const I18n := preload("res://scripts/i18n.gd")
var show_help := true            # faux quand l'interface est reconstruite en cours de partie
## Onglets de la fenêtre de gestion
enum TAB { PRIX, ALEVINS, ETANG, EMPLOYES, FINANCES, AVIS, OBJECTIFS }

## Outils de la barre du bas : identifiant, nom, description.
const TOOLS := [
	["observe", "Look", "Look at the pond (right click or Esc to come back here)"],
	["dig", "Dig", "Enlarge the pond from its bank (drag to dig several tiles)"],
	["fill", "Fill", "Fill in water tiles (drag to fill several)"],
	["ponton", "Pontoon", "A fishing spot for one angler, on the bank"],
	["plant", "Plants", "Water plants: improve water health every night"],
	["aerator", "Aerator", "Oxygenates the water: big health bonus every night"],
	["bench", "Bench", "Comfort: nearby anglers are happier"],
	["bin", "Bin", "Each bin reduces the litter anglers leave (up to -60%)"],
	["boutique", "Bait shop", "Sells bait near reception (price in Management) and improves comfort"],
	["buvette", "Snack bar", "Sells drinks while anglers fish (price in Management) and improves comfort"],
	["clean", "Clean up", "Pick up the litter around the cursor: each piece is recycled for $4"],
	["demolish", "Demolish", "Removes a building (50% refunded)"],
]

## Noms affichés des postes de recettes et de dépenses.
const CATEGORY_NAMES := {
	"licence_nokill": "No-kill licenses", "licence_kill": "Kill licenses", "buvette": "Snack bar",
	"boutique": "Bait shop", "amendes": "Fines", "demolition": "Demolition refunds", "recyclage": "Recycled litter",
	"emprunt": "Bank loan",
	"construction": "Buildings", "alevins": "Fish stocking", "salaire_garde": "Warden wage",
	"salaire_agent": "Groundskeeper wage", "salaire_accueil": "Reception wage",
	"entretien": "Upkeep", "remboursement": "Loan repayment", "etude": "Fish surveys",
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
	health_bar.tooltip_text = tr("Pond health")
	hb.add_child(health_bar)
	health_label = _label()
	health_label.custom_minimum_size.x = 28
	hb.add_child(health_label)

	hb.add_child(_icon("star"))
	rep_label = _label()
	rep_label.custom_minimum_size.x = 30
	rep_label.tooltip_text = tr("Pond rating: average of the last 30 anglers' reviews")
	rep_label.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(rep_label)

	hb.add_child(_icon("person"))
	clients_label = _label()
	clients_label.tooltip_text = tr("Anglers present / number of pontoons")
	clients_label.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(clients_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	day_label = _label("", 9)
	hb.add_child(day_label)

	# Langue : un clic passe de l'anglais au français et inversement
	var lang := Button.new()
	lang.text = "FR" if I18n.language() == "en" else "EN"
	lang.tooltip_text = tr("Language")
	lang.focus_mode = Control.FOCUS_NONE
	lang.add_theme_font_size_override("font_size", 9)
	lang.custom_minimum_size = Vector2(22, 0)
	lang.pressed.connect(func():
		I18n.set_language("fr" if I18n.language() == "en" else "en")
		main.rebuild_hud())
	hb.add_child(lang)

	for s in [[0, "II"], [1, "x1"], [2, "x2"], [4, "x4"]]:
		var b := Button.new()
		b.text = s[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(20, 0)
		b.add_theme_font_size_override("font_size", 9)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = tr("Pause (Space)") if s[0] == 0 else tr("Speed %s (key %d)") % [s[1], [0, 1, 2, 0, 3][s[0]]]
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
		b.mouse_entered.connect(func(): _hover_hint(_tool_label(t) + tr(": ") + tr(t[2])
			+ (_lock_text(t[0]) if b.disabled else "")))
		b.mouse_exited.connect(update_tool_hint)
		hb.add_child(b)
		tool_buttons[t[0]] = b
	hb.add_child(VSeparator.new())
	for m in [["manage", "Manage", "Pond management: prices, fish stocking, fish, staff (G key)", TAB.PRIX],
			["fish", "", "The pond's fish: species, sizes, food, records", TAB.ETANG],
			["finance", "", "Finances and reports", TAB.FINANCES],
			["reviews", "", "Anglers' reviews", TAB.AVIS]]:
		var mb := Button.new()
		mb.icon = load("res://assets/sprites/icon_%s.png" % m[0])
		mb.text = tr(m[1])
		mb.add_theme_font_size_override("font_size", 9)
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(24, 24)
		mb.tooltip_text = tr(m[2])
		mb.pressed.connect(func(): open_manage(m[3]))
		mb.mouse_entered.connect(func(): _hover_hint(tr(m[2])))
		mb.mouse_exited.connect(update_tool_hint)
		hb.add_child(mb)


func _hover_hint(text: String) -> void:
	hint_label.text = text


func _lock_text(key: String) -> String:
	var info: Dictionary = Game.unlock_info(key)
	return "" if info.is_empty() else tr(" (unlocked at %.1f stars)") % info.stars


func _tool_label(t: Array) -> String:
	var cost: int = Game.COSTS.get(t[0], 0)
	return tr(t[1]) if cost == 0 else tr("%s ($%d)") % [tr(t[1]), cost]


## Met à jour les infobulles et grise les outils pas encore débloqués.
func _refresh_tools() -> void:
	for t in TOOLS:
		var b: Button = tool_buttons[t[0]]
		var info: Dictionary = Game.unlock_info(t[0])
		var locked := info.size() > 0 and not Game.is_unlocked(t[0])
		b.disabled = locked
		b.tooltip_text = _tool_label(t) + tr(": ") + tr(t[2])
		if locked:
			b.tooltip_text += tr("\nUnlocked when the pond reaches %.1f stars.") % info.stars


func update_tool_hint() -> void:
	if hint_label == null:
		return
	for k in tool_buttons:
		tool_buttons[k].button_pressed = (k == main.tool)
	var text := ""
	for t in TOOLS:
		if t[0] == main.tool:
			text = _tool_label(t) + tr(": ") + tr(t[2])
	if main.tool in main.ROTATABLE:
		text += tr(" (R to rotate)")
	if main.tool != "observe" and main.in_map(main.hover_cell):
		var reason: String = main.check_tool(main.hover_cell)
		if reason != "":
			text = reason
	elif main.tool == "observe" and main.in_map(main.hover_cell):
		text = _describe_cell(main.hover_cell)
	hint_label.text = text


func _describe_cell(c: Vector2i) -> String:
	if main.in_accueil(c):
		return tr("Reception: anglers buy their license here") + ("" if Game.staff.accueil else tr(" (nobody to serve them!)"))
	if main.occ.has(c):
		var a: Vector2i = main.object_at(c)
		match main.objects[a]:
			"ponton":
				for f in main.fisher_root.get_children():
					if f.spot == a:
						return f.describe()
				return tr("Free pontoon")
			"plant":
				return tr("Water plants")
			"aerator":
				return "Aerator"
			"bench":
				return "Bench"
			"bin":
				return "Bin"
			"boutique":
				return tr("Bait shop: $%d per purchase") % Game.prices.boutique
			"buvette":
				return tr("Snack bar: $%d per drink") % Game.prices.buvette
	if main.is_water(c):
		if Game.survey.is_empty():
			return tr("Water: %d tiles. Nobody knows how many fish live here (order a survey in Management > Pond)") % Game.water_tiles
		var tot := 0
		for sp in Game.survey.data:
			tot += Game.survey.data[sp].n
		return tr("Water: %d tiles, about %d fish at the last survey (day %d)") % [Game.water_tiles, tot, Game.survey.day]
	if main.tile(c) == main.T.TREE:
		return tr("Trees and bushes")
	if main.tile(c) == main.T.PATH:
		return tr("Path: anglers prefer walking on it")
	if main.is_bank(c):
		return tr("Bank: you can build a pontoon here")
	return tr("Click an angler to see their card, or pick a tool in the bottom bar")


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
	var title := _label(tr("POND MANAGEMENT"), 10)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var hint := _label(tr("Esc to close  "), 8)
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
	tabs.set_tab_title(tabs.get_tab_count() - 1, tr(name))
	return vb


func _build_prices_tab() -> void:
	var vb := _tab("Prices")
	vb.add_child(_note(tr("You set the prices. Too expensive: anglers leave or give a bad rating. Too cheap: you lose money.")))
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 4)
	vb.add_child(grid)
	for p in [["nokill", "No-kill license (everything released)"], ["kill", "Kill license (keeps the quota)"],
			["quota", "Kill license quota"], ["buvette", "Snack bar drink"],
			["boutique", "Bait at the shop"]]:
		var l := _label(tr(p[1]), 9)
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
			return [tr("kill license pointless"), RED]
		return [tr("generous") if q >= 6 else (tr("normal") if q >= 2 else tr("very strict")), "#c8d0d8"]
	var p: int = Game.prices[key]
	# Prix de référence : ce que le client moyen trouve « cher » (budget moyen pour la licence)
	var ref := 18.0 if key == "nokill" or key == "kill" else (7.0 if key == "buvette" else 11.0)
	var r := p / ref
	if p == 0:
		return [tr("free!"), GOLD]
	if r < 0.4:
		return [tr("cheap"), GREEN]
	if r < 0.65:
		return [tr("fair"), GREEN]
	if r < 0.9:
		return [tr("a bit pricey"), GOLD]
	if r < 1.3:
		return [tr("pricey: some anglers give up"), RED]
	return [tr("far too expensive"), RED]


func _build_fish_tab() -> void:
	var vb := _tab("Stocking")
	vb.add_child(_note(tr("The fish farm sells fry (cheap, but you have to wait for them to grow) or adults (ready to be caught). Choose how many, then Buy.")))
	var top := HBoxContainer.new()
	vb.add_child(top)
	top.add_child(_label(tr("Buy:"), 9))
	for opt in [[false, "Fry"], [true, "Adults"]]:
		var b := Button.new()
		b.text = tr(opt[1])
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
	for col in [["", 18], ["Species", 80], ["In pond", 50], ["Price · size", 84], ["Quantity", 0]]:
		var hl := _label(tr(col[0]), 8)
		hl.custom_minimum_size.x = col[1]
		hl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.75))
		header.add_child(hl)
	for sp in Game.SPECIES_ORDER:
		var info: Dictionary = Game.SPECIES[sp]
		buy_qty[sp] = 50 if info.fry_price < 1.0 else (10 if info.fry_price < 5.0 else 1)
		var row := HBoxContainer.new()
		row.tooltip_text = tr(info.desc)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		list.add_child(row)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/sprites/fish_%s.png" % sp)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(18, 12)
		row.add_child(ic)
		var name_l := _label(tr(info.name), 9)
		name_l.custom_minimum_size.x = 80
		name_l.tooltip_text = tr(info.desc)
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
	var vb := _tab("Pond")
	var row := HBoxContainer.new()
	vb.add_child(row)
	for k in ["quick", "full"]:
		var info: Dictionary = Game.SURVEYS[k]
		var b := _small_button(tr("%s ($%d)") % [tr(info.name), info.cost], func(): Game.do_survey(k); _refresh_manage())
		b.tooltip_text = tr(info.desc)
		b.mouse_entered.connect(func(): _hover_hint(tr(info.desc)))
		b.mouse_exited.connect(update_tool_hint)
		row.add_child(b)
		survey_buttons[k] = b
	pond_text = _rich(9)
	vb.add_child(pond_text)


func _build_staff_tab() -> void:
	var vb := _tab("Staff")
	vb.add_child(_label(tr("Wages are paid at the end of each day."), 8))
	for role in Game.STAFF:
		var info: Dictionary = Game.STAFF[role]
		var cb := CheckButton.new()
		cb.text = tr("%s: $%d per day") % [tr(info.name), info.wage]
		cb.add_theme_font_size_override("font_size", 9)
		cb.focus_mode = Control.FOCUS_NONE
		cb.button_pressed = Game.staff[role]
		cb.toggled.connect(func(on): Game.set_staff(role, on))
		vb.add_child(cb)
		staff_checks[role] = cb
		var d := _label("      " + tr(info.desc), 8)
		d.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
		vb.add_child(d)


func _build_finance_tab() -> void:
	var vb := _tab("Finances")
	finance_text = _rich(8)
	vb.add_child(finance_text)
	loan_button = _small_button(tr("Borrow $%d (repaid $%d per day for %d days)") % [
		Game.LOAN_AMOUNT, Game.LOAN_DAILY, Game.LOAN_DAYS], func(): Game.take_loan(); _refresh_manage())
	vb.add_child(loan_button)


func _build_reviews_tab() -> void:
	var vb := _tab("Reviews")
	reviews_text = _rich(8)
	vb.add_child(reviews_text)


func _build_goals_tab() -> void:
	var vb := _tab("Goals")
	goals_text = _rich(9)
	vb.add_child(goals_text)


func _lines_bb(d: Dictionary, color: String, sign: String) -> String:
	var t := ""
	var keys := d.keys()
	keys.sort()
	for k in keys:
		t += tr("    %s: [color=%s]%s$%d[/color]\n") % [tr(CATEGORY_NAMES.get(k, k)), color, sign, d[k]]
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
	var t := tr("[b]Today (day %d)[/b]\n") % Game.day
	t += tr("  [color=%s]Income: +$%d[/color]\n") % [GREEN, Game.total(r.income)]
	t += _lines_bb(r.income, GREEN, "+")
	t += tr("  [color=%s]Expenses: -$%d[/color]") % [RED, Game.total(r.expenses)]
	if Game.day_running:
		t += tr(" (+ wages $%d and upkeep $%d tonight)") % [Game.wages_per_day(), Game.DAILY_UPKEEP]
	t += "\n"
	t += _lines_bb(r.expenses, RED, "-")
	if Game.loan_days_left > 0:
		t += tr("  Loan running: %d more days at $%d\n") % [Game.loan_days_left, Game.LOAN_DAILY]
	t += tr("\n[b]Day history[/b]\n")
	if Game.history.is_empty():
		t += tr("  No day finished yet.\n")
	else:
		t += tr("[table=6][cell][b]Day  [/b][/cell][cell][b]Income  [/b][/cell][cell][b]Expenses  [/b][/cell][cell][b]Result  [/b][/cell][cell][b]Anglers  [/b][/cell][cell][b]Rating[/b][/cell]")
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
		t += tr("\n[b]Finished months[/b]\n[table=5][cell][b]Month  [/b][/cell][cell][b]Income  [/b][/cell][cell][b]Expenses  [/b][/cell][cell][b]Result  [/b][/cell][cell][b]Rating[/b][/cell]")
		for m in months:
			var res: int = m.income_total - m.expenses_total
			t += "[cell]%s[/cell][cell]+%d[/cell][cell]-%d[/cell][cell][color=%s]%+d[/color][/cell][cell]%.1f → %.1f[/cell]" % [
				m.title.replace(tr("Month report: "), ""), m.income_total, m.expenses_total, GREEN if res >= 0 else RED, res,
				m.rating_start, m.rating_end]
		t += "[/table]\n"
	finance_text.text = t
	loan_button.disabled = Game.loan_days_left > 0


func _refresh_pond() -> void:
	var pond = Game.pond
	var units := maxf(Game.water_units(), 1.0)
	var room := Pond.size_scale("carpe", units)
	var t := tr("[b]Your pond: %d water tiles[/b]   [color=#a0a8b0]%s · water health %d %% · litter %d[/color]\n") % [
		Game.water_tiles, Game.season(), int(Game.health), Game.trash_count]
	var room_col := GREEN if room >= 0.95 else (GOLD if room >= 0.7 else RED)
	t += tr("Big fish can reach [color=%s]%d %%[/color] of their normal size here. Small pond = small fish: dig to give them room.\n") % [
		room_col, int(room * 100)]
	if Game.survey.is_empty():
		t += "\n" + tr("[b]Nobody knows what lives in this pond.[/b] Order a survey to find out which species are here and roughly how many.") + "\n"
	else:
		var sv: Dictionary = Game.survey
		var full: bool = sv.level == "full"
		t += "\n" + tr("[b]%s, day %d[/b] [color=#a0a8b0](estimates, the pond keeps changing)[/color]\n") % [
			tr(Game.SURVEYS[sv.level].name), sv.day]
		if full:
			var load: float = sv.load
			var load_col := GREEN if load < 1.0 else (GOLD if load < 1.3 else RED)
			t += tr("Food for non-predatory fish: [color=%s]%d %% used[/color].") % [load_col, int(load * 100)] + " "
			t += tr("[color=#a0a8b0]Above 100%, fish grow poorly and the water gets worse.[/color]") + "\n"
		t += tr("[table=5][cell][b]Species  [/b][/cell][cell][b]Estimate  [/b][/cell][cell][b]Avg size  [/b][/cell][cell][b]Biggest  [/b][/cell][cell][b]Spawning[/b][/cell]")
		for sp in Game.SPECIES_ORDER:
			if not sv.data.has(sp):
				continue
			var e: Dictionary = sv.data[sp]
			var info: Dictionary = Game.SPECIES[sp]
			var avg := "-"
			var big := "-"
			if e.has("avg"):
				avg = "%d cm" % int(e.avg)
				big = "%d cm" % int(e.max)
				if Pond.is_legend(sp, e.max):
					big = "[color=%s]%d cm ★[/color]" % [GOLD, int(e.max)]
			var spawn: String = tr("does not breed") if info.mature <= 0.0 else tr(Game.MONTH_NAMES[info.spawn])
			t += "[cell]%s%s  [/cell][cell]~%d[/cell][cell]%s[/cell][cell]%s[/cell][cell][color=#a0a8b0]%s[/color][/cell]" % [
				tr(info.name), tr(" (P)") if info.get("pred", false) else "", e.n, avg, big, spawn]
		t += tr("[/table]\n[color=#a0a8b0](P) = predator: eats fish smaller than itself. ★ = legendary size.[/color]\n")
		if not full:
			t += tr("[color=#a0a8b0]A quick survey misses rare species. The full inventory also gives sizes.[/color]\n")
	var seen := []
	for sp in Game.SPECIES_ORDER:
		if Game.known.has(sp):
			seen.append(tr(Game.SPECIES[sp].name))
	t += "\n" + tr("[b]Species seen so far[/b] (caught by anglers or found by a survey): %s") % (", ".join(seen) if seen.size() > 0 else "-") + "\n"
	t += tr("\n[b]Pond records[/b] (biggest fish caught)\n")
	if pond.records.is_empty():
		t += tr("  None yet.\n")
	for sp in Game.SPECIES_ORDER:
		if pond.records.has(sp):
			var r: Dictionary = pond.records[sp]
			t += tr("  %s: %d cm, %s, by %s (day %d)%s\n") % [tr(Game.SPECIES[sp].name), int(round(r.cm)),
				Pond.weight_text(r.g), r.by, r.day, (tr("  [color=%s]★ legendary[/color]") % GOLD) if Pond.is_legend(sp, r.cm) else ""]
	pond_text.text = t
	for k in survey_buttons:
		survey_buttons[k].disabled = Game.money < Game.SURVEYS[k].cost


func _refresh_reviews() -> void:
	var t := tr("[b]Pond rating: %.1f / 5[/b]  %s  (average of the last %d reviews)\n") % [
		Game.reputation(), _stars_bb(Game.reputation()), Game.reviews.size()]
	t += tr("[color=#a0a8b0]The rating only depends on how satisfied anglers are: catches, cleanliness, comfort and price, with different priorities depending on their technique.[/color]\n\n")
	if Game.review_log.is_empty():
		t += tr("No reviews yet: wait for the first anglers to leave.\n")
	for rv in Game.review_log:
		var h := int(rv.hour)
		var det: Dictionary = rv.details
		t += tr("%s [b]%s[/b] [color=#a0a8b0](day %d, %02d:00)[/color]\n") % [_stars_bb(rv.stars), rv.name, rv.day, h]
		t += tr("    “%s”  [color=#a0a8b0]catches %d%%, cleanliness %d%%, comfort %d%%, price %d%%[/color]\n") % [
			rv.comment, int(det.catch * 100), int(det.clean * 100), int(det.comfort * 100), int(det.price * 100)]
	reviews_text.text = t


func _refresh_goals() -> void:
	var t := tr("[b]What the pond rating unlocks[/b]\n")
	t += tr("[color=#a0a8b0]The rating needs at least %d reviews to count. Unlocks are permanent.[/color]\n\n") % Game.MIN_REVIEWS_FOR_UNLOCK
	for u in Game.UNLOCKS:
		var ok := Game.is_unlocked(u.key)
		t += tr("%s  %.1f stars: %s  %s\n") % [_stars_bb(u.stars), u.stars, tr(u.text),
			(tr("[color=%s]unlocked[/color]") % GREEN) if ok else tr("[color=#a0a8b0]locked[/color]")]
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
	var title := _label(tr("ANGLER CARD"), 9)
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
		if not fisher_last.contains(tr("They left")):
			fisher_last += tr("\n[i]They left.[/i]")
		fisher_text.text = fisher_last
		return
	var f := fisher_target
	var mood: float = f.current_mood()
	var mood_txt := tr("delighted") if mood >= 0.75 else (tr("happy") if mood >= 0.6 else (tr("so-so") if mood >= 0.45 else tr("unhappy")))
	var mood_col := GREEN if mood >= 0.6 else (GOLD if mood >= 0.45 else RED)
	var t := "[b]%s[/b]\n" % f.who_text()
	t += tr("%s · budget $%d\n") % [_cap(f.license_text()), f.budget]
	if f.state == f.S.FISHING:
		t += tr("Fishing for %s (~%s left)\n") % [_hours_text(f.fished_hours), _hours_text(maxf(0.0, f.stay_hours - f.fished_hours))]
	else:
		t += tr("Walking to their pontoon\n")
	t += tr("Mood: [color=%s]%s (%d %%)[/color]\n") % [mood_col, mood_txt, int(mood * 100)]
	if f.bubble != null and f.bubble.visible:
		t += "[i]“%s”[/i]\n" % f.bubble_label.text
	t += tr("\n[b]Catches: %d[/b]\n") % f.catch_log.size()
	if f.catch_log.is_empty():
		t += tr("[color=#a0a8b0]Nothing yet.[/color]\n")
	for i in range(f.catch_log.size() - 1, -1, -1):
		var c: Dictionary = f.catch_log[i]
		var line := "%02dh  %s %d cm, %s" % [int(c.hour), tr(Game.SPECIES[c.sp].name), int(round(c.l)), Pond.weight_text(c.g)]
		if c.kept:
			line += tr(" [color=%s](kept)[/color]") % GOLD
		if c.legend:
			line = "[color=%s]★ %s[/color]" % [GOLD, line]
		elif c.record:
			line += tr(" [color=%s]record![/color]") % GREEN
		t += line + "\n"
	fisher_last = t
	fisher_text.text = t


## Montant signé : +$50 ou -$70 (en français : +50 $ ou -70 $).
func _cap(t: String) -> String:
	return t if t.is_empty() else t[0].to_upper() + t.substr(1)


func _signed(v: int) -> String:
	return tr("+$%d") % v if v >= 0 else tr("-$%d") % -v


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
	b.text = tr("Start the next day")
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		report_panel.visible = false
		Game.start_next_day())
	vb.add_child(b)


func _summary_bb(s: Dictionary) -> String:
	var res: int = s.income_total - s.expenses_total
	var t := "\n[center][b][color=%s]%s[/color][/b][/center]\n" % [GOLD, s.title.to_upper()]
	t += tr("  %d days · %d anglers · %d catches (%d kept) · %d fines\n") % [s.days, s.clients, s.catches, s.kept, s.fines]
	t += tr("  [color=%s]Income: +$%d[/color]\n") % [GREEN, s.income_total] + _lines_bb(s.income, GREEN, "+")
	t += tr("  [color=%s]Expenses: -$%d[/color]\n") % [RED, s.expenses_total] + _lines_bb(s.expenses, RED, "-")
	t += tr("  Result: [color=%s]%s[/color]   Cash: $%d → $%d\n") % [GREEN if res >= 0 else RED, _signed(res), s.money_start, s.money_end]
	t += tr("  Pond rating: %.1f → %.1f  %s\n") % [s.rating_start, s.rating_end, _stars_bb(s.rating_end)]
	t += tr("  Pond health: %d %% → %d %%\n") % [int(s.health_start), int(s.health_end)]
	return t


func show_report(r: Dictionary) -> void:
	var result: int = r.money_end - r.money_start
	var t := tr("[center][b]DAY %d REPORT[/b]  [color=#a0a8b0]%s[/color][/center]\n") % [r.day, Game.date_text(r.day)]
	t += tr("[b]Income[/b]  [color=%s]+$%d[/color]\n") % [GREEN, r.income_total] + _lines_bb(r.income, GREEN, "+")
	t += tr("[b]Expenses[/b]  [color=%s]-$%d[/color]\n") % [RED, r.expenses_total] + _lines_bb(r.expenses, RED, "-")
	t += tr("[b]Result[/b]  [color=%s]%s[/color]   (cash $%d)\n") % [GREEN if result >= 0 else RED, _signed(result), r.money_end]
	t += tr("[b]Anglers[/b]\n")
	t += tr("    Came: %d   (no-kill %d, kill %d, no license %d)\n") % [r.clients, r.licenses.nokill, r.licenses.kill, r.licenses.none]
	if r.lost > 0:
		t += tr("    Turned away: %d   (no free pontoon %d, too expensive %d, nobody at reception %d)\n") % [
			r.lost, r.lost - r.lost_price - r.lost_queue, r.lost_price, r.lost_queue]
	var revs: Array = r.reviews
	var avg := 0.0
	for x in revs:
		avg += x
	if revs.size() > 0:
		avg /= revs.size()
	t += tr("    Catches: %d, %d kept   Day rating: %s\n") % [r.catches, r.kept,
		(tr("%.1f/5 (%d reviews)") % [avg, revs.size()]) if revs.size() > 0 else "-"]
	if r.regulars.size() > 0:
		t += tr("    Regulars who came: %s\n") % ", ".join(r.regulars)
	if r.fines_list.size() > 0:
		var names := []
		for k in r.fines_list:
			names.append(tr(Game.FINE_NAMES[k]))
		t += tr("    [color=%s]Fines issued: %s[/color]\n") % [GOLD, ", ".join(names)]
	if r.poached > 0:
		t += tr("    [color=%s]The poacher took %d fish without getting caught.[/color]\n") % [RED, r.poached]
	t += tr("[b]Pond[/b]\n")
	t += tr("    Health: %d %% → %d %%\n") % [int(r.health_start), int(r.health_end)]
	t += tr("    Litter on the banks: %d\n") % Game.trash_count
	for lg in r.get("legends", []):
		t += tr("    [color=%s]★ Legendary catch: %s of %d cm by %s[/color]\n") % [GOLD,
			tr(Game.SPECIES[lg.sp].name).to_lower(), int(round(lg.l)), lg.by]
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
		+ tr("You run a fishing pond. Anglers arrive, buy a license at reception ") \
		+ tr("(no-kill or kill), settle on a free pontoon, fish, then leave a review.\n\n") \
		+ tr("• [b]Pontoons[/b]: one angler per pontoon. No free pontoon = lost customer.\n") \
		+ tr("• [b]Fish[/b]: every fish has its own size, grows, breeds in spring, and predators eat the smaller ones. A rare few become legendary.\n") \
		+ tr("• [b]Click an angler[/b] to see their mood and catches.\n") \
		+ tr("• [b]Manage[/b] (bottom right): license and shop prices, fish stocking, ") \
		+ tr("staff, finances, reviews and goals.\n") \
		+ tr("• [b]Warden[/b]: without one, cheaters and fare dodgers never pay a fine.\n") \
		+ tr("• [b]Pond health[/b]: drops with litter. A groundskeeper, bins, plants and an aerator protect it.\n") \
		+ tr("• [b]Rating[/b]: average of the reviews. The higher it goes, the more people come, and it unlocks content.\n") \
		+ tr("• One day = one report. 4 days = one month, 48 = one fishing season.\n\n") \
		+ tr("Shortcuts: Space = pause, 1/2/3 = speed, G = manage, R = rotate, mouse wheel = zoom, middle click or arrows = move the view, Esc = close, right click = cancel tool.")
	vb.add_child(rt)
	var b := Button.new()
	b.text = tr("Let's go!")
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): help_panel.visible = false; Game.set_speed(1))
	vb.add_child(b)
	if show_help:
		Game.speed = 0
	else:
		help_panel.visible = false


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
	var tw := p.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


# ------------------------------------------------------------------ rafraîchissement
func _refresh() -> void:
	money_label.text = tr("$%d") % Game.money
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
		price_labels[k].text = ("%d" % Game.kill_quota) if k == "quota" else (tr("$%d") % Game.prices[k])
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
		price_info.text = tr("Anglers expected today: about %d (depends on the rating, the cheapest license price and the season: %s). Most come in the morning and early afternoon. An angler takes a pontoon for 2 to 6 hours: build enough pontoons (%d right now).") % [
			int(round(daily)), Game.season().to_lower(), Game.pontons]
		if shops.size() > 0:
			price_info.text += tr(" Not built yet: %s.") % ", ".join(shops)
	for k in size_buttons:
		size_buttons[k].set_pressed_no_signal(k == buy_adult)
	for sp in stock_rows:
		var row: Dictionary = stock_rows[sp]
		var info: Dictionary = Game.SPECIES[sp]
		var n: int = Game.pond.count(sp)
		var est: int = Game.estimate(sp)
		row.have.text = ("~%d" % est) if est >= 0 else ("✓" if Game.known.has(sp) else "?")
		var price: float = info.adult_price if buy_adult else info.fry_price
		var length: float = info.adult_len if buy_adult else info.fry_len
		row.qty.text = "%d" % buy_qty[sp]
		if price <= 0.0:
			row.unit.text = "-"
			row.button.text = tr("Not for sale")
			row.button.disabled = true
			row.note.text = tr("protected") if info.get("protected", false) else ""
			continue
		var p_txt := ("%.2f" % price).trim_suffix(".00")
		if I18n.language() == "fr":
			p_txt = p_txt.replace(".", ",")
		row.unit.text = tr("$%s · %d cm") % [p_txt, int(length)]
		var cost: int = Game.fish_price(sp, buy_adult, buy_qty[sp])
		row.button.text = tr("Buy: $%d") % cost
		var ok := Game.species_unlocked(sp)
		row.button.disabled = not ok or cost > Game.money
		row.note.text = "" if ok else tr("at %.1f ★") % Game.unlock_info(Game.SPECIES_UNLOCK[sp]).stars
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
