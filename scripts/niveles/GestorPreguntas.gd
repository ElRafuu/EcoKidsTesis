# GestorPreguntas.gd — Godot 4.4.1
# Evita crasheos por objetos liberados: usa instance_id (int) en vez de pasar el panel.
# Acepta solo respuestas del panel ACTUAL y bloquea respuestas tardías tras finalizar.

extends Control
class_name GestorPreguntas

signal progreso_actualizado(indice_actual: int, correctas: int, puntaje: int, total: int)
signal nivel_completado(puntaje_total: int, correctas: int, total: int)

@export var panel_opcion_multiple: PackedScene
@export var panel_verdadero_falso: PackedScene
@export var panel_completar: PackedScene
@export var panel_asociar: PackedScene
@export var contenedor_path: NodePath

const FALLBACK_RUTAS := {
	"opcion_multiple": "res://ui/paneles/PanelOpcionMultiple.tscn",
	"verdadero_falso": "res://ui/paneles/PanelVF.tscn",
	"completar":       "res://ui/paneles/PanelCompletar.tscn",
	"asociar":         "res://ui/paneles/PanelAsociar.tscn"
}

var preguntas: Array[Dictionary] = []

var _i: int = 0
var _correctas: int = 0
var _puntaje: int = 0
var _panel_actual: Control = null
var _pregunta_actual: Dictionary = {}
var _finalizado: bool = false

var contenedor: Control
@export var debug_verbose: bool = true

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_asegurar_contenedor()
	if preguntas.is_empty():
		preguntas = _demo_questions()
	_i = 0
	_correctas = 0
	_puntaje = 0
	_finalizado = false
	_mostrar_pregunta_actual()

# ===================== Núcleo =====================
func _mostrar_pregunta_actual() -> void:
	_limpiar_panel_anterior()

	if _i < 0 or _i >= preguntas.size():
		if debug_verbose: print("[Gestor] Fin de preguntas. Emitiendo nivel_completado.")
		_emitir_final()
		return

	var preg: Dictionary = preguntas[_i]
	_pregunta_actual = preg.duplicate(true)
	var tipo: String = String(preg.get("tipo", "opcion_multiple")).to_lower()

	if debug_verbose:
		print("[Gestor] Mostrando índice ", _i, " / ", preguntas.size(), "  tipo=", tipo)

	var panel: Control = _instanciar_panel_por_tipo(tipo)
	if panel == null:
		push_warning("[Gestor] No se pudo instanciar panel tipo: " + tipo + ". Saltando.")
		_i += 1
		_mostrar_pregunta_actual()
		return

	# Establecer como actual antes de conectar
	_panel_actual = panel

	contenedor.add_child(panel)
	_ocupar_todo(panel)
	panel.visible = true
	panel.modulate.a = 1.0
	panel.focus_mode = Control.FOCUS_ALL

	var scr: Script = panel.get_script() as Script
	if scr != null and debug_verbose:
		print("[Gestor] Panel script path = ", scr.resource_path, "  class=", panel.get_class())

	if panel.has_method("set_show_inline_feedback"):
		panel.call("set_show_inline_feedback", false)

	# -------- Conexión de señal pasando SOLO el ID (int), no el objeto --------
	var panel_id: int = panel.get_instance_id()
	if panel.has_signal("respondida") and not panel.is_connected("respondida", Callable(self, "_on_panel_respondida").bind(panel_id)):
		panel.connect("respondida", Callable(self, "_on_panel_respondida").bind(panel_id))

	if panel.has_method("set_respond_callback"):
		panel.call("set_respond_callback", Callable(self, "_on_panel_respondida").bind(panel_id))

	# Puente con WeakRef (para Confirmar) y fallbacks
	_autoconectar_botones_panel(panel, tipo, panel_id)

	# Pasar datos
	if panel.has_method("set_pregunta"):
		panel.call("set_pregunta", preg)
	elif panel.has_method("set_enunciado") and preg.has("enunciado"):
		panel.call("set_enunciado", preg["enunciado"])

	emit_signal("progreso_actualizado", _i + 1, _correctas, _puntaje, preguntas.size())

