// The private beam channel band ends at-202. Never publish this rotor on FULLSCREEN_PLANE.
#define VISION_ROTATION_PLANE -201
#define VISION_PERIPHERY_PLANE -200

/atom/movable/screen/vision_rotation_master
	icon = null
	screen_loc = "CENTER"
	plane = VISION_ROTATION_PLANE
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR | TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE

/atom/movable/screen/vision_rotation_source
	icon_state = ""
	screen_loc = "CENTER"
	plane = VISION_ROTATION_PLANE
	layer = FULLSCREEN_LAYER
	// Alpha clipping does not prevent oversized screen icons from adding map borders.
	appearance_flags = NO_CLIENT_COLOR | RESET_COLOR | RESET_ALPHA | TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE

/datum/component/pvp_all_view
	var/datum/vision_smooth_view/smooth_view

/// Two private viewport masks per client; neither oversized rotor is published directly.
/datum/vision_smooth_view
	var/client/viewer
	var/atom/movable/screen/pvp_all_view_mask/relay
	var/relay_appearance_flags
	var/atom/movable/screen/vision_rotation_master/master
	var/atom/movable/screen/vision_rotation_source/rotor
	var/atom/movable/screen/vision_rotation_master/periphery_master
	var/atom/movable/screen/vision_rotation_source/periphery_rotor
	var/atom/movable/screen/pvp_all_view_mask/desaturated_world
	var/datum/vision_self_visibility/self_visibility
	var/layout_key
	var/start_angle = 0
	var/target_angle = 0
	var/started_at = 0
	var/transition_time = 0.08 SECONDS

/datum/vision_smooth_view/New(client/new_viewer, atom/movable/screen/pvp_all_view_mask/new_relay)
	viewer = new_viewer
	relay = new_relay
	relay_appearance_flags = relay.appearance_flags
	relay.appearance_flags |= TILE_BOUND
	master = new
	rotor = new
	periphery_master = new
	periphery_master.plane = VISION_PERIPHERY_PLANE
	periphery_master.render_target = "*vision_periphery_\ref[src]"
	periphery_rotor = new
	periphery_rotor.plane = VISION_PERIPHERY_PLANE
	desaturated_world = new
	desaturated_world.appearance_flags |= TILE_BOUND
	// Below every fullscreen/runechat/HUD relay, so it cannot cover flashes or alerts.
	desaturated_world.plane = RENDER_PLANE_NON_GAME
	desaturated_world.layer = 0
	// Preserve luminance/alpha. The mask mixes this sharp copy with original color.
	desaturated_world.color = list(0.2126, 0.2126, 0.2126, 0, 0.7152, 0.7152, 0.7152, 0, 0.0722, 0.0722, 0.0722, 0, 0, 0, 0, 1, 0, 0, 0, 0)
	desaturated_world.add_filter("periphery", 1, alpha_mask_filter(render_source = periphery_master.render_target))
	master.render_target = "*vision_rotation_\ref[src]"
	relay.icon = null
	relay.render_source = master.render_target
	viewer.screen |= list(master, rotor, periphery_master, periphery_rotor, desaturated_world)
	self_visibility = new(viewer)
	// Exempt only the live own silhouette. The original world still supplies depth/lighting.
	relay.add_filter("vision_self", 1, alpha_mask_filter(render_source = self_visibility.master.render_target, flags = MASK_INVERSE))
	desaturated_world.add_filter("vision_self", 2, alpha_mask_filter(render_source = self_visibility.master.render_target, flags = MASK_INVERSE))
	return ..()

/datum/vision_smooth_view/Destroy()
	if(viewer)
		viewer.screen -= list(master, rotor, periphery_master, periphery_rotor, desaturated_world)
	if(relay)
		relay.remove_filter("vision_self")
		relay.render_source = null
		relay.appearance_flags = relay_appearance_flags
	if(rotor)
		animate(rotor)
	if(periphery_rotor)
		animate(periphery_rotor)
	QDEL_NULL(desaturated_world)
	QDEL_NULL(periphery_rotor)
	QDEL_NULL(periphery_master)
	QDEL_NULL(self_visibility)
	QDEL_NULL(rotor)
	QDEL_NULL(master)
	relay = null
	viewer = null
	return ..()

