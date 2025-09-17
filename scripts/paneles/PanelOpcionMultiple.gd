# res://scripts/paneles/PanelOpcionMultiple.gd
# Godot 4.4.1 — Acoplado a tu layout real. Confirmar no muestra feedback; solo emite resultado.

extends PanelBasePregunta
class_name PanelOpcionMultiple

@export var barajar_por_defecto: bool = true
@export var btn_min_w: int = 560
@export var btn_min_h: int = 84

# --- Referencias EXACTAS (según tu escena) ---
@onready var lbl_enunciado: Label         = $MarginContainer/VBoxContainer/LblEnunciado
@onready var grid_opciones: GridContainer = $MarginContainer/VBoxContainer/GridOpciones
@onready var lbl_feedback: Label          = $MarginContainer/VBoxContainer/LblFeedback
@onready var btn_pista: Button            = $MarginContainer/VBoxContainer/HBoxContainer/BtnPista
@onready var btn_confirmar: Button        = $MarginContainer/VBoxContainer/HBoxContainer/BtnConfirmar

# --- Datos/estado ---
var _opciones: Array[String] = []
var _respuesta_correcta: String = ""
var _pista_txt: String = ""
var _barajar: bool = true
var _seleccion: String = ""

# Callback opcional que inyecta el Gestor
var _respond_cb: Callable = Callable()
func set_respond_callback(cb: Callable) -> void:
	_respond_cb = cb

func _enter_tree() -> void:
	# Asegura que responde aunque el árbol esté en pausa
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if lbl_feedback:
		lbl_feedback.visible = false
		lbl_feedback.text = ""

	if btn_pista and not btn_pista.pressed.is_connected(_on_pista):
		btn_pista.pressed.connect(_on_pista)
	if btn_confirmar and not btn_confirmar.pressed.is_connected(_on_confirmar):
		btn_confirmar.pressed.connect(_on_confirmar)

	# Seguridad: si no fijaste columnas del Grid, usa 2
	if grid_opciones and grid_opciones.columns <= 0:
		grid_opciones.columns = 2

	# Si ya hay botones en tu Grid, NO borro nada: solo los cableo
	_cablear_botones_existentes()

# ================= API =================
# { enunciado:String, opciones|respuestas:Array[String], respuesta|correcta:String, pista?:String, barajar?:bool }
func set_pregunta(p: Variant) -> void:
	var d := _norm(p)

	var enunciado: String = String(d.get("enunciado",""))
	_opciones = _to_str_array(d.get("opciones", []))
	_respuesta_correcta = String(d.get("respuesta",""))
	_pista_txt = String(d.get("pista",""))
	_barajar = bool(d.get("barajar", barajar_por_defecto))

	if lbl_enunciado:
		lbl_enunciado.text = enunciado if enunciado != "" else "Selecciona la respuesta correcta."

	_seleccion = ""
	if lbl_feedback:
		lbl_feedback.visible = false
		lbl_feedback.text = ""

	if _hay_botones_en_grid():
		_cablear_botones_existentes()  # usa los que ya están en escena
	else:
		_poblar_opciones_desde_datos() # crea los botones a partir de la pregunta

# ================= Normalización =================
func _norm(v: Variant) -> Dictionary:
	var out: Dictionary = {"enunciado":"", "opciones":[], "respuesta":"", "barajar":barajar_por_defecto, "pista":""}
	if typeof(v) == TYPE_DICTIONARY:
		var dd: Dictionary = v
		out.enunciado = String(dd.get("enunciado",""))
		var arr: Variant = dd.get("opciones") if dd.has("opciones") else dd.get("respuestas")
		out.opciones = _to_str_array(arr)
		var corr: Variant = dd.get("respuesta") if dd.has("respuesta") else dd.get("correcta")
		out.respuesta = String(corr) if corr != null else ""
		var bj: Variant = dd.get("barajar")
		out.barajar = bool(bj) if bj != null else barajar_por_defecto
		var pista_v: Variant = dd.get("pista")
		out.pista = String(pista_v) if pista_v != null else ""
	elif v is Object:
		var o: Object = v
		out.enunciado = String(o.get("enunciado"))
		var arr2: Variant = o.get("opciones")
		if arr2 == null: arr2 = o.get("respuestas")
		out.opciones = _to_str_array(arr2)
		var corr2: Variant = o.get("respuesta")
		if corr2 == null: corr2 = o.get("correcta")
		out.respuesta = String(corr2) if corr2 != null else ""
		var bj2: Variant = o.get("barajar")
		out.barajar = bool(bj2) if bj2 != null else barajar_por_defecto
		var pista2: Variant = o.get("pista")
		out.pista = String(pista2) if pista2 != null else ""
	return out

