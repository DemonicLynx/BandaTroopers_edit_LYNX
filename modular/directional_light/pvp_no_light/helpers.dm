/// Stock helper parameters are independent of the main lamp's reduced native power.
/obj/item/proc/flashlight_world_make_helper(atom/movable/marine_light/helper, helper_color)
	if(flashlight_world_player_profile)
		QDEL_NULL(helper)
		return null
	if(!helper)
		helper = new(src)
	helper.set_light_flags(LIGHT_ATTACHED)
	helper.set_light_range(initial(light_range))
	helper.set_light_power(initial(light_power))
	if(!isnull(helper_color))
		helper.set_light_color(helper_color)
	helper.set_light_on(light_on)
	// Flags/on-state can be unchanged after nullspace spawn; explicitly bind the holder.
	var/datum/component/overlay_lighting/helper_light = helper.GetComponent(/datum/component/overlay_lighting)
	helper_light?.check_holder()
	// Reapply the phase even when light_on itself has not changed.
	helper_light?.on_toggle(helper, light_on && flashlight_world_blackout_allows_light())
	return helper
