# PanelAsociar.gd — Godot 4.4.1
# Confirmar -> ir DIRECTO a res://ui/ResultsOverlay.tscn (sin Gestor).
# Mantiene tu layout (columnas alineadas).

extends PanelBasePregunta
class_name PanelAsociar

@export var barajar_derecha_por_defecto: bool = true
@export var boton_min_h: int = 84
@export var debug_verbose: bool = false

@onready var lbl_enunciado: Label            = $VBoxContainer/LblEnunciado
@onready var hb_cols: HBoxContainer          = $VBoxContainer/HBoxContainer
@onready var sc_izq: ScrollContainer         = $VBoxContainer/HBoxContainer/ScrollContainer
@onready var sc_der: ScrollContainer         = $VBoxContainer/HBoxContainer/ScrollContainer2
@onready var col_izq: VBoxContainer          = $VBoxContainer/HBoxContainer/ScrollContainer/ColIzq
@onready var col_der: VBoxContainer          = $VBoxContainer/HBoxContainer/ScrollContainer2/ColDer
@onready var lbl_feedback: Label             = $VBoxContainer/LblFeedback

var btn_confirmar: BaseButton
var btn_pista: BaseButton

var _pares_correctos: Array[Dictionary] = []
var _btns_izq: Array[Button] = []
var _btns_der: Array[Button] = []
var _sel_izq: Button = null
var _sel_der: Button = null
var _pares_elegidos: Array[Dictionary] = []
var _pista_txt: String = ""

func get_pares_elegidos() -> Array:
	return _pares_elegidos.duplicate(true)

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	if hb_cols:
		hb_cols.alignment = BoxContainer.ALIGNMENT_BEGIN
	for sc in [sc_izq, sc_der]:
		if sc:
			sc.clip_contents = true
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc.size_flags_vertical   = Control.SIZE_EXPAND_FILL
			sc.size_flags_stretch_ratio = 1.0
	for col in [col_izq, col_der]:
		if col:
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.size_flags_vertical   = Control.SIZE_EXPAND_FILL
			col.alignment = BoxContainer.ALIGNMENT_BEGIN

	if lbl_feedback:
		lbl_feedback.visible = false
		lbl_feedback.text = ""

	_wire_buttons()

# ================= API =================
func set_pregunta(p: Variant) -> void:
	var d: Dictionary = p as Dictionary
	var enu: String = String(d.get("enunciado", "Empareja cada término con su definición:"))
	_pista_txt = String(d.get("pista",""))

	_pares_correctos = _normalizar_pares(d.get("pares"))
	var barajar_der: bool = bool(d.get("barajar_derecha", barajar_derecha_por_defecto))

	if lbl_enunciado:
		lbl_enunciado.text = enu
	if lbl_feedback:
		lbl_feedback.visible = false
		lbl_feedback.text = ""

	var terms: Array[String] = []
	var defs: Array[String] = []
	for it in _pares_correctos:
		terms.append(String(it.get("term","")))
		defs.append(String(it.get("def","")))
	if barajar_der:
		defs.shuffle()

	_poblar_columnas(terms, defs)
	_sel_izq = null
	_sel_der = null
	_pares_elegidos.clear()

