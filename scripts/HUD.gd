extends CanvasLayer
# HUD.gd — Godot 4.4.1 (solo indicadores + resultados)

signal config_requested
signal retry_requested
signal select_world_requested

# ======= Opciones visuales =======
const DIM_OPACITY := 0.30        # 0..1 (0 = sin fondo)
const PANEL_ROUNDED := true
const PANEL_BG_ALPHA := 0.70

# ======= Nodos bajo Root =======
@onready var root_ctrl: Control              = $Root

@onready var limpieza_bar: ProgressBar       = get_node_or_null("Root/VBoxContainer/HBoxContainer/LimpiezaBar")
@onready var tiempo_label: Label             = get_node_or_null("Root/VBoxContainer/HBoxContainer/TiempoLabel")
@onready var estado_label: Label             = get_node_or_null("Root/VBoxContainer/EstadoLabel")
@onready var stars_box: HBoxContainer        = get_node_or_null("Root/VBoxContainer/HBoxContainer2/Starsbox")

@onready var dim: ColorRect                  = get_node_or_null("Root/Dim")

@onready var result_panel: Panel             = get_node_or_null("Root/ResultPanel")
@onready var result_vbox: VBoxContainer      = get_node_or_null("Root/ResultPanel/VBoxContainer")
@onready var result_title: Label             = get_node_or_null("Root/ResultPanel/VBoxContainer/ResultTitle")
@onready var result_msg: Label               = get_node_or_null("Root/ResultPanel/VBoxContainer/ResultMsg")
@onready var result_stars_box: HBoxContainer = get_node_or_null("Root/ResultPanel/VBoxContainer/ResultStarBox")
@onready var btn_retry: Button               = get_node_or_null("Root/ResultPanel/VBoxContainer/HBoxButtons/BtnRetry")
@onready var btn_select: Button              = get_node_or_null("Root/ResultPanel/VBoxContainer/HBoxButtons/BtnSelect")

var _results_open := false

func _ready() -> void:
	# Siempre por encima, sin interferir con entrada de juego
	layer = 127
	process_mode = Node.PROCESS_MODE_ALWAYS

	_root_full_rect()
	_ensure_results_ui()

	if dim: dim.hide()
	if result_panel: result_panel.hide()

	if btn_retry:
		btn_retry.pressed.connect(func(): emit_signal("retry_requested"))
	if btn_select:
		btn_select.pressed.connect(func(): emit_signal("select_world_requested"))

# ================= API para el juego/level =================
func set_limpieza(v: float) -> void:
	if limpieza_bar:
		limpieza_bar.value = clampf(v, 0.0, 100.0)

func set_tiempo(seg: int) -> void:
	if not tiempo_label: return
	var m: int = seg / 60
	var s: int = seg % 60
	tiempo_label.text = "%02d:%02d" % [m, s]

func set_estado(txt: String) -> void:
	if estado_label:
		estado_label.text = txt

func set_stars(n: int) -> void:
	if not stars_box: return
	for i in range(stars_box.get_child_count()):
		var t := stars_box.get_child(i) as TextureRect
		if t:
			t.modulate = Color(1, 1, 1, 1) if i < n else Color(1, 1, 1, 0.15)

# ======= Overlay de RESULTADOS =======
func show_results(victoria: bool, estrellas: int, porcentaje: float, elapsed_seconds: int = -1, mensaje: String = "") -> void:
	_results_open = true
	_prepare_dim()
	_prepare_panel(result_panel)

	if result_title:
		result_title.text = "¡Victoria!" if victoria else "¡Derrota!"

	var tiempo_txt := ""
	if elapsed_seconds >= 0:
		var m := elapsed_seconds / 60
		var s := elapsed_seconds % 60
		tiempo_txt = "\nTiempo: %02d:%02d" % [m, s]

	if result_msg:
		var base := "Resultado: %.0f%%" % porcentaje
		if mensaje != "":
			base += "\n" + mensaje
		base += tiempo_txt
		result_msg.text = base

	if result_stars_box:
		for i in range(result_stars_box.get_child_count()):
			var r := result_stars_box.get_child(i) as TextureRect
			if r:
				r.modulate = Color(1, 1, 1, 1) if i < estrellas else Color(1, 1, 1, 0.15)

	if result_panel:
		result_panel.show()
		result_panel.move_to_front()

	await get_tree().process_frame
	if btn_retry: btn_retry.grab_focus()

