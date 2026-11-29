class_name TouchIcons
extends RefCounted
## Iconos de los botones táctiles dibujados por código: trazo uniforme, sin imágenes ni
## librerías. Cada icono se dibuja centrado en «center» dentro de un cuadrado de lado «side».

## Grosor del trazo respecto al lado del icono.
const STROKE: float = 0.085
const ARC_POINTS: int = 20


## Dibuja el icono «id» en «canvas». Un id sin icono no dibuja nada.
static func draw(
	canvas: CanvasItem, id: String, center: Vector2, side: float, color: Color
) -> void:
	var width := maxf(side * STROKE, 1.5)
	var h := side * 0.5
	match id:
		"attack":
			canvas.draw_arc(center, h * 0.62, 0.0, TAU, ARC_POINTS, color, width, true)
			for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				canvas.draw_line(center + direction * h * 0.3, center + direction * h, color, width)
		"aim":
			canvas.draw_arc(center, h * 0.85, 0.0, TAU, ARC_POINTS, color, width, true)
			canvas.draw_arc(center, h * 0.35, 0.0, TAU, ARC_POINTS, color, width, true)
			canvas.draw_line(center + Vector2(-h, 0), center + Vector2(-h * 0.5, 0), color, width)
			canvas.draw_line(center + Vector2(h * 0.5, 0), center + Vector2(h, 0), color, width)
		"reload":
			canvas.draw_arc(
				center,
				h * 0.7,
				deg_to_rad(-60.0),
				deg_to_rad(230.0),
				ARC_POINTS,
				color,
				width,
				true
			)
			var tip := center + Vector2(cos(deg_to_rad(-60.0)), sin(deg_to_rad(-60.0))) * h * 0.7
			canvas.draw_line(tip, tip + Vector2(-h * 0.42, -h * 0.05), color, width)
			canvas.draw_line(tip, tip + Vector2(h * 0.05, h * 0.42), color, width)
		"crouch":
			for offset: float in [-0.35, 0.2]:
				var y := center.y + h * offset
				var points := PackedVector2Array(
					[
						Vector2(center.x - h * 0.7, y - h * 0.25),
						Vector2(center.x, y + h * 0.3),
						Vector2(center.x + h * 0.7, y - h * 0.25),
					]
				)
				canvas.draw_polyline(points, color, width, true)
			canvas.draw_line(
				center + Vector2(-h * 0.8, h * 0.85),
				center + Vector2(h * 0.8, h * 0.85),
				color,
				width
			)
		"flashlight":
			var body := Rect2(center + Vector2(-h * 0.85, -h * 0.25), Vector2(h * 0.9, h * 0.5))
			canvas.draw_rect(body, color, false, width)
			var beam := PackedVector2Array(
				[
					Vector2(body.end.x, body.position.y),
					center + Vector2(h * 0.9, -h * 0.6),
					center + Vector2(h * 0.9, h * 0.6),
					Vector2(body.end.x, body.end.y),
				]
			)
			canvas.draw_polyline(beam, color, width, true)
		"interact":
			# Mano abierta: palma y cuatro dedos.
			var palm := Rect2(center + Vector2(-h * 0.55, -h * 0.05), Vector2(h * 1.1, h * 0.85))
			canvas.draw_rect(palm, color, false, width)
			for i: int in 4:
				var x := palm.position.x + palm.size.x * (0.14 + 0.24 * i)
				canvas.draw_line(
					Vector2(x, palm.position.y), Vector2(x, center.y - h * 0.8), color, width
				)
		"heal":
			var arm := h * 0.3
			var points := PackedVector2Array(
				[
					center + Vector2(-arm, -h * 0.85),
					center + Vector2(arm, -h * 0.85),
					center + Vector2(arm, -arm),
					center + Vector2(h * 0.85, -arm),
					center + Vector2(h * 0.85, arm),
					center + Vector2(arm, arm),
					center + Vector2(arm, h * 0.85),
					center + Vector2(-arm, h * 0.85),
					center + Vector2(-arm, arm),
					center + Vector2(-h * 0.85, arm),
					center + Vector2(-h * 0.85, -arm),
					center + Vector2(-arm, -arm),
					center + Vector2(-arm, -h * 0.85),
				]
			)
			canvas.draw_polyline(points, color, width, true)
		"throw":
			var arc := PackedVector2Array()
			for i: int in 9:
				var t := i / 8.0
				arc.append(
					center + Vector2(lerpf(-h * 0.85, h * 0.6, t), h * 0.7 - sin(t * PI) * h * 1.2)
				)
			canvas.draw_polyline(arc, color, width, true)
			canvas.draw_circle(center + Vector2(h * 0.6, h * 0.7), h * 0.2, color)
		"inventory":
			var bag := Rect2(center + Vector2(-h * 0.7, -h * 0.45), Vector2(h * 1.4, h * 1.3))
			canvas.draw_rect(bag, color, false, width)
			canvas.draw_line(
				Vector2(bag.position.x, center.y), Vector2(bag.end.x, center.y), color, width
			)
			canvas.draw_arc(
				center + Vector2(0, -h * 0.45), h * 0.35, PI, TAU, 10, color, width, true
			)
		"map":
			var points := PackedVector2Array(
				[
					center + Vector2(-h * 0.9, -h * 0.6),
					center + Vector2(-h * 0.3, -h * 0.85),
					center + Vector2(h * 0.3, -h * 0.6),
					center + Vector2(h * 0.9, -h * 0.85),
					center + Vector2(h * 0.9, h * 0.6),
					center + Vector2(h * 0.3, h * 0.85),
					center + Vector2(-h * 0.3, h * 0.6),
					center + Vector2(-h * 0.9, h * 0.85),
					center + Vector2(-h * 0.9, -h * 0.6),
				]
			)
			canvas.draw_polyline(points, color, width, true)
			canvas.draw_line(
				center + Vector2(-h * 0.3, -h * 0.85),
				center + Vector2(-h * 0.3, h * 0.6),
				color,
				width
			)
			canvas.draw_line(
				center + Vector2(h * 0.3, -h * 0.6),
				center + Vector2(h * 0.3, h * 0.85),
				color,
				width
			)
		"pause":
			for x: float in [-0.32, 0.32]:
				canvas.draw_line(
					center + Vector2(h * x, -h * 0.7),
					center + Vector2(h * x, h * 0.7),
					color,
					width * 1.4
				)
		"cancel":
			canvas.draw_line(
				center + Vector2(-h, -h) * 0.6, center + Vector2(h, h) * 0.6, color, width
			)
			canvas.draw_line(
				center + Vector2(-h, h) * 0.6, center + Vector2(h, -h) * 0.6, color, width
			)
		"cycle":
			canvas.draw_arc(
				center, h * 0.65, deg_to_rad(200.0), deg_to_rad(340.0), 10, color, width, true
			)
			canvas.draw_arc(
				center, h * 0.65, deg_to_rad(20.0), deg_to_rad(160.0), 10, color, width, true
			)
			var right := center + Vector2(cos(deg_to_rad(340.0)), sin(deg_to_rad(340.0))) * h * 0.65
			canvas.draw_line(right, right + Vector2(-h * 0.3, -h * 0.05), color, width)
			var left := center + Vector2(cos(deg_to_rad(160.0)), sin(deg_to_rad(160.0))) * h * 0.65
			canvas.draw_line(left, left + Vector2(h * 0.3, h * 0.05), color, width)


## Ids que tienen icono propio (lo comprueba un test: todo botón tiene el suyo).
static func has_icon(id: String) -> bool:
	return (
		[
			"attack",
			"aim",
			"reload",
			"crouch",
			"flashlight",
			"interact",
			"heal",
			"throw",
			"inventory",
			"map",
			"pause",
			"cancel",
			"cycle",
		]
		. has(id)
	)
