/// Distinct from PVP No Light (which is the original, functional lighting).
/datum/flashlight_world_profile/blackout
	name = "No Light"
	use_directional = FALSE
	disable_player_lights = TRUE

/obj/item
	var/flashlight_world_blackout_active = FALSE
	var/flashlight_world_blackout_step = 14
	var/flashlight_world_blackout_next = 0

/obj/item/proc/flashlight_world_blackout_applies()
	return flashlight_world_managed && GLOB.flashlight_world_settings.active_profile.disable_player_lights && flashlight_world_player_owned()

/// Do not turn a weapon's flame/pilot light into a portable flashlight.
/obj/item/weapon/gun/flashlight_world_blackout_applies()
	if(!..())
		return FALSE
	for(var/obj/item/attachable/flashlight/attachment in contents)
		return TRUE
	return FALSE

/// A synchronous emitter gate: UI/AI toggles cannot publish light between owner ticks.
/obj/item/proc/flashlight_world_blackout_allows_light()
	if(!flashlight_world_blackout_applies())
		return TRUE
	return flashlight_world_blackout_active && flashlight_world_blackout_step < 14 && (flashlight_world_blackout_step % 2)

/// Called by the existing owner processor; only the finite animation keeps it awake.
/obj/item/proc/flashlight_world_process_blackout()
	if(!flashlight_world_blackout_applies())
		if(flashlight_world_blackout_active)
			flashlight_world_blackout_active = FALSE
			flashlight_world_refresh_blackout()
		return FALSE
	if(!flashlight_world_blackout_active)
		flashlight_world_blackout_active = TRUE
		flashlight_world_blackout_step = (light_on && light_range > 0 && light_power > 0) ? 0 : 14
		flashlight_world_blackout_next = world.time + 0.1 SECONDS
		flashlight_world_refresh_blackout()
	if(flashlight_world_blackout_step >= 14)
		flashlight_world_extinguish()
		return FALSE
	if(world.time < flashlight_world_blackout_next)
		return TRUE
	// Do not skip phases after lag: seven observable on phases, not a wall-clock jump.
	flashlight_world_blackout_step++
	flashlight_world_blackout_next = world.time + 0.1 SECONDS
	flashlight_world_refresh_blackout()
	if(flashlight_world_blackout_step >= 14)
		flashlight_world_extinguish()
		return FALSE
	return TRUE

/obj/item/proc/flashlight_world_refresh_blackout()
	var/datum/component/overlay_lighting/native_light = GetComponent(/datum/component/overlay_lighting)
	native_light?.on_toggle(src, light_on && flashlight_world_blackout_allows_light())
	flashlight_world_sync_helper()

/// Use native attachment shutdown to preserve gun range/power arithmetic and icons.
/obj/item/proc/flashlight_world_extinguish()
	for(var/obj/item/attachable/flashlight/attachment in contents)
		if(attachment.light_on)
			attachment.turn_light(isliving(loc) ? loc : null, FALSE, forced = TRUE)
	if(light_on)
		turn_light(isliving(loc) ? loc : null, FALSE, forced = TRUE)
		set_light_on(FALSE)
	flashlight_world_sync_helper()
	update_icon()
	for(var/datum/action/action as anything in actions)
		action.update_button_icon()

/obj/item/device/flashlight/flashlight_world_extinguish()
	on = FALSE
	return ..()

/// Helmet lamps live in internal storage, not in the helmet's direct contents.
/obj/item/clothing/head/helmet/marine/flashlight_world_extinguish()
	for(var/obj/item/attachable/flashlight/attachment in pockets)
		if(attachment.light_on)
			attachment.turn_light(isliving(loc) ? loc : null, FALSE, forced = TRUE)
	return ..()

/// Guard turn_on rather than only on_toggle: component initialization calls it directly.
/datum/component/overlay_lighting/flashlight_world/turn_on()
	var/obj/item/item = parent
	if(!item.flashlight_world_blackout_allows_light())
		return
	return ..()

/// Marine helpers are separate native emitters and must share the owner's gate.
/atom/movable/marine_light/flashlight_world_initialize()
	var/obj/item/item = loc
	if(!istype(item) || !item.flashlight_world_managed)
		return FALSE
	AddComponent(/datum/component/overlay_lighting/flashlight_world_helper, is_directional = light_system == DIRECTIONAL_LIGHT)
	return TRUE

/datum/component/overlay_lighting/flashlight_world_helper/turn_on()
	var/atom/movable/helper = parent
	var/obj/item/item = helper.loc
	if(istype(item) && !item.flashlight_world_blackout_allows_light())
		return
	return ..()