# from_panel_id: int (ID del instance emisor) — ¡nunca pasamos el objeto!
func _on_panel_respondida(correcta: bool = true, detalle: Dictionary = {}, from_panel_id: int = -1) -> void:
	if _finalizado:
		if debug_verbose: print("[Gestor] Ignoro respuesta: nivel ya finalizado.")
		return

	# Acepta solo si viene del panel ACTUAL (por ID)
	if from_panel_id != -1 and _panel_actual != null:
		var actual_id: int = _panel_actual.get_instance_id()
		if from_panel_id != actual_id:
			if debug_verbose: print("[Gestor] Ignoro respuesta de panel antiguo (", from_panel_id, " != ", actual_id, ")")
			return

	if correcta:
		_correctas += 1
		_puntaje += 100

	if debug_verbose:
		print("[Gestor] Respuesta índice ", _i, " -> correcta=", correcta, "  detalle=", detalle)

	_i += 1
	if _i >= preguntas.size():
		_emitir_final()
	else:
		_mostrar_pregunta_actual()

func _emitir_final() -> void:
	_finalizado = true
	emit_signal("progreso_actualizado", preguntas.size(), _correctas, _puntaje, preguntas.size())
	emit_signal("nivel_completado", _puntaje, _correctas, preguntas.size())
	if debug_verbose:
		print("[Gestor] Emitido nivel_completado: puntaje=", _puntaje, " correctas=", _correctas, " total=", preguntas.size())

# ===================== Util paneles =====================
func _instanciar_panel_por_tipo(tipo: String) -> Control:
	var scene: PackedScene = null
	match tipo:
		"opcion_multiple", "opcion multiple", "multiple":
			scene = panel_opcion_multiple if panel_opcion_multiple != null else _load_scene(FALLBACK_RUTAS["opcion_multiple"])
		"vf", "verdadero_falso", "verdadero/falso", "verdadero-falso":
			scene = panel_verdadero_falso if panel_verdadero_falso != null else _load_scene(FALLBACK_RUTAS["verdadero_falso"])
		"completar", "rellenar":
			scene = panel_completar if panel_completar != null else _load_scene(FALLBACK_RUTAS["completar"])
		"asociar", "emparejar", "match":
			scene = panel_asociar if panel_asociar != null else _load_scene(FALLBACK_RUTAS["asociar"])
		_:
			scene = null
	if scene == null:
		if debug_verbose: print("[Gestor] No hay PackedScene para tipo: ", tipo)
		return null
	return scene.instantiate() as Control

func _load_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path):
		return load(path) as PackedScene
	if debug_verbose: print("[Gestor] No existe recurso: ", path)
	return null

func _limpiar_panel_anterior() -> void:
	if _panel_actual and is_instance_valid(_panel_actual):
		_panel_actual.queue_free()
	_panel_actual = null

func _ocupar_todo(ctrl: Control) -> void:
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT, true)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	ctrl.visible = true
	ctrl.modulate.a = 1.0

# ======== Autoconexión (bridge + fallbacks + IDs) ========
func _autoconectar_botones_panel(panel: Control, tipo: String, panel_id: int) -> void:
	var btn_conf: BaseButton = panel.find_child("BtnConfirmar", true, false) as BaseButton
	if btn_conf == null:
		btn_conf = panel.find_child("BtnComprobar", true, false) as BaseButton

	if btn_conf != null:
		var wr: WeakRef = weakref(panel)  # referencia débil
		var bridge: Callable = Callable(self, "_bridge_confirmar").bind(wr, tipo, panel_id)
		if btn_conf.pressed.is_connected(bridge):
			btn_conf.pressed.disconnect(bridge)
		btn_conf.pressed.connect(bridge)
		if debug_verbose: print("[Gestor] Bridge: BtnConfirmar conectado con WeakRef.")
	else:
		if debug_verbose: print("[Gestor] No encontré botón Confirmar/Comprobar en el panel.")

	# Pista si el panel la expone
	var btn_pista: BaseButton = panel.find_child("BtnPista", true, false) as BaseButton
	if btn_pista != null:
		if panel.has_method("_on_pista"):
			var cp1: Callable = Callable(panel, "_on_pista")
			if not btn_pista.pressed.is_connected(cp1): btn_pista.pressed.connect(cp1)
		elif panel.has_method("_on_btn_pista"):
			var cp2: Callable = Callable(panel, "_on_btn_pista")
			if not btn_pista.pressed.is_connected(cp2): btn_pista.pressed.connect(cp2)

