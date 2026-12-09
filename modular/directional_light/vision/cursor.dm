/// Vision-only cursor policy; reuse the existing deduplicated0.1-second aim queue.
/datum/component/pvp_all_view
	var/cursor_look_angle
	var/cursor_policy_active = FALSE
	var/publishing_cursor_look = FALSE

/datum/component/pvp_all_view/proc/cursor_controls_body()
	var/mob/living/player = parent
	return GLOB.flashlight_world_settings.active_profile.cursor_player_view && own_view() && player.stat == CONSCIOUS && !player.buckled

/datum/component/pvp_all_view/proc/sync_cursor_policy()
	var/enabled = GLOB.flashlight_world_settings.active_profile.cursor_player_view
	if(enabled == cursor_policy_active)
		return
	cursor_policy_active = enabled
	STOP_PROCESSING(SSdirectional_light, src)
	cursor_look_angle = null
	if(enabled)
		var/mob/living/player = parent
		cursor_look_angle = dir2angle(player.dir)
		on_cursor_aim()

/datum/component/pvp_all_view/proc/on_cursor_aim()
	SIGNAL_HANDLER
	if(!publishing_cursor_look && cursor_controls_body())
		START_PROCESSING(SSdirectional_light, src)

/datum/component/pvp_all_view/process(delta_time)
	if(!cursor_controls_body())
		return PROCESS_KILL
	var/mob/living/player = parent
	if(viewer.directional_light_mouse_owner == player && viewer.directional_light_params && viewer.directional_light_event == "map")
		var/raw_angle = viewer.directional_light_angle(player)
		cursor_look_angle = (round((raw_angle + 2.5) / 5) * 5 + 360) % 360
	publishing_cursor_look = TRUE
	player.setDir(angle2cardinaldir(cursor_look_angle))
	refresh()
	SEND_SIGNAL(player, "directional_light_aim")
	publishing_cursor_look = FALSE
	return PROCESS_KILL

/// Movement and face_atom must not replace a conscious Vision player's chosen look.
/mob/living/setDir(newdir)
	if(GLOB.flashlight_world_settings.active_profile.cursor_player_view && client)
		var/datum/component/pvp_all_view/view = GetComponent(/datum/component/pvp_all_view)
		if(view?.cursor_controls_body() && !isnull(view.cursor_look_angle))
			newdir = angle2cardinaldir(view.cursor_look_angle)
	return ..(newdir)
