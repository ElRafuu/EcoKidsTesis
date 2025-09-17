# ResultsOverlay.gd — Godot 4.4.1
# Se puede abrir como escena o como overlay ya instanciado.
# Lee SceneTree.meta["results_payload"] y se auto-muestra.

extends CanvasLayer
class_name ResultsOverlay

@export var auto_pause: bool = true
@export var world_select_path: String = "res://escenas/WorldSelect.tscn"
@export var star_threshold_1: int = 50
@export var star_threshold_2: int = 75
@export var star_threshold_3: int = 90
@export var level_path_for_retry: String = ""   # fallback si no viene en payload

@onready var root_ctrl: Control       = get_node_or_null("Root") as Control
@onready var dim: ColorRect           = get_node_or_null("Root/Dim") as ColorRect
@onready var panel: Control           = get_node_or_null("Root/Panel") as Control
@onready var title_lbl: Label         = get_node_or_null("Root/Panel/VBoxContainer/Title") as Label
@onready var msg_lbl: Label           = get_node_or_null("Root/Panel/VBoxContainer/Msg") as Label
@onready var stats_lbl: Label         = get_node_or_null("Root/Panel/VBoxContainer/Stats") as Label
@onready var stars_box: HBoxContainer = get_node_or_null("Root/Panel/VBoxContainer/StarsBox") as HBoxContainer
@onready var btn_retry: Button        = get_node_or_null("Root/Panel/VBoxContainer/Buttons/BtnRetry") as Button
@onready var btn_select: Button       = get_node_or_null("Root/Panel/VBoxContainer/Buttons/BtnSelect") as Button

var _last_score: int = 0
var _last_correctas: int = 0
var _last_total: int = 0
var _last_tiempo: int = -1
var _last_stars: int = 0
var _last_level_path: String = ""

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if btn_retry and not btn_retry.pressed.is_connected(Callable(self, "_on_retry")):
		btn_retry.pressed.connect(_on_retry)
	if btn_select and not btn_select.pressed.is_connected(Callable(self, "_on_exit_to_world_select")):
		btn_select.pressed.connect(_on_exit_to_world_select)

	_set_visible(false)
	_set_mouse_block(false)

	# Si me abrieron con change_scene_to_file, espero 2 frames y leo payload.
	var st := Engine.get_main_loop() as SceneTree
	if st:
		await st.process_frame
		await st.process_frame
	_try_auto_show_from_tree_meta()

# ---------- API ----------
func show_overlay(puntaje: int, correctas: int, total: int, tiempo_seg: int = -1) -> void:
	_last_score = puntaje
	_last_correctas = correctas
	_last_total = total
	_last_tiempo = tiempo_seg

	var porcentaje: int = 0
	if total > 0:
		porcentaje = int(round(100.0 * float(correctas) / float(total)))

	var estrellas: int = _calc_stars(porcentaje)
	_last_stars = estrellas

	if title_lbl:
		title_lbl.text = "¡Buen trabajo!" if (correctas * 2) >= total else "Buen intento"
	if msg_lbl:
		msg_lbl.text = _mensaje_positivo(porcentaje)
	if stats_lbl:
		var incorrectas: int = max(total - correctas, 0)
		var t_txt := ""
		if tiempo_seg >= 0:
			t_txt = " · Tiempo: %s" % _fmt_time(tiempo_seg)
		stats_lbl.text = "Correctas: %d · Incorrectas: %d · Acierto: %d%%%s" \
			% [correctas, incorrectas, porcentaje, t_txt]

	_paint_stars(estrellas)

	_set_visible(true)
	_set_mouse_block(true)

	var st := Engine.get_main_loop() as SceneTree
	if auto_pause and st:
		st.paused = true

	# Espera 1 frame y enfoca
	if st:
		await st.process_frame
	if btn_retry:
		btn_retry.grab_focus()
	elif btn_select:
		btn_select.grab_focus()