/datum/vision_smooth_view/proc/rotation(angle)
	var/matrix/result = matrix()
	result.Turn(angle)
	return result

/datum/vision_smooth_view/proc/update_view(width, height, offset_x, offset_y, datum/flashlight_world_profile/profile, angle)
	var/datum/hud/hud = viewer.mob?.hud_used
	var/atom/movable/screen/plane_master/world_plate
	if(hud)
		world_plate = hud.plane_masters["[RENDER_PLANE_GAME]"]
	desaturated_world.render_source = world_plate?.render_target
	var/new_layout = "[width]|[height]|[offset_x]|[offset_y]|[profile.view_angle_degrees]|[profile.view_clear_degrees]|[profile.view_feather_degrees]|[profile.view_desaturation]|[world.icon_size]"
	if(new_layout != layout_key)
		layout_key = new_layout
		var/half_width = width / 2 + abs(offset_x)
		var/half_height = height / 2 + abs(offset_y)
		var/diameter = 2 * sqrt(half_width * half_width + half_height * half_height) + 64
		var/size = (floor(diameter / 128) + 1) * 128
		// This texture stays private; angle changes never regenerate its pixels.
		rotor.icon = vision_perception_texture(size, profile)
		periphery_rotor.icon = vision_perception_texture(size, profile, TRUE)
		// Screen objects use screen_loc offsets, not world pixel_x/pixel_y.
		// CENTER anchors a tile, while transform rotates around the large icon's center.
		var/screen_offset_x = -(size - world.icon_size) / 2 - offset_x
		var/screen_offset_y = -(size - world.icon_size) / 2 - offset_y
		rotor.screen_loc = "CENTER:[screen_offset_x],CENTER:[screen_offset_y]"
		periphery_rotor.screen_loc = rotor.screen_loc
		var/icon/viewport_clip = icon('icons/mob/hud/screen1.dmi', "black")
		viewport_clip.Scale(width, height)
		master.add_filter("viewport_clip", 1, alpha_mask_filter(icon = viewport_clip))
		periphery_master.add_filter("viewport_clip", 1, alpha_mask_filter(icon = viewport_clip))
		animate(rotor)
		animate(periphery_rotor)
		rotor.transform = rotation(angle)
		periphery_rotor.transform = rotation(angle)
		start_angle = angle
		target_angle = angle
		started_at = world.time
		return
	// Repeated movement notifications must not restart an already-running transition.
	var/delta = angle - target_angle
	while(delta > 180)
		delta -= 360
	while(delta < -180)
		delta += 360
	if(abs(delta) < 0.001)
		return
	var/progress = clamp((world.time - started_at) / transition_time, 0, 1)
	var/current_angle = start_angle + (target_angle - start_angle) * progress
	delta = angle - current_angle
	while(delta > 180)
		delta -= 360
	while(delta < -180)
		delta += 360
	start_angle = current_angle
	target_angle = current_angle + delta
	started_at = world.time
	// Cancel instead of appending turns. Explicit start avoids using the prior server target.
	turn_surface(rotor, current_angle, delta)
	turn_surface(periphery_rotor, current_angle, delta)

/// Identical timing and endpoints keep the color and blackout contours aligned.
/datum/vision_smooth_view/proc/turn_surface(atom/movable/screen/surface, current_angle, delta)
	animate(surface)
	surface.transform = rotation(current_angle)
	if(abs(delta) > 90)
		animate(surface, transform = rotation(current_angle + delta / 2), time = transition_time / 2, easing = LINEAR_EASING)
		animate(transform = rotation(target_angle), time = transition_time / 2, easing = LINEAR_EASING)
	else
		animate(surface, transform = rotation(target_angle), time = transition_time, easing = LINEAR_EASING)

#undef VISION_ROTATION_PLANE
#undef VISION_PERIPHERY_PLANE
