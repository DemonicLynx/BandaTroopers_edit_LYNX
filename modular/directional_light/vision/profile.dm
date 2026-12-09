/// Experimental perception tuning, independent of the accepted PVP_All profile.
/datum/flashlight_world_profile/pvp/all/vision
	name = "Vision"
	view_angle_degrees = 210
	view_clear_degrees = 110
	view_feather_degrees = 35
	view_desaturation = 0.55
	cursor_player_view = TRUE

/datum/flashlight_world_profile/pvp/all/vision/resolve_player_aim(mob/holder, cursor_angle)
	var/datum/component/pvp_all_view/view = holder.GetComponent(/datum/component/pvp_all_view)
	if(view?.cursor_controls_body() && !isnull(view.cursor_look_angle))
		return view.cursor_look_angle
	return ..()