func hide_overlay() -> void:
	_set_visible(false)
	_set_mouse_block(false)
	var st := Engine.get_main_loop() as SceneTree
	if auto_pause and st:
		st.paused = false

# ---------- Botones ----------
func _on_retry() -> void:
	hide_overlay()
	var st := Engine.get_main_loop() as SceneTree
	if st == null:
		return

	var nivel_path: String = _last_level_path
	if nivel_path == "" and st.has_meta("results_payload"):
		var v = st.get_meta("results_payload")
		if typeof(v) == TYPE_DICTIONARY:
			nivel_path = String((v as Dictionary).get("nivel_path", ""))

	if nivel_path == "" and level_path_for_retry != "":
		nivel_path = level_path_for_retry

	if nivel_path != "" and ResourceLoader.exists(nivel_path):
		st.call_deferred("change_scene_to_file", nivel_path)
	else:
		st.call_deferred("reload_current_scene")

func _on_exit_to_world_select() -> void:
	hide_overlay()
	var st := Engine.get_main_loop() as SceneTree
	if st == null:
		return
	if world_select_path != "" and ResourceLoader.exists(world_select_path):
		st.call_deferred("change_scene_to_file", world_select_path)
	else:
		push_warning("ResultsOverlay: no se encontró WorldSelect en '%s'." % world_select_path)

# ---------- Visual ----------
func _set_visible(v: bool) -> void:
	if root_ctrl: root_ctrl.visible = v
	if dim:       dim.visible = v
	if panel:     panel.visible = v

func _set_mouse_block(v: bool) -> void:
	var mf: Control.MouseFilter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
	if root_ctrl: root_ctrl.mouse_filter = mf
	if panel:     panel.mouse_filter = mf

func _paint_stars(n: int) -> void:
	if stars_box == null:
		return
	for i in range(stars_box.get_child_count()):
		var tex := stars_box.get_child(i) as TextureRect
		if tex:
			tex.modulate = Color(1,1,1,1) if i < n else Color(1,1,1,0.18)

# ---------- Lógica ----------
func _calc_stars(porcentaje: int) -> int:
	if porcentaje >= star_threshold_3:
		return 3
	elif porcentaje >= star_threshold_2:
		return 2
	elif porcentaje >= star_threshold_1:
		return 1
	return 0

func _mensaje_positivo(porcentaje: int) -> String:
	if porcentaje >= 90:
		return "¡Excelente! 🌟 ¡Eres un guardián del planeta!"
	elif porcentaje >= 75:
		return "¡Muy bien! Sigue así, cada acción cuenta."
	elif porcentaje >= 50:
		return "¡Bien! Vas por buen camino, ¡a practicar un poco más!"
	else:
		return "¡No pasa nada! ¡La práctica te hará experto!"

func _fmt_time(seg: int) -> String:
	var m: int = floori(float(seg) / 60.0)
	var s: int = seg % 60
	return "%02d:%02d" % [m, s]

# ---------- Auto-carga payload ----------
func _try_auto_show_from_tree_meta() -> void:
	var st := Engine.get_main_loop() as SceneTree
	if st == null:
		return
	if not st.has_meta("results_payload"):
		# si no hay payload, al menos muéstrate vacío
		show_overlay(0, 0, 0, -1)
		return

	var v = st.get_meta("results_payload")
	if typeof(v) != TYPE_DICTIONARY:
		show_overlay(0, 0, 0, -1)
		return
	var d: Dictionary = v

	_last_level_path = String(d.get("nivel_path",""))

	var punt: int = int(d.get("puntaje", 0))
	var corr: int = int(d.get("correctas", 0))
	var tot: int = int(d.get("total", 0))
	var t: int = int(d.get("tiempo", -1))

	# Si abre como escena, evita pausar el árbol permanentemente
	var prev_auto := auto_pause
	auto_pause = false
	show_overlay(punt, corr, tot, t)
	auto_pause = prev_auto