func hide_results() -> void:
	_results_open = false
	if result_panel: result_panel.hide()
	if dim: dim.hide()

func reset_overlays() -> void:
	_results_open = false
	if result_panel: result_panel.hide()
	if dim: dim.hide()

# ======= Atajo para niveles de preguntas =======
func _stars_from_percent(p: float) -> int:
	if p >= 90.0: return 3
	elif p >= 70.0: return 2
	elif p >= 50.0: return 1
	return 0

func _mensaje_desempeno(p: float) -> String:
	if p >= 90.0: return "¡Excelente! 🌟 Sigue así."
	elif p >= 70.0: return "¡Muy bien! 💪"
	elif p >= 50.0: return "¡Bien! Puedes mejorar."
	return "Sigue practicando, ¡tú puedes! 👍"

func show_quiz_results(correctas: int, total: int, puntaje_total: int = 0, elapsed_seconds: int = -1) -> void:
	var porcentaje := (float(correctas) / float(max(total, 1))) * 100.0
	var estrellas := _stars_from_percent(porcentaje)
	var victoria := porcentaje >= 50.0
	var msg := "Aciertos: %d/%d (%.0f%%)\nPuntaje: %d\n%s" % [correctas, total, porcentaje, puntaje_total, _mensaje_desempeno(porcentaje)]
	show_results(victoria, estrellas, porcentaje, elapsed_seconds, msg)

# ================= Helpers internos =================
func _root_full_rect() -> void:
	if root_ctrl:
		root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
		root_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		root_ctrl.size_flags_vertical   = Control.SIZE_EXPAND_FILL
		root_ctrl.top_level = false

func _prepare_dim() -> void:
	if not dim:
		_ensure_results_ui()
	if DIM_OPACITY <= 0.0:
		dim.hide(); return
	dim.color = Color(0, 0, 0, DIM_OPACITY)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.z_index = 0
	dim.show()

func _prepare_panel(p: Panel) -> void:
	if not p: return
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	if p.custom_minimum_size.length() < 1.0:
		p.custom_minimum_size = Vector2(420, 220)
	p.z_index = 10
	p.modulate = Color(1, 1, 1, 1)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, PANEL_BG_ALPHA)
	var r := 12 if PANEL_ROUNDED else 0
	sb.corner_radius_top_left = r
	sb.corner_radius_top_right = r
	sb.corner_radius_bottom_left = r
	sb.corner_radius_bottom_right = r
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.8)
	p.add_theme_stylebox_override("panel", sb)

func _ensure_results_ui() -> void:
	# Dim
	if not dim:
		dim = ColorRect.new()
		dim.name = "Dim"
		root_ctrl.add_child(dim)

	# ResultPanel
	if not result_panel:
		result_panel = Panel.new()
		result_panel.name = "ResultPanel"
		root_ctrl.add_child(result_panel)

	# VBox del panel
	if not result_vbox:
		result_vbox = VBoxContainer.new()
		result_vbox.name = "VBoxContainer"
		result_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		result_vbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		result_vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		result_panel.add_child(result_vbox)

	if not result_title:
		result_title = Label.new()
		result_title.name = "ResultTitle"
		result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result_title.add_theme_font_size_override("font_size", 26)
		result_vbox.add_child(result_title)

	if not result_msg:
		result_msg = Label.new()
		result_msg.name = "ResultMsg"
		result_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		result_vbox.add_child(result_msg)

	if not result_stars_box:
		result_stars_box = HBoxContainer.new()
		result_stars_box.name = "ResultStarBox"
		result_stars_box.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in range(3):
			var t := TextureRect.new()
			t.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
			t.custom_minimum_size = Vector2(48, 48)
			t.modulate = Color(1,1,1,0.15)
			result_stars_box.add_child(t)
		result_vbox.add_child(result_stars_box)

	# Botonera
	var hbox := result_vbox.get_node_or_null("HBoxButtons") as HBoxContainer
	if not hbox:
		hbox = HBoxContainer.new()
		hbox.name = "HBoxButtons"
		hbox.add_theme_constant_override("separation", 16)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		result_vbox.add_child(hbox)

	if not btn_retry:
		btn_retry = Button.new()
		btn_retry.name = "BtnRetry"
		btn_retry.text = "Reintentar"
		hbox.add_child(btn_retry)

	if not btn_select:
		btn_select = Button.new()
		btn_select.name = "BtnSelect"
		btn_select.text = "Seleccionar Niveles"
		hbox.add_child(btn_select)
