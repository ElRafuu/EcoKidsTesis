# PauseMenu.gd — Godot 4.4.1
extends CanvasLayer
class_name PauseMenu

signal resume_requested
signal config_requested
signal retry_requested
signal select_world_requested
signal exit_to_menu_requested

@export var auto_listen_escape := true      # ESC/F1 abre/cierra
@export var start_hidden := true            # Oculto al iniciar
@export var use_default_actions := true     # Recargar / ir a escenas por defecto
@export var levels_select_path := "res://escenas/WorldSelect.tscn"
@export var main_menu_path := "res://escenas/MainMenu.tscn"
@export var dim_opacity: float = 0.35
@export var panel_bg_alpha: float = 0.70

@onready var root_ctrl: Control               = $Root
@onready var dim: ColorRect                   = $Root/ColorRect
@onready var overlay_center: CenterContainer  = $Root/OverlayCenter
@onready var panel: Panel                     = $Root/OverlayCenter/Panel
@onready var vbox: VBoxContainer              = $Root/OverlayCenter/Panel/VBoxContainer

@onready var btn_resume: Button               = vbox.get_node("BtnResume") as Button
@onready var btn_config: Button               = vbox.get_node("BtnConfig") as Button
@onready var btn_retry: Button                = vbox.get_node("BtnRetry") as Button
@onready var btn_exit: Button                 = vbox.get_node("BtnExit") as Button
@onready var btn_select: Button               = vbox.get_node_or_null("BtnSelect") as Button  # opcional

var _open := false
var _esc_prev := false
var _f1_prev := false

func _ready() -> void:
	# Siempre encima y procesando aun en pausa
	layer = 210
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	set_process_unhandled_input(true)
	set_physics_process(true)

	_full_rect()
	_style()
	_ensure_input_actions()

	# Conexiones seguras
	btn_resume.pressed.connect(func():
		hide_pause()
		emit_signal("resume_requested")
	)
	btn_config.pressed.connect(func(): emit_signal("config_requested"))
	btn_retry.pressed.connect(func():
		if use_default_actions:
			get_tree().reload_current_scene()
		emit_signal("retry_requested")
	)
	if btn_select:
		btn_select.pressed.connect(func():
			if use_default_actions and ResourceLoader.exists(levels_select_path):
				get_tree().change_scene_to_file(levels_select_path)
			emit_signal("select_world_requested")
		)
	btn_exit.pressed.connect(func():
		if use_default_actions and ResourceLoader.exists(main_menu_path):
			get_tree().change_scene_to_file(main_menu_path)
		emit_signal("exit_to_menu_requested")
	)

	# Estado inicial
	if start_hidden:
		_hide_overlay()
		_open = false
	else:
		_show_overlay()
		_open = true

func _full_rect() -> void:
	if root_ctrl:
		root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	if overlay_center:
		overlay_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	if dim:
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)

func _style() -> void:
	if dim:
		dim.color = Color(0, 0, 0, dim_opacity)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, panel_bg_alpha)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.8)
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	panel.add_theme_stylebox_override("panel", sb)

func _ensure_input_actions() -> void:
	if not InputMap.has_action("ui_cancel"):
		InputMap.add_action("ui_cancel")
		var e := InputEventKey.new()
		e.physical_keycode = Key.KEY_ESCAPE
		InputMap.action_add_event("ui_cancel", e)
	if not InputMap.has_action("pause_dev"):
		InputMap.add_action("pause_dev")
		var e2 := InputEventKey.new()
		e2.physical_keycode = Key.KEY_F1
		InputMap.action_add_event("pause_dev", e2)

# ---------- API ----------
func show_pause() -> void:
	_open = true
	get_tree().paused = true
	_show_overlay()
	await get_tree().process_frame
	if btn_resume:
		btn_resume.grab_focus()

func hide_pause() -> void:
	_open = false
	_hide_overlay()
	get_tree().paused = false

func toggle_pause() -> void:
	if _open: hide_pause()
	else: show_pause()

# ---------- Interno ----------
func _show_overlay() -> void:
	visible = true
	if dim: dim.show()
	if panel:
		panel.show()
		panel.move_to_front()

func _hide_overlay() -> void:
	visible = false
	if dim: dim.hide()
	if panel: panel.hide()

# ---------- Entrada ----------
func _input(e: InputEvent) -> void:
	if not auto_listen_escape:
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause_dev"):
		toggle_pause()

func _unhandled_input(e: InputEvent) -> void:
	if not auto_listen_escape:
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause_dev"):
		toggle_pause()

# Sondeo por si otro nodo consume el evento
func _physics_process(_delta: float) -> void:
	if not auto_listen_escape:
		return
	var esc_now := Input.is_action_pressed("ui_cancel")
	var f1_now := Input.is_action_pressed("pause_dev")
	if (esc_now and not _esc_prev) or (f1_now and not _f1_prev):
		toggle_pause()
	_esc_prev = esc_now
	_f1_prev = f1_now
