# PanelVF.gd — Godot 4.4.1
# Verdadero/Falso robusto: respeta layout, auto-avance si no hay botón Confirmar.

extends PanelBasePregunta
class_name PanelVF

@export var debug_verbose: bool = false
@export var avanzar_al_seleccionar: bool = true   # si no hay confirmar, avanza al elegir

# ====== Referencias UI ======
var lbl_enunciado: Label
var btn_true: Button
var btn_false: Button
var btn_pista: Button
var btn_confirmar: Button

# ====== Datos ======
var _enunciado: String = ""
var _respuesta_correcta: bool = true

# ====== Estado ======
var _tiene_seleccion: bool = false
var _seleccion: bool = false

func _ready() -> void:
	# Enunciado (sin tocar tamaño/anclajes)
	lbl_enunciado = _first_non_null([
		_n(["VBoxContainer/LblEnunciado","LblEnunciado","VBoxContainer/Enunciado","Enunciado"])
	]) as Label
	# Botones V/F (por ruta o por texto del botón)
	btn_true = _first_non_null([
		_n(["VBoxContainer/HBoxContainer/BtnVerdadero","BtnVerdadero","Verdadero","True"]),
		_find_button_by_text_contains(["verdadero","true","v"])
	]) as Button

	btn_false = _first_non_null([
		_n(["VBoxContainer/HBoxContainer/BtnFalso","BtnFalso","Falso","False"]),
		_find_button_by_text_contains(["falso","false","f"])
	]) as Button

	# Pista (opcional)
	btn_pista = _first_non_null([
		_n(["VBoxContainer/HBoxContainer2/BtnPista","BtnPista","Pista"]),
		_find_button_by_text_contains(["pista","hint"])
	]) as Button
	if btn_pista:
		btn_pista.pressed.connect(_on_pista)

	# Confirmar (si existe)
	btn_confirmar = _first_non_null([
		_n(["VBoxContainer/HBoxContainer2/BtnConfirmar",
			"VBoxContainer/HBoxContainer2/BtnComprobar",
			"BtnConfirmar","BtnComprobar"]),
		_find_button_by_text_contains(["confirmar","comprobar","siguiente","ok"])
	]) as Button
	if btn_confirmar:
		btn_confirmar.pressed.connect(_on_confirmar)
	else:
		push_warning("PanelVF: no se encontró botón Confirmar/Comprobar; se usará auto-avance al elegir.")

	# Conexiones V/F (sin modificar visuals)
	if btn_true:
		_config_btn_vf(btn_true, true)
	if btn_false:
		_config_btn_vf(btn_false, false)

	ocultar_feedback()

	if debug_verbose:
		print("[PanelVF] enunciado:", lbl_enunciado,
			  " true:", btn_true, " false:", btn_false,
			  " pista:", btn_pista, " confirmar:", btn_confirmar)

func _config_btn_vf(b: Button, value: bool) -> void:
	b.toggle_mode = true
	b.pressed.connect(func() -> void:
		# Exclusividad
		if value and btn_false:
			btn_false.button_pressed = false
		if (not value) and btn_true:
			btn_true.button_pressed = false

		_tiene_seleccion = b.button_pressed
		if _tiene_seleccion:
			_seleccion = value
		else:
			_seleccion = false

		# Auto-avance si no hay confirmar o así se configuró
		if _tiene_seleccion and (btn_confirmar == null) and avanzar_al_seleccionar:
			_on_confirmar()
	)

# ================= API =================
# Acepta: {enunciado:String, respuesta:bool | "v"/"f"/"verdadero"/"falso"}
func set_pregunta(p: Variant) -> void:
	var d := _norm(p)

	_enunciado = String(d.get("enunciado",""))
	_respuesta_correcta = bool(d.get("respuesta", true))

	if lbl_enunciado:
		if _enunciado != "":
			lbl_enunciado.text = _enunciado
		else:
			lbl_enunciado.text = "¿Es verdadero o falso?"

	# Reset
	_tiene_seleccion = false
	_seleccion = false
	if btn_true:  btn_true.button_pressed = false
	if btn_false: btn_false.button_pressed = false
	ocultar_feedback()

# ================= Normalización =================
func _norm(v: Variant) -> Dictionary:
	var out: Dictionary = {"enunciado":"", "respuesta": true}

	if typeof(v) == TYPE_DICTIONARY:
		var dd: Dictionary = v
		out.enunciado = String(dd.get("enunciado",""))
		out.respuesta = _to_bool(dd.get("respuesta", true))
	elif v is Object:
		var o: Object = v
		out.enunciado = String(o.get("enunciado"))
		out.respuesta = _to_bool(o.get("respuesta"))

	return out

func _to_bool(v: Variant) -> bool:
	if typeof(v) == TYPE_BOOL:
		return bool(v)
	var s := String(v).strip_edges().to_lower()
	if s == "v" or s == "verdadero" or s == "true":
		return true
	if s == "f" or s == "falso" or s == "false":
		return false
	return true

# ================= Interacción =================
func _on_pista() -> void:
	feedback_hint("Piensa si la afirmación coincide con lo que sabes.")

func _on_confirmar() -> void:
	if not _tiene_seleccion:
		feedback_error("Elige Verdadero o Falso.")
		return

	var correcta := (_seleccion == _respuesta_correcta)
	# Si no quieres feedback inline, deja comentado:
	# if correcta: feedback_ok("¡Correcto!")
	# else:        feedback_error("Revisa la afirmación.")
	reproducir_sfx()

	var detalle: Dictionary = {
		"seleccion": _seleccion,
		"respuesta": _respuesta_correcta
	}
	emitir_respuesta(correcta, detalle)

# ================= Utiles búsqueda (sin tocar layout) =================
func _n(paths: Array[String]) -> Node:
	for p in paths:
		var n := get_node_or_null(p)
		if n:
			return n
	for p in paths:
		var name_only := p.get_file()
		if name_only == "":
			name_only = p
		var n2 := find_child(name_only, true, false)
		if n2:
			return n2
	return null

func _find_button_by_text_contains(words: Array[String]) -> Button:
	var stack: Array = [self]
	while not stack.is_empty():
		var node := stack.pop_back() as Node
		for c in node.get_children():
			stack.push_back(c)
			var b := c as Button
			if b:
				var txt := b.text.strip_edges().to_lower()
				for w in words:
					if txt.find(String(w).to_lower()) != -1:
						return b
	return null

func _first_non_null(arr: Array) -> Node:
	for x in arr:
		if x != null:
			return x
	return null
