class_name TouchMetrics
extends RefCounted
## Medidas comunes de los controles táctiles para la pantalla real: la distribución (con el
## área segura y los ajustes del jugador), cuántos píxeles CSS mide una unidad de la interfaz y
## el tamaño de texto legible. La usan los controles, el HUD, el panel de rendimiento y el
## editor de la distribución.

## Texto mínimo legible: 14 px CSS.
const MIN_TEXT_CSS: float = 14.0


## Distribución para un control que ocupa toda la pantalla: tamaño, área segura, escala del
## lienzo, tamaño elegido por el jugador y posiciones propias.
static func layout_for(control: Control, custom: Dictionary = {}) -> TouchLayout:
	var screen := control.get_viewport_rect().size
	var safe := TouchLayout.safe_area_for(screen, Config.safe_insets())
	return TouchLayout.build(
		screen, safe, css_per_unit(control), Settings.get_float("touch_button_scale"), custom
	)


## Píxeles CSS que mide una unidad de la interfaz. Sin ventana (pruebas) vale 1.
static func css_per_unit(control: Control) -> float:
	var viewport := control.get_viewport()
	if viewport == null:
		return 1.0
	if viewport == control.get_tree().root and DisplayServer.window_get_size().y <= 0:
		return 1.0
	var physical := viewport.get_final_transform().get_scale().y
	var value := physical / maxf(DisplayServer.screen_get_scale(), 1.0)
	return clampf(value, 0.1, 8.0)


## Tamaño de texto legible (14 px CSS como mínimo) en unidades de la interfaz.
static func text_size_for(control: Control, wanted: int) -> int:
	return maxi(wanted, ceili(MIN_TEXT_CSS / css_per_unit(control)))
