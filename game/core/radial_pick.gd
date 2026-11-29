class_name RadialPick
extends RefCounted
## Elección en una rueda por arrastre: el primer sector está arriba y siguen en el sentido de
## las agujas del reloj. Dentro de la zona muerta central no se elige nada (soltar ahí cancela).


## Sector que señala «offset» (desde el centro de la rueda, «y» hacia abajo) entre «count»
## sectores, o -1 si está en la zona muerta o no hay sectores.
static func pick(offset: Vector2, count: int, dead_zone: float) -> int:
	if count <= 0 or offset.length() < dead_zone:
		return -1
	var sector := TAU / count
	# Ángulo desde arriba en el sentido de las agujas del reloj (en pantalla «y» crece hacia abajo).
	var angle := fposmod(atan2(offset.x, -offset.y) + sector * 0.5, TAU)
	return mini(floori(angle / sector), count - 1)


## Dirección (unitaria) del centro del sector «index» de «count».
static func direction(index: int, count: int) -> Vector2:
	if count <= 0:
		return Vector2.UP
	var angle := TAU / count * index
	return Vector2(sin(angle), -cos(angle))
