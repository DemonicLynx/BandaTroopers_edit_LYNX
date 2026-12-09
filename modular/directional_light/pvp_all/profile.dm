/// Inherit the accepted light implementation; only player vision differs.
/datum/flashlight_world_profile/pvp/all
	name = "PVP_All"
	restrict_player_view = TRUE

/// Evaluate after the raw cursor cache, so turning with a stationary mouse remains correct.
/datum/flashlight_world_profile/pvp/all/resolve_player_aim(mob/holder, cursor_angle)
	var/body_angle = dir2angle(holder.dir)
	if(cos(cursor_angle - body_angle) < -0.0001)
		return body_angle
	return cursor_angle
