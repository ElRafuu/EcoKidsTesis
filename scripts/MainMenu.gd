extends Control
class_name MainMenu

# Rutas de escenas (ajústalas si tu estructura es distinta)
@export var world_select_path: String = "res://escenas/WorldSelect.tscn"
@export var config_scene_path: String = "res://escenas/configuracion.tscn"
@export var credits_scene_path: String = ""   # opcional (déjalo vacío si no usas créditos)

# (Opcional) aplicar un Theme al menú sin chocar con Control.theme
@export var menu_theme_res: Theme

# Referencias de botones (se asignan en _ready con búsqueda flexible)
var btn_jugar: Button
var btn_config: Button
var btn_salir: Button
var btn_creditos: Button

func _ready() -> void:
	# El menú ocupa toda la pantalla
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Aplica theme si existe (evitamos variable llamada "theme")
	if menu_theme_res:
		self.theme = menu_theme_res

	# Busca los botones por rutas comunes y, si falla, por nombre en profundidad
	btn_jugar    = _find_button("BtnJugar")
	btn_config   = _find_button("BtnConfig")
	btn_salir    = _find_button("BtnSalir")
	btn_creditos = _find_button("BtnCreditos")

	# Conexiones
	if btn_jugar:
		btn_jugar.pressed.connect(_on_play_pressed)
	if btn_config and config_scene_path != "":
		btn_config.pressed.connect(_on_config_pressed)
	if btn_salir:
		btn_salir.pressed.connect(_on_exit_pressed)
	if btn_creditos and credits_scene_path != "":
		btn_creditos.pressed.connect(_on_credits_pressed)

	# Foco inicial
	if btn_jugar:
		btn_jugar.grab_focus()

func _find_button(name: String) -> Button:
	# Intenta varias rutas típicas y, si no, búsqueda profunda por nombre
	var paths := [
		"MarginContainer/VBoxContainer/%s" % name,
		"VBoxContainer/%s" % name,
		name
	]
	for p in paths:
		var n := get_node_or_null(p)
		if n:
			return n as Button
	return find_child(name, true, false) as Button

func _on_play_pressed() -> void:
	if ResourceLoader.exists(world_select_path):
		get_tree().change_scene_to_file(world_select_path)
	else:
		push_error("No se encontró la escena: %s" % world_select_path)

func _on_config_pressed() -> void:
	if ResourceLoader.exists(config_scene_path):
		get_tree().change_scene_to_file(config_scene_path)
	else:
		push_error("No se encontró la escena: %s" % config_scene_path)

func _on_credits_pressed() -> void:
	if credits_scene_path == "":
		return
	if ResourceLoader.exists(credits_scene_path):
		get_tree().change_scene_to_file(credits_scene_path)
	else:
		push_warning("No se encontró la escena: %s" % credits_scene_path)

func _on_exit_pressed() -> void:
	get_tree().quit()
