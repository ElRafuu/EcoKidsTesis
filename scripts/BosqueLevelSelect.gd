# BosqueLevelSelect.gd — Godot 4.4.1
# Selector de niveles del mundo BOSQUE: 5 niveles, bloqueo/desbloqueo persistente y botón Volver.

extends Control

# ---------- Config ----------
const SAVE_PATH: String = "user://bosque_progress.json"
const TOTAL_LEVELS: int = 5

# Rutas de escenas de niveles (pueden ser placeholders)
const LEVEL_SCENES: Array[String] = [
	"res://escenas/Nivel.tscn",
	"res://escenas/niveles/bosque/Nivel2.tscn",
	"res://escenas/niveles/bosque/Nivel3.tscn",
	"res://escenas/niveles/bosque/Nivel4.tscn",
	"res://escenas/niveles/bosque/Nivel5.tscn"
]

# ---------- Estado ----------
var highest_unlocked: int = 1  # 1..5 (por defecto desbloqueado el 1)

# ---------- Referencias UI ----------
var btns: Array[Button] = []
var btn_back: Button
@onready var info_dialog: AcceptDialog = get_node_or_null("InfoDialog") as AcceptDialog

# ---------- Util interno ----------
func _find_btn(path_a: String, path_b: String) -> Button:
	var n: Node = get_node_or_null(path_a)
	if n == null:
		n = get_node_or_null(path_b)
	return n as Button

# ---------- Ciclo de vida ----------
func _ready() -> void:
	# Soporta dos variantes de jerarquía:
	btns = [
		_find_btn("MarginContainer/VBoxContainer/CenterContainer/GridContainer/Level1",
				  "MarginContainer/VBoxContainer/HBoxContainer/GridContainer/Level1"),
		_find_btn("MarginContainer/VBoxContainer/CenterContainer/GridContainer/Level2",
				  "MarginContainer/VBoxContainer/HBoxContainer/GridContainer/Level2"),
		_find_btn("MarginContainer/VBoxContainer/CenterContainer/GridContainer/Level3",
				  "MarginContainer/VBoxContainer/HBoxContainer/GridContainer/Level3"),
		_find_btn("MarginContainer/VBoxContainer/CenterContainer/GridContainer/Level4",
				  "MarginContainer/VBoxContainer/HBoxContainer/GridContainer/Level4"),
		_find_btn("MarginContainer/VBoxContainer/CenterContainer/GridContainer/Level5",
				  "MarginContainer/VBoxContainer/HBoxContainer/GridContainer/Level5")
	]
	btn_back = _find_btn("MarginContainer/VBoxContainer/HBoxContainer/BtnBack",
						 "MarginContainer/VBoxContainer/BtnBack")

	_load_progress()
	_wire_buttons()
	_refresh_ui()

	if btns.size() > 0 and is_instance_valid(btns[0]):
		btns[0].grab_focus()

# ---------- Conexiones ----------
func _wire_buttons() -> void:
	for i in range(btns.size()):
		var b: Button = btns[i]
		if b == null:
			continue
		var idx: int = i
		b.pressed.connect(func() -> void:
			_on_level_pressed(idx)
		)

	if is_instance_valid(btn_back):
		btn_back.pressed.connect(_on_back_pressed)

# ---------- UI ----------
func _refresh_ui() -> void:
	for i in range(btns.size()):
		var b: Button = btns[i]
		if b == null:
			continue

		var level_num: int = i + 1
		b.text = "NIVEL %d" % level_num
		b.custom_minimum_size = Vector2(220, 260)
		b.focus_mode = Control.FOCUS_ALL

		var unlocked: bool = level_num <= highest_unlocked
		b.disabled = not unlocked

		if unlocked:
			b.tooltip_text = "Jugar Nivel %d" % level_num
		else:
			b.tooltip_text = "Completa el Nivel %d para desbloquear" % (level_num - 1)

# ---------- Acciones ----------
func _on_level_pressed(i: int) -> void:
	var level_num: int = i + 1

	if level_num > highest_unlocked:
		_show_info("¡Aún no desbloqueado!\nCompleta el Nivel %d primero." % (level_num - 1))
		return

	if i < 0 or i >= LEVEL_SCENES.size():
		_show_info("Nivel fuera de rango.")
		return

	var path: String = LEVEL_SCENES[i]
	if not ResourceLoader.exists(path):
		_show_info("El Nivel %d todavía se está construyendo. 🌱" % level_num)
		return

	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Error al abrir %s (código %d)" % [path, err])

func _on_back_pressed() -> void:
	var world_select_path := "res://escenas/WorldSelect.tscn"
	if ResourceLoader.exists(world_select_path):
		get_tree().change_scene_to_file(world_select_path)
	else:
		_show_info("No se encontró WorldSelect.tscn")

# ---------- Guardado ----------
func _load_progress() -> void:
	# Estructura esperada: {"highest_unlocked": 1}
	highest_unlocked = 1
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f:
			var txt: String = f.get_as_text()
			f.close()
			# FIX: tipamos explícitamente el Variant que devuelve JSON.parse_string
			var data_v: Variant = JSON.parse_string(txt)
			if typeof(data_v) == TYPE_DICTIONARY:
				var d: Dictionary = data_v
				highest_unlocked = int(d.get("highest_unlocked", 1))
	highest_unlocked = clampi(highest_unlocked, 1, TOTAL_LEVELS)

func _save_progress() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		var payload: Dictionary = {"highest_unlocked": highest_unlocked}
		f.store_string(JSON.stringify(payload))
		f.flush()

# Llama a esta función desde tus niveles cuando el jugador los complete.
func unlock_next_after(level_num: int) -> void:
	if level_num >= highest_unlocked and level_num < TOTAL_LEVELS:
		highest_unlocked = level_num + 1
		_save_progress()
		_refresh_ui()

# ---------- Util ----------
func _show_info(texto: String) -> void:
	if is_instance_valid(info_dialog):
		info_dialog.title = "Información"
		info_dialog.dialog_text = texto
		info_dialog.popup_centered()
	else:
		push_warning(texto)
