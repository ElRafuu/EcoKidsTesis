# PanelCompletar.gd — Godot 4.4.1
# Versión ligera: respeta layout, sin uso de get_position_in_parent.
# Acepta LineEdit o TextEdit como entrada. Envía respondida(correcta, detalle).

extends PanelBasePregunta
class_name PanelCompletar

@export var debug_verbose: bool = false
@export var comparar_estricto: bool = true     # si es false, compara normalizando tildes/espacios
@export var ignorar_mayusculas: bool = true    # ignora mayúsculas/minúsculas al comparar

# ---------- Referencias UI ----------
var lbl_enunciado: Label
var entrada: Node                 # LineEdit o TextEdit
var btn_pista: Button
var btn_confirmar: Button

# ---------- Datos ----------
var _enunciado: String = ""
var _respuesta: String = ""
var _pista: String = ""

# ---------- Callback opcional (Gestor puede inyectarlo) ----------
var _respond_cb: Callable = Callable()
func set_respond_callback(cb: Callable) -> void:
	_respond_cb = cb

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	# Enunciado
	lbl_enunciado = _first_non_null([
		_n(["VBoxContainer/LblEnunciado","LblEnunciado","Enunciado"])
	]) as Label

	# Entrada (LineEdit o TextEdit)
	entrada = _first_non_null([
		_n(["VBoxContainer/TxtEntrada","TxtEntrada"]),
		_find_first_desc_of_type(self, LineEdit),
		_find_first_desc_of_type(self, TextEdit)
	])

	# Pista (opcional)
	btn_pista = _first_non_null([
		_n(["VBoxContainer/HBoxContainer/BtnPista","BtnPista","Pista"])
	]) as Button
	if btn_pista and not btn_pista.pressed.is_connected(_on_pista):
		btn_pista.pressed.connect(_on_pista)

	# Confirmar (BtnComprobar o BtnConfirmar)
	btn_confirmar = _first_non_null([
		_n(["VBoxContainer/HBoxContainer/BtnComprobar",
			"VBoxContainer/HBoxContainer/BtnConfirmar",
			"BtnComprobar","BtnConfirmar"])
	]) as Button
	if btn_confirmar and not btn_confirmar.pressed.is_connected(_on_confirmar):
		btn_confirmar.pressed.connect(_on_confirmar)
	elif btn_confirmar == null:
		push_warning("PanelCompletar: no se encontró botón de confirmar (BtnComprobar/BtnConfirmar).")

	# Oculta feedback por defecto (el resumen final lo hace ResultsOverlay)
	ocultar_feedback()

	if debug_verbose:
		print("[PanelCompletar] lbl_enunciado:", lbl_enunciado,
			  " entrada:", entrada, " pista:", btn_pista, " confirmar:", btn_confirmar)

# ================= API =================
# Acepta Dictionary u Object con claves: enunciado:String, respuesta:String, pista:String (opcional)
func set_pregunta(p: Variant) -> void:
	var d: Dictionary = _norm(p)

	_enunciado = String(d.get("enunciado",""))
	_respuesta = String(d.get("respuesta",""))
	_pista     = String(d.get("pista",""))

	if lbl_enunciado:
		if _enunciado != "":
			lbl_enunciado.text = _enunciado
		else:
			lbl_enunciado.text = "Escribe la palabra que falta."

	_set_input_text("")
	_grab_input_focus()
	ocultar_feedback()

# ================= Interacción =================
func _on_pista() -> void:
	if _pista != "":
		feedback_hint(_pista)
	else:
		feedback_hint("Fíjate en el contexto de la frase.")

