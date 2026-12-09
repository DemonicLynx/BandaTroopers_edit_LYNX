GLOBAL_LIST_EMPTY(pvp_all_viewers)

/// Final viewport-sized raster. Never publish rotated, oversized screen bounds.
/proc/pvp_all_view_texture(width, height, angle, offset_x, offset_y, feather_degrees = 8)
	var/static/list/cache = list()
	var/key = "[width]|[height]|[angle]|[offset_x]|[offset_y]|[world.icon_size]|[feather_degrees]"
	if(cache[key])
		return cache[key]
	var/icon/texture = icon('icons/mob/hud/screen1.dmi', "black")
	texture.Scale(width, height)
	texture.DrawBox("#00000000", 1, 1, width, height)
	var/center_x = (width + 1) / 2 - offset_x
	var/center_y = (height + 1) / 2 - offset_y
	var/steps = 24
	// Overwrite increasingly dark spans, rather than stacking alpha appearances.
	for(var/step in 1 to steps)
		var/fraction = step / steps
		var/inset = feather_degrees * (1 - (step - 1) / steps)
		var/opacity = round(255 * fraction * fraction * (3 - 2 * fraction))
		pvp_all_draw_half(texture, width, height, center_x, center_y, angle - inset, opacity)
		pvp_all_draw_half(texture, width, height, center_x, center_y, angle + inset, opacity)
	pvp_all_draw_half(texture, width, height, center_x, center_y, angle, 255)
	var/slope = sin(feather_degrees) / cos(feather_degrees)
	var/sine = sin(angle)
	var/cosine = cos(angle)
	// A compact boundary bend has no circle-to-line shoulders: both displacement
	// and its slope vanish at the ends. Work remains local to the player's sprite.
	var/rear_reach = 0.75 * world.icon_size
	var/lateral_reach = 2 * world.icon_size
	var/forward_extent = max(rear_reach, lateral_reach * slope)
	var/local_extent = ceil(sqrt(forward_extent * forward_extent + lateral_reach * lateral_reach))
	for(var/column = max(1, round(center_x - local_extent)); column <= min(width, center_x + local_extent); column++)
		for(var/row = max(1, round(center_y - local_extent)); row <= min(height, center_y + local_extent); row++)
			var/dx = column - center_x
			var/dy = row - center_y
			var/forward = dx * sine + dy * cosine
			var/lateral = abs(dx * cosine - dy * sine)
			if(lateral >= lateral_reach || forward < -rear_reach || forward > lateral_reach * slope)
				continue
			var/normalized = lateral / lateral_reach
			var/bend = (1 - normalized * normalized) ** 2
			var/shift = rear_reach * bend
			var/feather_height = lateral * slope + 8 * bend
			var/fraction = clamp((forward + shift) / feather_height, 0, 1)
			var/opacity = 1 - fraction * fraction * (3 - 2 * fraction)
			texture.DrawBox(rgb(0, 0, 0, round(255 * opacity)), column, row, column, row)
	if(length(cache) >= 16)
		cache.Cut(1, 2)
	cache[key] = texture
	return texture

/// Clip each native bitmap span before drawing; no full viewport pixel scan.
/proc/pvp_all_draw_half(icon/texture, width, height, center_x, center_y, angle, opacity)
	var/sine = sin(angle)
	var/cosine = cos(angle)
	var/color = rgb(0, 0, 0, opacity)
	for(var/column in 1 to width)
		var/side = (column - center_x) * sine
		if(abs(cosine) < 0.000001)
			if(side <= 0)
				texture.DrawBox(color, column, 1, column, height)
			continue
		var/boundary = center_y - side / cosine
		var/bottom = 1
		var/top = height
		if(cosine > 0)
			top = min(height, floor(boundary))
		else
			bottom = max(1, -floor(-boundary))
		if(bottom <= top)
			texture.DrawBox(color, column, bottom, column, top)

/datum/flashlight_world_settings
	var/vision_hooks_active = FALSE

/datum/flashlight_world_settings/proc/sync_player_vision()
	if(!active_profile.restrict_player_view)
		if(vision_hooks_active)
			UnregisterSignal(SSdcs, COMSIG_GLOB_MOB_LOGGED_IN)
			vision_hooks_active = FALSE
		for(var/datum/component/pvp_all_view/viewer as anything in GLOB.pvp_all_viewers.Copy())
			qdel(viewer)
		return
	if(!vision_hooks_active)
		RegisterSignal(SSdcs, COMSIG_GLOB_MOB_LOGGED_IN, PROC_REF(on_vision_login))
		vision_hooks_active = TRUE
	for(var/mob/living/player in GLOB.player_list)
		if(player.client)
			var/datum/component/pvp_all_view/vision = player.GetComponent(/datum/component/pvp_all_view)
			if(vision)
				vision.refresh()
			else
				player.AddComponent(/datum/component/pvp_all_view)

/datum/flashlight_world_settings/proc/on_vision_login(datum/source, mob/player)
	SIGNAL_HANDLER
	if(isliving(player) && player.client && active_profile.restrict_player_view)
		player.AddComponent(/datum/component/pvp_all_view)

/client/proc/pvp_all_refresh_view()
	var/datum/component/pvp_all_view/vision = mob?.GetComponent(/datum/component/pvp_all_view)
	vision?.refresh()

/// Private, opaque world concealment. This is not server LOS or network filtering.
/atom/movable/screen/pvp_all_view_mask
	icon = null
	screen_loc = "1,1"
	plane = FULLSCREEN_PLANE
	layer = FULLSCREEN_LAYER
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE
	appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_ALPHA