func _to_str_array(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(v) != TYPE_ARRAY: return out
	for e in (v as Array):
		out.append(String(e))
	return out

# ================= UI =================
func _hay_botones_en_grid() -> bool:
	if grid_opciones == null: return false
	for n in grid_opciones.get_children():
		if n is Button: return true
	return false

func _cablear_botones_existentes() -> void:
	if grid_opciones == null: return
	var derivadas: Array[String] = []
	for n in grid_opciones.get_children():
		var b: Button = n as Button
		if b:
			derivadas.append(b.text)
			b.toggle_mode = true
			# Asegura exclusividad y guarda la selección
			if not b.toggled.is_connected(_on_toggle_wrapper):
				b.toggled.connect(_on_toggle_wrapper.bind(b))
	if _opciones.is_empty() and derivadas.size() > 0:
		_opciones = derivadas

func _poblar_opciones_desde_datos() -> void:
	if grid_opciones == null: return
	# Limpiar solo si estamos creando desde datos
	for n in grid_opciones.get_children():
		n.queue_free()

	var lista: Array[String] = _opciones.duplicate()
	if _barajar: lista.shuffle()

	for txt in lista:
		grid_opciones.add_child(_crear_boton_opcion(txt))

func _crear_boton_opcion(texto: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(btn_min_w, btn_min_h)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	b.toggled.connect(_on_toggle_wrapper.bind(b))
	return b

func _on_toggle_wrapper(on: bool, btn: Button) -> void:
	# Exclusividad en GridOpciones
	for n in grid_opciones.get_children():
		var bb: Button = n as Button
		if bb and bb != btn:
			bb.button_pressed = false
	_seleccion = btn.text if on else ""

# ================= Acciones =================
func _on_pista() -> void:
	if lbl_feedback:
		var t: String = _pista_txt if _pista_txt != "" else "Piensa cuál opción cuida mejor el ambiente."
		lbl_feedback.visible = true
		lbl_feedback.text = t

func _on_confirmar() -> void:
	# Si por algún motivo _seleccion está vacío, lo inferimos de los botones
	if _seleccion == "":
		for n in grid_opciones.get_children():
			var b: Button = n as Button
			if b and b.toggle_mode and b.button_pressed:
				_seleccion = b.text
				break
	if _seleccion == "":
		return  # Sin feedback, como pediste

	var es_correcta: bool = (_seleccion == _respuesta_correcta)
	var detalle: Dictionary = {
		"seleccion": _seleccion,
		"respuesta": _respuesta_correcta,
		"opciones": (_opciones.duplicate() if _opciones.size() > 0 else _recoger_textos_de_grid()),
		"total": 1,
		"correctas": (1 if es_correcta else 0)
	}

	# 1) Método del base (si existe en tu PanelBasePregunta)
	if has_method("emitir_respuesta"):
		emitir_respuesta(es_correcta, detalle)
	else:
		# 2) Señal propia (si está declarada en el base)
		if has_signal("respondida"):
			emit_signal("respondida", es_correcta, detalle)

	# 3) Callback del Gestor si lo inyectó
	if _respond_cb.is_valid():
		_respond_cb.call_deferred(es_correcta, detalle)
		return

	# 4) Burbujeo directo al Gestor por si acaso
	var parent := get_parent()
	if parent and parent.has_method("_on_panel_respondida"):
		parent.call_deferred("_on_panel_respondida", es_correcta, detalle)

func _recoger_textos_de_grid() -> Array[String]:
	var out: Array[String] = []
	for n in grid_opciones.get_children():
		var b: Button = n as Button
		if b: out.append(b.text)
	return out