func _on_confirmar() -> void:
	var entrada_txt: String = _get_input_text().strip_edges()
	var resp_txt: String = _respuesta.strip_edges()

	if ignorar_mayusculas:
		entrada_txt = entrada_txt.to_lower()
		resp_txt = resp_txt.to_lower()

	var correcta: bool
	if comparar_estricto:
		correcta = (entrada_txt.length() > 0 and entrada_txt == resp_txt)
	else:
		var nt1: String = _norm_str(entrada_txt)
		var nt2: String = _norm_str(resp_txt)
		correcta = (nt1 != "" and nt1 == nt2)

	# Sin feedback inline al confirmar (se muestra todo en ResultsOverlay).
	reproducir_sfx()

	var detalle: Dictionary = {
		"enunciado": _enunciado,
		"entrada": _get_input_text(),
		"respuesta": _respuesta
	}
	emitir_respuesta(correcta, detalle)

	# Seguridad extra: callback del Gestor (si lo inyectó) y burbujeo al padre.
	if _respond_cb.is_valid():
		_respond_cb.call_deferred(correcta, detalle)
	else:
		var parent: Node = get_parent()
		if parent and parent.has_method("_on_panel_respondida"):
			parent.call_deferred("_on_panel_respondida", correcta, detalle)

# ================= Util: entrada =================
func _get_input_text() -> String:
	if entrada == null:
		return ""
	if entrada is LineEdit:
		return (entrada as LineEdit).text
	if entrada is TextEdit:
		return (entrada as TextEdit).text
	return ""

func _set_input_text(t: String) -> void:
	if entrada == null:
		return
	if entrada is LineEdit:
		(entrada as LineEdit).text = t
	elif entrada is TextEdit:
		(entrada as TextEdit).text = t

func _grab_input_focus() -> void:
	if entrada == null:
		return
	if entrada is LineEdit:
		(entrada as LineEdit).grab_focus()
	elif entrada is TextEdit:
		(entrada as TextEdit).grab_focus()

# ================= Normalización =================
func _norm(v: Variant) -> Dictionary:
	var out: Dictionary = {"enunciado":"", "respuesta":"", "pista":""}

	if typeof(v) == TYPE_DICTIONARY:
		var dd: Dictionary = v
		out.enunciado = String(dd.get("enunciado",""))

		var r: Variant = dd.get("respuesta")
		if r == null:
			r = dd.get("correcta")
		if r != null:
			out.respuesta = String(r)
		else:
			out.respuesta = ""

		var h: Variant = dd.get("pista")
		if h == null:
			h = dd.get("hint")
		if h != null:
			out.pista = String(h)
		else:
			out.pista = ""

	elif v is Object:
		var o: Object = v
		out.enunciado = String(o.get("enunciado"))

		var r2: Variant = o.get("respuesta")
		if r2 == null:
			r2 = o.get("correcta")
		if r2 != null:
			out.respuesta = String(r2)
		else:
			out.respuesta = ""

		var h2: Variant = o.get("pista")
		if h2 == null:
			h2 = o.get("hint")
		if h2 != null:
			out.pista = String(h2)
		else:
			out.pista = ""

	return out

# Normaliza tildes y espacios dobles
func _norm_str(s: String) -> String:
	var t: String = s.strip_edges().to_lower()
	t = t.replace("á","a")
	t = t.replace("é","e")
	t = t.replace("í","i")
	t = t.replace("ó","o")
	t = t.replace("ú","u")
	t = t.replace("ñ","n")
	while t.find("  ") != -1:
		t = t.replace("  "," ")
	return t

# ================= Buscadores robustos (sin tocar layout) =================
func _n(paths: Array[String]) -> Node:
	for p in paths:
		var n: Node = get_node_or_null(p)
		if n:
			return n
	for p in paths:
		var name_only: String = p.get_file()
		if name_only == "":
			name_only = p
		var n2: Node = find_child(name_only, true, false)
		if n2:
			return n2
	return null

func _find_first_desc_of_type(root: Node, cls: Variant) -> Node:
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back() as Node
		for c in node.get_children():
			stack.push_back(c)
			if is_instance_of(c, cls):
				return c
	return null

func _first_non_null(arr: Array) -> Node:
	for x in arr:
		if x != null:
			return x
	return null