# ======== Bridge Confirmar (resuelve WeakRef, usa IDs) ========
func _bridge_confirmar(wr: WeakRef, tipo: String, panel_id: int) -> void:
	var panel = null
	if wr != null:
		var obj = wr.get_ref()  # Variant; puede ser null
		if obj != null and is_instance_valid(obj):
			panel = obj  # NO casteamos; trabajamos por duck-typing

	var i0: int = _i

	# Si el panel ya no existe, fuerza avance como incorrecto del panel actual
	if panel == null:
		if debug_verbose: print("[Gestor] Bridge: panel nulo/liberado; force-advance.")
		_on_panel_respondida(false, {"tipo": tipo, "via": "bridge_null"}, panel_id)
		return

	# Llamar al handler del propio panel si existe
	if panel.has_method("_on_btn_confirmar"):
		panel.call("_on_btn_confirmar")
	elif panel.has_method("_on_confirmar"):
		panel.call("_on_confirmar")

	await get_tree().process_frame
	if _i != i0:
		return  # el panel emitió y avanzamos

	# Fallback por tipo
	match tipo:
		"asociar", "emparejar", "match":
			_fallback_confirmar_asociar(panel, panel_id)
		"opcion_multiple", "opcion multiple", "multiple":
			_fallback_confirmar_om(panel, panel_id)
		"completar", "rellenar":
			_fallback_confirmar_completar(panel, panel_id)
		"vf", "verdadero_falso", "verdadero/falso", "verdadero-falso":
			_fallback_confirmar_vf(panel, panel_id)
		_:
			_on_panel_respondida(false, {"tipo": tipo, "via": "fallback_desconocido"}, panel_id)

# --------- FALLBACKS (sin casteos, validando) ----------
func _fallback_confirmar_asociar(panel, panel_id: int) -> void:
	if panel == null or not is_instance_valid(panel):
		_on_panel_respondida(false, {"tipo":"asociar","via":"fallback_null"}, panel_id)
		return

	var pares_elegidos: Array = []
	if panel.has_method("get_pares_elegidos"):
		pares_elegidos = panel.call("get_pares_elegidos")
	else:
		var v = panel.get("_pares_elegidos")
		if typeof(v) == TYPE_ARRAY: pares_elegidos = v

	var arr_src = _pregunta_actual.get("pares", [])
	var pares_correctos: Array[Dictionary] = _norm_pares(arr_src)

	var mapa: Dictionary = {}
	for d in pares_correctos:
		mapa[String(d.get("term",""))] = String(d.get("def",""))

	var correctas: int = 0
	for e in pares_elegidos:
		if typeof(e) == TYPE_DICTIONARY:
			var t: String = String(e.get("term",""))
			var df: String = String(e.get("def",""))
			if mapa.has(t) and mapa[t] == df: correctas += 1

	var total: int = pares_correctos.size()
	var todas: bool = (total > 0 and correctas == total)

	var detalle: Dictionary = {
		"tipo": "asociar",
		"pares_elegidos": pares_elegidos.duplicate(),
		"pares_correctos": pares_correctos.duplicate(),
		"correctas": correctas,
		"total": total,
		"via": "fallback_gestor"
	}
	if debug_verbose: print("[Gestor][Fallback Asociar] elegidos=", pares_elegidos, "  correctas=", correctas, "/", total)
	_on_panel_respondida(todas, detalle, panel_id)

func _norm_pares(v) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(v) != TYPE_ARRAY: return out
	for e in (v as Array):
		if typeof(e) == TYPE_DICTIONARY:
			var dd: Dictionary = e
			var t: String = String(dd.get("term", dd.get("termino","")))
			var d: String = String(dd.get("def",  dd.get("definicion","")))
			if t != "" and d != "": out.append({"term": t, "def": d})
	return out

func _fallback_confirmar_om(panel, panel_id: int) -> void:
	if panel == null or not is_instance_valid(panel):
		_on_panel_respondida(false, {"tipo":"opcion_multiple","via":"fallback_null"}, panel_id)
		return
	var seleccion: String = _find_selected_option_text(panel)
	var correcta_txt: String = String(_pregunta_actual.get("respuesta", _pregunta_actual.get("correcta","")))
	var es_correcta: bool = (seleccion != "" and seleccion == correcta_txt)
	var detalle := {"tipo":"opcion_multiple","seleccion":seleccion,"respuesta":correcta_txt,"via":"fallback_gestor"}
	_on_panel_respondida(es_correcta, detalle, panel_id)

func _find_selected_option_text(node) -> String:
	if node == null or not is_instance_valid(node): return ""
	for child in node.get_children():
		if not is_instance_valid(child): continue
		var b = child
		if b is Button:
			var bb: Button = b
			if bb.toggle_mode and bb.button_pressed:
				return bb.text
		var nested: String = _find_selected_option_text(child)
		if nested != "": return nested
	return ""

