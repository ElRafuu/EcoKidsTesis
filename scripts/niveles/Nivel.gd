# Nivel.gd — Godot 4.4.1
# Al finalizar el GestorPreguntas, muestra ResultsOverlay en la MISMA escena.
# Usa PackedScene exportable o rutas de fallback si no se asigna por Inspector.

extends Control
class_name Nivel

const OVERLAY_FALLBACK_PATHS := [
	"res://ui/resultsoverlay.tscn",
	"res://ui/ResultsOverlay.tscn",
	"res://ui/overlays/ResultsOverlay.tscn",
	"res://escenas/ResultsOverlay.tscn",
	"res://escenas/resultsoverlay.tscn"
]

@export var debug_verbose: bool = true
# Asigna aquí tu ResultsOverlay.tscn desde el Inspector (recomendado).
@export var results_overlay_scene: PackedScene

var _gestor: Node = null
var _overlay: CanvasLayer = null

func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	# 1) Conecta al Gestor
	_gestor = _find_gestor()
	if _gestor and _gestor.has_signal("nivel_completado"):
		var cb: Callable = Callable(self, "_on_nivel_completado")
		if not _gestor.is_connected("nivel_completado", cb):
			_gestor.connect("nivel_completado", cb)
		if debug_verbose:
			print("[Nivel] Conectado a nivel_completado de: ", _gestor)
	else:
		push_warning("Nivel: no encontré GestorPreguntas o no tiene la señal 'nivel_completado'.")

	# 2) Si ya hay un overlay en escena, guárdalo
	_overlay = _find_results_overlay()
	if _overlay and debug_verbose:
		print("[Nivel] ResultsOverlay existente: ", _overlay)

# ==========================================================
# Señal del Gestor -> mostrar overlay con resultados
# ==========================================================
func _on_nivel_completado(puntaje_total: int, correctas: int, total: int) -> void:
	if debug_verbose:
		print("[Nivel] nivel_completado -> puntaje=", puntaje_total, " correctas=", correctas, " total=", total)

	var ov: CanvasLayer = _ensure_overlay()
	if ov == null:
		push_warning("Nivel: no se pudo obtener/instanciar ResultsOverlay.")
		return

	# Guarda el path del nivel como META del overlay (seguro y universal)
	var st := Engine.get_main_loop() as SceneTree
	var nivel_path: String = ""
	if st and st.current_scene:
		nivel_path = st.current_scene.scene_file_path
	ov.set_meta("nivel_path", nivel_path)

	# Llamar en deferred para asegurar que el overlay ya está en el árbol
	ov.call_deferred("show_overlay", puntaje_total, correctas, total, -1)

# ==========================================================
# Helpers: overlay
# ==========================================================
func _ensure_overlay() -> CanvasLayer:
	# 1) ¿Ya lo tengo?
	if _overlay and is_instance_valid(_overlay):
		return _overlay

	# 2) ¿Existe uno ya en el árbol?
	_overlay = _find_results_overlay()
	if _overlay:
		return _overlay

	# 3) Instanciar desde PackedScene exportado (recomendado)
	if results_overlay_scene != null:
		var inst: Node = results_overlay_scene.instantiate()
		var found: CanvasLayer = _extract_canvaslayer(inst)
		if found:
			add_child(inst) # añadimos el root instanciado (con su CanvasLayer dentro)
			_overlay = found
			if debug_verbose:
				print("[Nivel] ResultsOverlay instanciado desde PackedScene (Inspector).")
			return _overlay

	# 4) Fallback: intenta cargar la primera ruta válida
	var scn := _load_overlay_from_fallbacks()
	if scn:
		var inst2: Node = scn.instantiate()
		var found2: CanvasLayer = _extract_canvaslayer(inst2)
		if found2:
			add_child(inst2)
			_overlay = found2
			if debug_verbose:
				print("[Nivel] ResultsOverlay instanciado desde rutas fallback.")
			return _overlay

	return null

func _find_results_overlay() -> CanvasLayer:
	# Busca por nombre común
	var n1: Node = find_child("ResultsOverlay", true, false)
	if n1 and n1 is CanvasLayer:
		return n1 as CanvasLayer
	# O minúsculas
	var n2: Node = find_child("resultsoverlay", true, false)
	if n2 and n2 is CanvasLayer:
		return n2 as CanvasLayer
	return null

func _extract_canvaslayer(root: Node) -> CanvasLayer:
	if root is CanvasLayer:
		return root as CanvasLayer
	for ch in root.get_children():
		var got := _extract_canvaslayer(ch)
		if got:
			return got
	return null

func _load_overlay_from_fallbacks() -> PackedScene:
	for p in OVERLAY_FALLBACK_PATHS:
		if ResourceLoader.exists(p):
			var ps := load(p) as PackedScene
			if ps:
				return ps
	return null

# ==========================================================
# Helpers: gestor
# ==========================================================
func _find_gestor() -> Node:
	# Ruta típica según tu escena
	var n1: Node = get_node_or_null("VBoxContainer/GestorPreguntas")
	if n1:
		return n1
	# Por nombre en profundidad
	var n2: Node = find_child("GestorPreguntas", true, false)
	if n2:
		return n2
	# Por método característico (último recurso)
	return _find_first_with_method(self, "_on_panel_respondida")

func _find_first_with_method(root: Node, method_name: String) -> Node:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd.has_method(method_name):
			return nd
		for ch in nd.get_children():
			stack.push_back(ch)
	return null
