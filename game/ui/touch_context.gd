class_name TouchContext
extends RefCounted
## Qué muestra cada control táctil según la partida: los contextuales solo cuando sirven
## (RECARGAR si se puede recargar, con aviso si el cargador está vacío; USAR con algo cerca y su
## nombre; CURAR si hace falta, con la cantidad; LANZAR con un lanzable y su icono; APUNTAR solo
## con arma de fuego), el arco de batería y el borde de la linterna encendida y de agacharse,
## los nombres opcionales y los indicadores del arma y del lanzable.

## Resultado de «refresh»: botones que se ven, si se ve el lanzable y si hay arma de fuego.
var active: Array[String] = []
var throwable: bool = false
var ranged: bool = false


## Actualiza los botones («id» -> TouchButton) y los indicadores con el estado de la partida.
static func refresh(
	buttons: Dictionary,
	weapon_view: TouchIndicator,
	throwable_view: TouchIndicator,
	player: Player,
	prompt_key: String,
	prompt_detail: String
) -> TouchContext:
	var result := TouchContext.new()
	var state := GameState.player
	var stack := state.equipped() if state != null else null
	result.ranged = stack != null and stack.item.weapon.kind == WeaponData.KIND_RANGED
	var reload := buttons["reload"] as TouchButton
	reload.shown = result.ranged and WeaponUse.can_reload(stack, state.inventory)
	reload.warning = reload.shown and stack.ammo_loaded <= 0
	(buttons["aim"] as TouchButton).shown = result.ranged
	var interact := buttons["interact"] as TouchButton
	interact.shown = not prompt_key.is_empty()
	var heal := buttons["heal"] as TouchButton
	var heal_slot := QuickHeal.choose(state) if state != null else -1
	heal.shown = heal_slot >= 0
	if heal.shown:
		var cure := state.inventory.get_slot(heal_slot)
		heal.count_text = str(state.inventory.count_of(cure.id()))
	var throw := buttons["throw"] as TouchButton
	var item_id := state.quick_throw_item() if state != null else ""
	throw.shown = not item_id.is_empty()
	if throw.shown:
		throw.set_item(item_id)
		throw.count_text = str(state.inventory.bag.count(item_id))
	var light := buttons["flashlight"] as TouchButton
	if state != null:
		light.battery = state.flashlight.fraction()
		light.toggled = state.flashlight.on
	(buttons["crouch"] as TouchButton).toggled = player != null and player.crouching
	_refresh_captions(buttons, prompt_key, prompt_detail)
	for id: String in buttons:
		if (buttons[id] as TouchButton).shown:
			result.active.append(id)
	weapon_view.visible = state != null
	if state != null:
		weapon_view.show_content(Hud.weapon_text(state))
	result.throwable = not item_id.is_empty()
	throwable_view.visible = result.throwable
	if result.throwable:
		throwable_view.show_content("× %d" % state.inventory.bag.count(item_id), item_id)
	return result


## Nombres bajo los botones si el jugador los pide; USAR lleva siempre el del objeto cercano.
static func _refresh_captions(
	buttons: Dictionary, prompt_key: String, prompt_detail: String
) -> void:
	var labels := Settings.get_bool("touch_labels")
	var use_name: String = (
		prompt_detail if not prompt_detail.is_empty() else TranslationServer.translate(prompt_key)
	)
	for id: String in buttons:
		var button := buttons[id] as TouchButton
		var name_key: String = TouchControls.NAME_KEYS[id]
		var caption: String = TranslationServer.translate(name_key) if labels else ""
		if id == "interact" and button.shown:
			caption = use_name
		if button.caption_label().text != caption:
			button.set_caption(caption)
