/obj/item
	/// Effective per-owner policy, including armor (which never uses the beam component).
	var/flashlight_world_player_profile = FALSE

/obj/item/proc/flashlight_world_player_owned()
	if(!isliving(loc))
		return FALSE
	var/mob/living/holder = loc
	return !!holder.client

/// Called before movable initialization chooses a lighting component.
/obj/item/proc/flashlight_world_prepare()
	if(!flashlight_world_managed)
		return
	GLOB.flashlight_world_settings.managed_lights |= src
	flashlight_world_configure(GLOB.flashlight_world_settings.active_profile)

/obj/item/proc/flashlight_world_unregister()
	if(flashlight_world_managed)
		GLOB.flashlight_world_settings.managed_lights -= src

/// No item range/power edits: attachment setters own those live values.
/obj/item/proc/flashlight_world_configure(datum/flashlight_world_profile/profile)
	flashlight_world_player_profile = profile.use_directional && flashlight_world_player_owned()
	directional_beam_enabled = flashlight_world_player_profile && !flashlight_world_armor

/atom/movable/proc/flashlight_world_initialize()
	return FALSE

/obj/item/flashlight_world_initialize()
	if(!flashlight_world_managed)
		return FALSE
	flashlight_world_create_backend()
	AddComponent(/datum/component/flashlight_world_owner)
	return TRUE

/obj/item/proc/flashlight_world_create_backend(publish_immediately = FALSE)
	if(directional_beam_enabled)
		var/datum/component/directional_beam/beam = AddComponent(/datum/component/directional_beam)
		if(publish_immediately && light_on)
			beam.process(0)
			STOP_PROCESSING(SSdirectional_light, beam)
		return
	// Armor stays circular in PVP, irrespective of a subtype's stock directional light_system.
	var/is_directional = light_system == DIRECTIONAL_LIGHT && !(flashlight_world_armor && flashlight_world_player_profile)
	AddComponent(/datum/component/overlay_lighting/flashlight_world, is_directional = is_directional)

/// Teardown before rebind; native component destruction owns its underlays and light ledger.
/obj/item/proc/flashlight_world_apply(datum/flashlight_world_profile/profile)
	var/datum/component/directional_beam/beam = GetComponent(/datum/component/directional_beam)
	var/datum/component/overlay_lighting/stock_light = GetComponent(/datum/component/overlay_lighting)
	QDEL_NULL(beam)
	QDEL_NULL(stock_light)
	QDEL_NULL(light)
	flashlight_world_configure(profile)
	flashlight_world_sync_helper()
	flashlight_world_create_backend(TRUE)

/// Both generic set_light() and movement updates must stay on the chosen native backend.
/obj/item/update_light()
	if(!flashlight_world_managed || directional_beam_enabled)
		return ..()
	if(QDELETED(src))
		return
	var/datum/component/overlay_lighting/stock_light = GetComponent(/datum/component/overlay_lighting)
	if(!stock_light)
		return
	stock_light.set_range(src, light_range)
	stock_light.set_power(src, light_power)
	stock_light.set_color(src, light_color)
	stock_light.on_toggle(src, light_on && light_range > 0 && light_power != 0)

/// Same eligibility for the controller and the carrier-attached visual, including worn helmets.
/obj/item/proc/flashlight_world_carrier()
	if(isturf(loc))
		return src
	if(!isliving(loc))
		return null
	var/mob/living/holder = loc
	if(!isturf(holder.loc))
		return null
	if(holder.is_holding(src))
		return holder
	if(ishuman(holder))
		var/mob/living/carbon/human/human_holder = holder
		if(human_holder.head == src)
			return holder
	return null

/// Same-turf equipment transfers need to rebind the visual without recalculating geometry.
/obj/item/Moved(atom/old_loc, movement_dir)
	. = ..()
	if(!directional_beam_enabled)
		return
	var/datum/component/directional_beam/beam = GetComponent(/datum/component/directional_beam)
	var/atom/movable/lighting_mask/flashlight_60/pvp/mask = beam?.emitter?.our_mask
	if(istype(mask))
		mask.sync_beam()

/obj/item/proc/flashlight_world_sync_helper()
	return

/obj/item/clothing/suit/marine/flashlight_world_sync_helper()
	light_holder = flashlight_world_make_helper(light_holder)

/obj/item/clothing/suit/storage/marine/flashlight_world_sync_helper()
	light_holder = flashlight_world_make_helper(light_holder)

