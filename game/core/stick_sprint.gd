class_name StickSprint
extends RefCounted
## Correr con la palanca táctil, con histéresis y cono frontal para que no parpadee: empieza al
## empujar más allá de ENTER_RADIUS veces el radio del aro y a no más de ENTER_ANGLE grados del
## frente; deja de correr por debajo de EXIT_RADIUS veces el radio o fuera de EXIT_ANGLE grados.

const ENTER_RADIUS: float = 1.15
const EXIT_RADIUS: float = 0.95
const ENTER_ANGLE: float = 35.0
const EXIT_ANGLE: float = 50.0

var running: bool = false


## Actualiza con el desplazamiento del dedo desde el centro de la palanca (sin recortar; «y»
## hacia abajo como en pantalla) y el radio del aro. Devuelve si se corre.
func update(offset: Vector2, radius: float) -> bool:
	if radius <= 0.0:
		running = false
		return running
	var reach := offset.length() / radius
	var angle := rad_to_deg(absf(Vector2.UP.angle_to(offset))) if reach > 0.0 else 180.0
	if running:
		running = reach >= EXIT_RADIUS and angle <= EXIT_ANGLE
	else:
		running = reach > ENTER_RADIUS and angle <= ENTER_ANGLE
	return running


func reset() -> void:
	running = false