func _fallback_confirmar_completar(panel, panel_id: int) -> void:
	if panel == null or not is_instance_valid(panel):
		_on_panel_respondida(false, {"tipo":"completar","via":"fallback_null"}, panel_id)
		return
	var entrada_txt: String = ""
	if panel.has_method("_get_input_text"):
		entrada_txt = panel.call("_get_input_text")
	else:
		var n = panel.find_child("TxtEntrada", true, false)
		if n is LineEdit: entrada_txt = (n as LineEdit).text
		elif n is TextEdit: entrada_txt = (n as TextEdit).text
	var resp: String = String(_pregunta_actual.get("respuesta", _pregunta_actual.get("correcta","")))
	var es_correcta: bool = (entrada_txt.strip_edges().to_lower() == resp.strip_edges().to_lower())
	var detalle := {"tipo":"completar","entrada":entrada_txt,"respuesta":resp,"via":"fallback_gestor"}
	_on_panel_respondida(es_correcta, detalle, panel_id)

func _fallback_confirmar_vf(panel, panel_id: int) -> void:
	if panel == null or not is_instance_valid(panel):
		_on_panel_respondida(false, {"tipo":"vf","via":"fallback_null"}, panel_id)
		return
	var val = _find_vf_selection(panel)
	var resp_v = _pregunta_actual.get("respuesta")
	var es_correcta: bool = (val == resp_v)
	var detalle := {"tipo":"vf","seleccion":val,"respuesta":resp_v,"via":"fallback_gestor"}
	_on_panel_respondida(es_correcta, detalle, panel_id)

func _find_vf_selection(node):
	if node == null or not is_instance_valid(node): return null
	for child in node.get_children():
		if not is_instance_valid(child): continue
		if child is Button:
			var b: Button = child
			if b.toggle_mode and b.button_pressed:
				var t: String = b.text.strip_edges().to_lower()
				if t.find("verdadero") != -1 or t.find("true") != -1: return true
				if t.find("falso") != -1 or t.find("false") != -1: return false
		var v = _find_vf_selection(child)
		if v != null: return v
	return null

# ===================== Contenedor robusto =====================
func _asegurar_contenedor() -> void:
	if String(contenedor_path) != "":
		var n: Node = get_node_or_null(contenedor_path)
		if n != null and n is Control: contenedor = n as Control
	if contenedor == null: contenedor = get_node_or_null("Contenedor") as Control
	if contenedor == null: contenedor = get_node_or_null("VBoxContainer/Contenedor") as Control
	if contenedor == null: contenedor = get_node_or_null("Root/Contenedor") as Control
	if contenedor == null: contenedor = get_node_or_null("Contenido/Contenedor") as Control
	if contenedor == null:
		contenedor = VBoxContainer.new(); contenedor.name = "Contenedor"; add_child(contenedor)
	contenedor.set_anchors_preset(Control.PRESET_FULL_RECT, true)
	contenedor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenedor.size_flags_vertical   = Control.SIZE_EXPAND_FILL
	contenedor.visible = true
	contenedor.modulate.a = 1.0
	if debug_verbose: print("[Gestor] Contenedor = ", contenedor, " (path=", contenedor.get_path(), ")")

# ===================== Demo =====================
func _demo_questions() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	arr.append({
		"tipo": "opcion_multiple",
		"enunciado": "¿Cuál de estas acciones ayuda al planeta?",
		"opciones": ["Tirar basura al río","Reciclar papel","Dejar luces encendidas","Quemar hojas"],
		"respuesta": "Reciclar papel",
		"barajar": true
	})
	arr.append({
		"tipo": "vf",
		"enunciado": "Las plantas producen oxígeno.",
		"respuesta": true
	})
	arr.append({
		"tipo": "completar",
		"enunciado": "La regla de las tres R es: Reducir, Reutilizar y _____.",
		"respuesta": "Reciclar",
		"pista": "Empieza con R"
	})
	arr.append({
		"tipo": "asociar",
		"enunciado": "Empareja cada término con su definición:",
		"pares": [
			{"termino":"Reciclar",        "definicion":"Convertir residuos en nuevos productos"},
			{"termino":"Ahorrar agua",    "definicion":"Usar solo la necesaria"},
			{"termino":"Basura orgánica", "definicion":"Restos de comida y plantas"}
		],
		"barajar_derecha": true
	})
	return arr
