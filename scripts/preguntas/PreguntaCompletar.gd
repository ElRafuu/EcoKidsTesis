extends Pregunta
class_name PreguntaCompletar

@export var respuesta_correcta: String = ""
@export var sinonimos: Array[String] = []

func _init() -> void:
	tipo = "completar"

func _normalizar(s: String) -> String:
	var t := s.strip_edges().to_lower()
	t = t.replace("á","a").replace("é","e").replace("í","i").replace("ó","o").replace("ú","u").replace("ü","u").replace("ñ","n")
	return t

func es_correcta(texto: String) -> bool:
	var n := _normalizar(texto)
	if n == _normalizar(respuesta_correcta):
		return true
	for s in sinonimos:
		if n == _normalizar(s):
			return true
	return false

func obtener_correcta():
	return respuesta_correcta
