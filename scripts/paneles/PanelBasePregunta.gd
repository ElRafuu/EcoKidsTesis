# PanelBasePregunta.gd — Godot 4.4.1
# Superclase para todos los paneles de preguntas.
# - Expone la señal estándar: respondida(correcta: bool, detalle: Dictionary)
# - Guarda la última respuesta (correcta/detalle) para inspección.
# - Permite activar/desactivar feedback inline (el Gestor la desactiva por defecto).
# - Aporta utilidades comunes de normalización y feedback.

extends Control
class_name PanelBasePregunta

signal respondida(correcta: bool, detalle: Dictionary)

# ====== Preferencias generales ======
@export var use_sound: bool = true
@export var show_inline_feedback_default: bool = false

# Puedes asignar estas rutas desde el Inspector si quieres un label/sonido comunes en la base
@export var feedback_label_path: NodePath
@export var audio_path: NodePath

# ====== Estado feedback ======
var _show_inline_feedback: bool = false

func set_show_inline_feedback(v: bool) -> void:
	_show_inline_feedback = v
	if feedback_label:
		feedback_label.visible = false

func get_show_inline_feedback() -> bool:
	return _show_inline_feedback

# ====== Referencias opcionales (si no las configuras, se intentan encontrar por nombre) ======
@onready var feedback_label: Label = _resolve_feedback_label()
@onready var audio_player: AudioStreamPlayer = _resolve_audio_node()

# ====== Última respuesta (para consulta externa si hace falta) ======
var _ultima_correcta: bool = false
var _ultima_detalle: Dictionary = {}

func get_ultima_respuesta() -> Dictionary:
	return {
		"correcta": _ultima_correcta,
		"detalle": _ultima_detalle.duplicate()
	}

func _ready() -> void:
	_show_inline_feedback = show_inline_feedback_default
	if feedback_label:
		feedback_label.visible = false

# ====== Método que deben usar los hijos para emitir la respuesta ======
func emitir_respuesta(correcta: bool, detalle: Dictionary = {}) -> void:
	_ultima_correcta = correcta
	_ultima_detalle = detalle.duplicate()
	emit_signal("respondida", correcta, _ultima_detalle)

# ====== Feedback visual/sonoro genérico (opcional para hijos) ======
func feedback_ok(msg: String = "¡Correcto! 🌟") -> void:
	if not _show_inline_feedback: return
	_set_feedback(msg)

func feedback_error(msg: String = "No es correcto.") -> void:
	if not _show_inline_feedback: return
	_set_feedback(msg)

func feedback_hint(msg: String) -> void:
	if not _show_inline_feedback: return
	_set_feedback(msg)

func reproducir_sfx() -> void:
	if use_sound and audio_player and audio_player.stream:
		audio_player.play()

func ocultar_feedback() -> void:
	if feedback_label:
		feedback_label.visible = false

func _set_feedback(texto: String) -> void:
	if feedback_label:
		feedback_label.text = texto
		feedback_label.visible = true

# ====== Normalizadores comunes ======
# Convierte a String seguro (nunca null)
func norm_str(v: Variant) -> String:
	return "" if v == null else String(v)

# Devuelve un Array[String] (vacío si el Variant no es Array)
func norm_str_array(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(v) != TYPE_ARRAY:
		return out
	for e in (v as Array):
		out.append(String(e))
	return out

# Interpreta varios formatos como bool
func norm_bool(v: Variant, default_value: bool = false) -> bool:
	if typeof(v) == TYPE_BOOL:
		return bool(v)
	var s := String(v).strip_edges().to_lower()
	if s in ["true","1","v","verdadero","sí","si"]:
		return true
	if s in ["false","0","f","falso","no"]:
		return false
	return default_value

# Normaliza texto de forma “tolerante” (minúsculas, sin tildes, colapsa espacios)
func norm_text_tolerant(s: String) -> String:
	var t: String = s.strip_edges().to_lower()
	t = t.replace("á","a").replace("é","e").replace("í","i").replace("ó","o").replace("ú","u").replace("ñ","n")
	while t.find("  ") != -1:
		t = t.replace("  "," ")
	return t

# ====== Resolvedores de nodos (opcionales) ======
func _resolve_feedback_label() -> Label:
	# 1) Por ruta exportada
	if String(feedback_label_path) != "":
		var n := get_node_or_null(feedback_label_path)
		if n and n is Label:
			return n as Label
	# 2) Búsqueda por nombre típico
	var n2 := find_child("LblFeedback", true, false)
	return n2 as Label

func _resolve_audio_node() -> AudioStreamPlayer:
	# 1) Por ruta exportada
	if String(audio_path) != "":
		var n := get_node_or_null(audio_path)
		if n and n is AudioStreamPlayer:
			return n as AudioStreamPlayer
	# 2) Búsqueda por nombre típico
	var n2 := find_child("Audio", true, false)
	return n2 as AudioStreamPlayer
