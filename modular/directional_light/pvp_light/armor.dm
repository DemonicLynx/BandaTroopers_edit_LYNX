/// Keep source parameters intact; enforce the armor halo on every native range update.
/datum/component/overlay_lighting/flashlight_world/set_range(atom/source, new_range)
	var/obj/item/item = parent
	if(item.flashlight_world_armor && item.flashlight_world_player_profile)
		// Native overlay range4 is 224px: own tile plus three adjacent tiles per side.
		new_range = new_range > 0 ? 4 : 0
	return ..(source, new_range)