# ================= UI =================
func _normalizar_pares(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(v) != TYPE_ARRAY:
		return out
	for e in (v as Array):
		if typeof(e) == TYPE_DICTIONARY:
			var dd: Dictionary = e
			var t: String = String(dd.get("term", dd.get("termino","")))
			var d: String = String(dd.get("def",  dd.get("definicion","")))
			if t != "" and d != "":
				out.append({"term": t, "def": d})
	return out

func _poblar_columnas(terms: Array[String], defs: Array[String]) -> void:
	if col_izq == null or col_der == null:
		push_warning("PanelAsociar: columnas no asignadas; no puedo poblar botones.")
		return

	for c in col_izq.get_children(): c.queue_free()
	for c in col_der.get_children(): c.queue_free()
	_btns_izq.clear()
	_btns_der.clear()

	for t in terms:
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, boton_min_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_izq.add_child(b)
		_btns_izq.append(b)
		b.toggled.connect(func(on: bool) -> void:
			for x in _btns_izq:
				if x != b:
					x.button_pressed = false
			_sel_izq = b if on else null
			_intentar_formar_par()
		)

	for d in defs:
		var b2 := Button.new()
		b2.text = d
		b2.toggle_mode = true
		b2.custom_minimum_size = Vector2(0, boton_min_h)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_der.add_child(b2)
		_btns_der.append(b2)
		b2.toggled.connect(func(on: bool) -> void:
			for x in _btns_der:
				if x != b2:
					x.button_pressed = false
			_sel_der = b2 if on else null
			_intentar_formar_par()
		)

func _intentar_formar_par() -> void:
	if _sel_izq and _sel_der:
		_pares_elegidos.append({"term": _sel_izq.text, "def": _sel_der.text})
		_sel_izq.disabled = true
		_sel_der.disabled = true
		_sel_izq.button_pressed = false
		_sel_der.button_pressed = false
		_sel_izq = null
		_sel_der = null

# ================= Botones =================
func _wire_buttons() -> void:
	# Confirmar
	btn_confirmar = find_child("BtnConfirmar", true, false) as BaseButton
	if btn_confirmar == null:
		btn_confirmar = find_child("BtnComprobar", true, false) as BaseButton
	if btn_confirmar == null:
		btn_confirmar = _find_button_by_text(["confirmar","comprobar"])

	if btn_confirmar:
		var my_cb := Callable(self, "_on_btn_confirmar")
		if not btn_confirmar.pressed.is_connected(my_cb):
			btn_confirmar.pressed.connect(_on_btn_confirmar)

		# Desconecta cualquier otro callback del botón (bridge del Gestor, etc.)
		var conns: Array = btn_confirmar.pressed.get_connections()
		for info in conns:
			var cb: Callable = info.callable
			if cb.get_object() != self:
				btn_confirmar.pressed.disconnect(cb)

		# Extra: si el Gestor auto-conectó un bridge conocido, lo quitamos explícito
		var gestor_bridge := _find_ancestor_with_method("_bridge_confirmar")
		if gestor_bridge:
			var gcb := Callable(gestor_bridge, "_bridge_confirmar")
			if btn_confirmar.pressed.is_connected(gcb):
				btn_confirmar.pressed.disconnect(gcb)

		if debug_verbose:
			print("[Asociar] Confirmar conectado y aislado: ", btn_confirmar)
	else:
		push_warning("PanelAsociar: no encontré botón Confirmar/Comprobar.")

	# Pista
	btn_pista = find_child("BtnPista", true, false) as BaseButton
	if btn_pista == null:
		btn_pista = _find_button_by_text(["pista","ayuda","hint"])
	if btn_pista:
		var pista_cb := Callable(self, "_on_btn_pista")
		if not btn_pista.pressed.is_connected(pista_cb):
			btn_pista.pressed.connect(_on_btn_pista)

func _find_button_by_text(candidates: Array[String]) -> BaseButton:
	var lowered := PackedStringArray()
	for s in candidates:
		lowered.push_back(s.to_lower())
	var all_btns: Array[Node] = _collect_buttons(self)
	for n in all_btns:
		var b: BaseButton = n as BaseButton
		if b:
			var txt: String = b.text.to_lower()
			for key in lowered:
				if txt.find(key) != -1:
					return b
	return null

func _collect_buttons(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.push_back(c)
			if c is BaseButton:
				out.append(c)
	return out

# ================= Acciones =================
func _on_btn_confirmar() -> void:
	# 1) ¿Este panel está completamente correcto?
	var mapa: Dictionary = {}
	for d in _pares_correctos:
		mapa[String(d.get("term",""))] = String(d.get("def",""))

	var correctas_par: int = 0
	for e in _pares_elegidos:
		if typeof(e) == TYPE_DICTIONARY:
			var t: String = String(e.get("term",""))
			var df: String = String(e.get("def",""))
			if mapa.has(t) and mapa[t] == df:
				correctas_par += 1

	var total_par: int = _pares_correctos.size()
	var todas_correctas: bool = (total_par > 0 and correctas_par == total_par)

	# 2) Lee el acumulado del Gestor y súmale este panel
	var gestor := _find_ancestor_with_method("_on_panel_respondida")
	var corr_total: int = 0
	var punt_total: int = 0
	var total_pregs: int = 1

	if gestor != null:
		var v1 = gestor.get("_correctas"); if v1 != null: corr_total = int(v1)
		var v2 = gestor.get("_puntaje");   if v2 != null: punt_total = int(v2)
		var v3 = gestor.get("preguntas")
		if v3 != null and typeof(v3) == TYPE_ARRAY:
			total_pregs = (v3 as Array).size()

	if todas_correctas:
		corr_total += 1
		punt_total += 100

	# 3) Cambia al overlay (usar SIEMPRE el SceneTree global y en diferido)
	var st := Engine.get_main_loop() as SceneTree
	if st == null:
		push_warning("PanelAsociar: no hay SceneTree para cambiar de escena.")
		return

	# Nivel actual (para 'Reintentar')
	var nivel_path: String = ""
	if st.current_scene:
		nivel_path = st.current_scene.scene_file_path

	var payload := {
		"puntaje": punt_total,
		"correctas": corr_total,
		"total": total_pregs,
		"tiempo": -1,
		"nivel_path": nivel_path
	}
	st.set_meta("results_payload", payload)

	# Deja que terminen callbacks y cambia de escena en el SceneTree
	st.call_deferred("change_scene_to_file", "res://ui/ResultsOverlay.tscn")

func _on_btn_pista() -> void:
	if not lbl_feedback:
		return
	var total_pairs: int = _pares_correctos.size()
	var hechos: int = _pares_elegidos.size()
	var faltan: int = max(0, total_pairs - hechos)
	var base: String = _pista_txt if _pista_txt != "" else "Empareja cada término con su definición."
	lbl_feedback.visible = true
	lbl_feedback.text = "%s\nTe faltan %d emparejos." % [base, faltan]

# ================= Util =================
func _find_ancestor_with_method(method_name: String) -> Node:
	var n: Node = get_parent()
	while n != null:
		if n.has_method(method_name):
			return n
		n = n.get_parent()
	return null
