GLOBAL_DATUM_INIT(flashlight_world_settings, /datum/flashlight_world_settings, new)

/// Round-owned selection for portable flashlights, gun/helmet lamps and armor halos.
/datum/flashlight_world_settings
	var/list/profiles
	var/datum/flashlight_world_profile/active_profile
	var/datum/ui_state/flashlight_world/ui_state = new
	/// Includes off/stored equipment; active masks alone cannot represent these sources.
	var/list/managed_lights = list()

/datum/flashlight_world_settings/New()
	. = ..()
	var/datum/flashlight_world_profile/pvp/pvp_profile = new
	var/datum/flashlight_world_profile/no_light/stock_profile = new
	var/datum/flashlight_world_profile/blackout/blackout_profile = new
	var/datum/flashlight_world_profile/pvp/all/all_profile = new
	var/datum/flashlight_world_profile/pvp/all/vision/vision_profile = new
	profiles = list()
	profiles[pvp_profile.name] = pvp_profile
	profiles[stock_profile.name] = stock_profile
	profiles[blackout_profile.name] = blackout_profile
	profiles[all_profile.name] = all_profile
	profiles[vision_profile.name] = vision_profile
	active_profile = pvp_profile

/// Only explicitly registered profiles are selectable; the current choice is a strict no-op.
/datum/flashlight_world_settings/proc/set_profile(profile_name, client/requester)
	if(!istext(profile_name) || !(profile_name in profiles))
		return FALSE
	var/datum/flashlight_world_profile/profile = profiles[profile_name]
	if(profile == active_profile)
		return FALSE
	if(profile.use_directional && !active_profile.use_directional)
		var/required_channels = 0
		for(var/obj/item/lamp as anything in managed_lights)
			if(!QDELETED(lamp) && lamp.flashlight_world_player_owned() && !lamp.flashlight_world_armor && lamp.light_on && lamp.flashlight_world_carrier())
				required_channels++
		if(required_channels > GLOB.directional_pvp_channels.available_channels())
			if(requester)
				to_chat(requester, SPAN_WARNING("Недостаточно независимых каналов света BYOND. Режим не изменён; выключите часть источников."))
			return FALSE
	var/backend_changed = profile.use_directional != active_profile.use_directional
	active_profile = profile
	for(var/obj/item/lamp as anything in managed_lights)
		if(QDELETED(lamp))
			continue
		lamp.flashlight_world_blackout_active = FALSE
		var/datum/component/flashlight_world_owner/owner = lamp.GetComponent(/datum/component/flashlight_world_owner)
		owner?.queue_sync()
	sync_player_vision()
	if(backend_changed)
		for(var/obj/item/lamp as anything in managed_lights)
			if(!QDELETED(lamp))
				lamp.flashlight_world_apply(profile)
		return TRUE
	for(var/atom/movable/lighting_mask/flashlight_60/pvp/mask as anything in GLOB.directional_pvp_masks)
		mask.pvp_view?.apply_profile(profile)
	// The cursor may be stationary while the profile's aiming policy changes.
	for(var/obj/item/lamp as anything in managed_lights)
		if(QDELETED(lamp))
			continue
		var/datum/component/directional_beam/beam = lamp.GetComponent(/datum/component/directional_beam)
		beam?.wake_aim()
		// Same-backend switches must also release an interrupted blackout phase.
		lamp.flashlight_world_refresh_blackout()
	return TRUE

/// Backend changes replace components; appearance-only changes keep the current geometry.
/datum/flashlight_world_profile
	var/name
	var/use_directional = TRUE
	var/disable_player_lights = FALSE
	var/restrict_player_view = FALSE
	var/view_angle_degrees = 180
	var/view_clear_degrees = 110
	var/view_desaturation = 0
	/// Inward blackout fade on each outer boundary. PVP_All retains its original raster.
	var/view_feather_degrees = 8
	var/cursor_player_view = FALSE
	var/shadow_blur_size = 0
	var/shadow_expansion = 0

/// Shared profiles preserve the raw cursor heading; specialized profiles may restrict it.
/datum/flashlight_world_profile/proc/resolve_player_aim(mob/holder, cursor_angle)
	return cursor_angle

/datum/flashlight_world_profile/proc/apply_shadow(atom/movable/shadow_master)
	// Preserve the opaque core and feather the merged silhouette, not individual triangles.
	shadow_master.add_filter("shadow_edge_softener", 1, drop_shadow_filter(x = 0, y = 0, size = shadow_blur_size, offset = shadow_expansion, color = "#000000FF"))

/// The shared admin_state checks R_MOD in this build; this panel requires R_ADMIN instead.
/datum/ui_state/flashlight_world/can_use_topic(src_object, mob/user)
	if(check_client_rights(user?.client, R_ADMIN, show_msg = FALSE))
		return UI_INTERACTIVE
	return UI_CLOSE

/client/proc/flashlight_world_settings()
	set name = "FlashLight World"
	set category = "Game Master.Setting Round"
	set desc = "Настройки фонариков, оружия, шлемов и света брони для всего раунда."
	if(!check_client_rights(src, R_ADMIN))
		return
	var/datum/flashlight_world_settings/settings = GLOB.flashlight_world_settings
	var/list/choices = list()
	for(var/profile_name in settings.profiles)
		choices += profile_name
	var/prompt = "Vision — свет PVP_All, обзор 210° за курсором: ясный цветной центр 110°, боковые зоны по 50° с постепенной потерей насыщенности, мягкое затемнение крайних 35° внутрь обзора. Фокус 5° входит в центр; слепая зона 150°. Свой силуэт виден без светлого участка пола за спиной. Персонаж и фонарик следуют взгляду; над интерфейсом направление сохраняется.\n"
	prompt += "Текущий вариант: [settings.active_profile.name]. PVP Light — направленные лучи ручных фонариков, оружия и шлемов; у брони только круговой свет на три клетки вокруг. PVP_All — тот же свет плюс обзор живого игрока 180° по направлению персонажа, не мыши (свой персонаж и HUD видны). PVP No Light — исходное освещение снаряжения без нашего луча, а не темнота. Переключение глобальное, сохраняет вкл/выкл и распространяется на новые предметы. Лампы, фонари-лантерны и фальшфейеры не меняются."
	prompt += "\nNo Light — только у игроков: включённые фонарики, свет оружия, шлемов и брони мигают 7 раз и гаснут. Повторное включение заблокировано до смены режима. Выключенные источники не вспыхивают; NPC и освещение помещений не меняются."
	var/selected = tgui_input_list(src, prompt,
		"FlashLight World", choices, default = settings.active_profile.name, ui_state = settings.ui_state)
	if(!check_client_rights(src, R_ADMIN) || !istext(selected) || !(selected in settings.profiles))
		return
	var/previous_name = settings.active_profile.name
	if(selected == previous_name)
		to_chat(src, SPAN_NOTICE("FlashLight World: [previous_name] уже выбран. Свет не изменён."))
		return
	if(!settings.set_profile(selected, src))
		return
	log_admin("[key_name(src)] changed FlashLight World from [previous_name] to [selected].")
	message_admins("[key_name_admin(src)] changed FlashLight World from [previous_name] to [selected].")
	to_chat(src, SPAN_NOTICE("FlashLight World: выбран [selected]. Настройка применена к фонарикам, оружию, шлемам и броне."))