/obj/item/clothing/head/helmet/marine/veteran/pmc/enclosed/flashlight_world_sync_helper()
	light_holder = flashlight_world_make_helper(light_holder, initial(light_color))

/// Both spawnable prototypes compare against an ordinary stock flashlight, not hybrid10/8.
/obj/item/device/flashlight/directional_prototype/flashlight_world_configure(datum/flashlight_world_profile/profile)
	. = ..()
	if(flashlight_world_player_profile)
		light_range = initial(light_range)
		light_power = initial(light_power)
		light_mask_type = initial(light_mask_type)
		return
	var/obj/item/device/flashlight/stock_type = /obj/item/device/flashlight
	light_range = initial(stock_type.light_range)
	light_power = initial(stock_type.light_power)
	light_mask_type = initial(stock_type.light_mask_type)

/// Lives independently of beam/overlay backends, including while the lamp is off.
/datum/component/flashlight_world_owner
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/mob/living/holder
	var/holder_on_map = FALSE

/datum/component/flashlight_world_owner/Initialize()
	if(!istype(parent, /obj/item))
		return COMPONENT_INCOMPATIBLE
	watch_holder()

/datum/component/flashlight_world_owner/RegisterWithParent()
	RegisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_ITEM_EQUIPPED, COMSIG_ITEM_UNEQUIPPED, COMSIG_ITEM_DROPPED, COMSIG_ATOM_SET_LIGHT_ON, COMSIG_ATOM_SET_LIGHT), PROC_REF(queue_sync))
	// Reconcile after subtype initialization and any synchronous spawn/equipment setup.
	queue_sync()

/datum/component/flashlight_world_owner/proc/queue_sync()
	SIGNAL_HANDLER
	START_PROCESSING(SSdirectional_light, src)

/datum/component/flashlight_world_owner/proc/watch_holder()
	var/obj/item/item = parent
	var/mob/living/new_holder = isliving(item.loc) ? item.loc : null
	if(holder == new_holder)
		return
	if(holder)
		UnregisterSignal(holder, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	holder = new_holder
	holder_on_map = holder && isturf(holder.loc)
	if(holder)
		RegisterSignal(holder, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT), PROC_REF(queue_sync))
		RegisterSignal(holder, COMSIG_MOVABLE_MOVED, PROC_REF(on_holder_moved))
		RegisterSignal(holder, COMSIG_PARENT_QDELETING, PROC_REF(on_holder_deleted))

/datum/component/flashlight_world_owner/proc/on_holder_moved()
	SIGNAL_HANDLER
	var/on_map = holder && isturf(holder.loc)
	if(on_map == holder_on_map)
		return
	holder_on_map = on_map
	queue_sync()

/datum/component/flashlight_world_owner/proc/on_holder_deleted()
	SIGNAL_HANDLER
	if(holder)
		UnregisterSignal(holder, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	holder = null
	queue_sync()

/datum/component/flashlight_world_owner/process()
	var/obj/item/item = parent
	if(QDELETED(item))
		return PROCESS_KILL
	watch_holder()
	var/datum/flashlight_world_profile/profile = GLOB.flashlight_world_settings.active_profile
	var/use_player_profile = profile.use_directional && item.flashlight_world_player_owned()
	if(use_player_profile != item.flashlight_world_player_profile)
		item.flashlight_world_apply(profile)
	else
		// Stock->stock equip/spawn still needs binding, even without a backend change.
		var/datum/component/overlay_lighting/native_light = item.GetComponent(/datum/component/overlay_lighting)
		native_light?.check_holder()
		if(!use_player_profile)
			item.flashlight_world_sync_helper()
	if(item.flashlight_world_process_blackout())
		return
	return PROCESS_KILL

/datum/component/flashlight_world_owner/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_ITEM_EQUIPPED, COMSIG_ITEM_UNEQUIPPED, COMSIG_ITEM_DROPPED, COMSIG_ATOM_SET_LIGHT_ON, COMSIG_ATOM_SET_LIGHT))
	STOP_PROCESSING(SSdirectional_light, src)
	if(holder)
		UnregisterSignal(holder, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	holder = null
	return ..()

/datum/component/flashlight_world_owner/Destroy(force, silent)
	// Forced parent cleanup can bypass UnregisterFromParent.
	STOP_PROCESSING(SSdirectional_light, src)
	if(holder)
		UnregisterSignal(holder, list(COMSIG_MOB_LOGIN, COMSIG_MOB_LOGOUT, COMSIG_MOVABLE_MOVED, COMSIG_PARENT_QDELETING))
	holder = null
	return ..()
