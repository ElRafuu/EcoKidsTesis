extends Resource
class_name Pregunta

@export var id: String = ""
@export_multiline var enunciado: String = ""
@export var pista: String = ""
@export var imagen: Texture2D
@export var tipo: String = ""  # "opcion_multiple", "verdadero_falso", "completar", "asociar"

func es_correcta(_respuesta) -> bool:
	return false

func obtener_correcta():
	return null