/datum/component/pvp_all_view
	dupe_mode = COMPONENT_DUPE_UNIQUE
	var/client/viewer
	var/atom/movable/screen/pvp_all_view_mask/mask
	var/geometry_key

/datum/component/pvp_all_view/Initialize()
	if(!isliving(parent))
		return COMPONENT_INCOMPATIBLE
	var/mob/living/player = parent
	if(!player.client)
		return COMPONENT_INCOMPATIBLE
	viewer = player.client
	mask = new
	GLOB.pvp_all_viewers += src
	RegisterSignal(parent, COMSIG_ATOM_DIR_CHANGE, PROC_REF(on_direction))
	RegisterSignal(parent, list(COMSIG_MOVABLE_MOVED, COMSIG_MOB_STATCHANGE), PROC_REF(on_refresh))
	RegisterSignal(parent, COMSIG_MOB_LOGOUT, PROC_REF(on_logout))
	RegisterSignal(parent, COMSIG_MOB_PRE_CLICK, PROC_REF(on_click))
	RegisterSignal(parent, "directional_light_aim", PROC_REF(on_cursor_aim))
	RegisterSignal(viewer, COMSIG_CLIENT_RESET_VIEW, PROC_REF(on_refresh))
	refresh()

/datum/component/pvp_all_view/Destroy()
	QDEL_NULL(smooth_view)
	STOP_PROCESSING(SSdirectional_light, src)
	UnregisterSignal(parent, "directional_light_aim")
	GLOB.pvp_all_viewers -= src
	UnregisterSignal(parent, list(COMSIG_ATOM_DIR_CHANGE, COMSIG_MOVABLE_MOVED, COMSIG_MOB_STATCHANGE, COMSIG_MOB_LOGOUT, COMSIG_MOB_PRE_CLICK))
	if(viewer)
		UnregisterSignal(viewer, COMSIG_CLIENT_RESET_VIEW)
		viewer.screen -= mask
	QDEL_NULL(mask)
	viewer = null
	return ..()

/datum/component/pvp_all_view/proc/on_logout()
	SIGNAL_HANDLER
	qdel(src)

/datum/component/pvp_all_view/proc/on_refresh()
	SIGNAL_HANDLER
	if(cursor_controls_body() && !isnull(cursor_look_angle))
		var/mob/living/player = parent
		var/desired_dir = angle2cardinaldir(cursor_look_angle)
		if(player.dir != desired_dir)
			player.setDir(desired_dir)
	refresh()
	on_cursor_aim()

/datum/component/pvp_all_view/proc/on_direction(datum/source, old_dir, new_dir)
	SIGNAL_HANDLER
	// setDir emits before assigning dir.
	refresh(new_dir)

/datum/component/pvp_all_view/proc/own_view()
	var/mob/living/player = parent
	return viewer && viewer.mob == player && viewer.eye == player && player.stat != DEAD

/datum/component/pvp_all_view/proc/refresh(facing)
	if(!viewer || !mask)
		return
	sync_cursor_policy()
	if(!own_view())
		QDEL_NULL(smooth_view)
		geometry_key = null
		viewer.screen -= mask
		return
	var/mob/living/player = parent
	if(isnull(facing))
		facing = player.dir
	var/view_angle = dir2angle(facing)
	if(cursor_controls_body() && !isnull(cursor_look_angle))
		view_angle = cursor_look_angle
	var/feather_degrees = GLOB.flashlight_world_settings.active_profile.view_feather_degrees
	if(GLOB.flashlight_world_settings.active_profile.cursor_player_view)
		if(!smooth_view)
			smooth_view = new(viewer, mask)
		var/list/view_dimensions = getviewsize(viewer.view)
		smooth_view.update_view(view_dimensions[1] * world.icon_size, view_dimensions[2] * world.icon_size, viewer.pixel_x, viewer.pixel_y, GLOB.flashlight_world_settings.active_profile, view_angle)
		viewer.screen |= mask
		return
	if(smooth_view)
		QDEL_NULL(smooth_view)
		geometry_key = null
	var/key = "[view_angle]|[viewer.view]|[viewer.pixel_x]|[viewer.pixel_y]|[feather_degrees]"
	if(key != geometry_key)
		geometry_key = key
		var/list/dimensions = getviewsize(viewer.view)
		mask.icon = pvp_all_view_texture(dimensions[1] * world.icon_size, dimensions[2] * world.icon_size, view_angle, viewer.pixel_x, viewer.pixel_y, feather_degrees)
		mask.icon_state = ""
	viewer.screen |= mask

/datum/component/pvp_all_view/proc/on_click(datum/source, atom/target, list/modifiers)
	SIGNAL_HANDLER
	if(!own_view() || istype(target, /atom/movable/screen) || (target in viewer.screen))
		return
	var/mob/living/player = parent
	var/turf/origin = get_turf(player)
	var/turf/destination = get_turf(target)
	if(!origin || !destination || destination == origin || destination.z != origin.z)
		return
	var/angle = dir2angle(player.dir)
	if(cursor_controls_body() && !isnull(cursor_look_angle))
		angle = cursor_look_angle
	var/dx = destination.x - origin.x
	var/dy = destination.y - origin.y
	var/forward = dx * sin(angle) + dy * cos(angle)
	var/threshold = cos(GLOB.flashlight_world_settings.active_profile.view_angle_degrees / 2) * sqrt(dx * dx + dy * dy)
	if(forward < threshold - 0.0001)
		return COMPONENT_INTERRUPT_CLICK
