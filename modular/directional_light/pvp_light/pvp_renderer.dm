// Private full-view channels are below ordinary world planes and never shared by live lamps.
// BYOND accepts planes -10000..10000; LOWEST_EVER_PLANE reserves -10000 as the floor.
#define DIRECTIONAL_PVP_FIRST_SHADOW_PLANE -9999
#define DIRECTIONAL_PVP_CHANNEL_CAPACITY 4899

GLOBAL_DATUM_INIT(directional_pvp_channels, /datum/directional_pvp_channels, new)
GLOBAL_LIST_EMPTY(directional_pvp_masks)

/// A finite engine resource, not a gameplay quota. Never alias an occupied channel.
/datum/directional_pvp_channels
	var/capacity = DIRECTIONAL_PVP_CHANNEL_CAPACITY
	var/next_channel = 1
	var/list/free_channels = list()
	/// Text keys avoid treating numeric channel IDs as positional list indices.
	var/list/owners = list()

/datum/directional_pvp_channels/proc/available_channels()
	return length(free_channels) + capacity - next_channel + 1

/datum/directional_pvp_channels/proc/claim(atom/movable/lighting_mask/flashlight_60/pvp/owner)
	var/channel_id
	if(length(free_channels))
		channel_id = free_channels[length(free_channels)]
		free_channels.len--
	else if(next_channel <= capacity)
		channel_id = next_channel++
	else
		message_admins("PVP Light: исчерпан диапазон плоскостей рендера ([capacity] источников). Новый луч не создан; занятые каналы не переиспользованы.")
		stack_trace("PVP Light renderer exhausted its [capacity] private channels.")
		return 0
	owners["[channel_id]"] = owner
	return channel_id

/// Call only after the owner's world children and screen surfaces have been detached.
/datum/directional_pvp_channels/proc/release(channel_id, atom/movable/lighting_mask/flashlight_60/pvp/owner)
	if(!channel_id)
		return
	var/channel_key = "[channel_id]"
	if(owners[channel_key] != owner)
		stack_trace("PVP Light refused to release channel [channel_id] for a non-owner.")
		return
	owners -= channel_key
	free_channels += channel_id

/// Native geometry/accounting stays authoritative; its combined appearance is never drawn.
/atom/movable/lighting_mask/flashlight_60/pvp
	var/channel_id = 0
	var/atom/movable/directional_pvp_visual/cone/beam_visual
	var/atom/movable/directional_pvp_visual/shadow/shadow_visual
	var/atom/movable/visual_carrier
	var/datum/directional_pvp_view/pvp_view
	var/beam_start_angle = 0
	var/beam_target_angle = 0
	var/beam_started_at = 0
	var/beam_visual_radius
	var/beam_transition_time = 0.08 SECONDS

/atom/movable/lighting_mask/flashlight_60/pvp/Initialize(mapload, ...)
	. = ..()
	channel_id = GLOB.directional_pvp_channels.claim(src)
	GLOB.directional_pvp_masks += src

/atom/movable/lighting_mask/flashlight_60/pvp/Destroy()
	GLOB.directional_pvp_masks -= src
	set_visual_carrier(null)
	QDEL_NULL(beam_visual)
	if(mask_holder && shadow_visual)
		mask_holder.vis_contents -= shadow_visual
	QDEL_NULL(shadow_visual)
	// Remove every render input/output before another source may own this plane pair.
	QDEL_NULL(pvp_view)
	GLOB.directional_pvp_channels.release(channel_id, src)
	channel_id = 0
	return ..()

/atom/movable/lighting_mask/flashlight_60/pvp/calculate_lighting_shadows()
	if(!channel_id)
		// Allocation failure was reported explicitly. Never display an unmasked fallback.
		awaiting_update = FALSE
		return FALSE
	. = ..()
	invisibility = INVISIBILITY_ABSTRACT
	if(.)
		if(!pvp_view)
			pvp_view = new(channel_id)
			beam_visual = new
			beam_visual.plane = pvp_view.beam_plane
			shadow_visual = new
			shadow_visual.plane = pvp_view.shadow_plane
			mask_holder.vis_contents += shadow_visual
		var/list/world_shadows = list()
		for(var/mutable_appearance/native_shadow as anything in shadows)
			var/mutable_appearance/world_shadow = new(native_shadow)
			// Undo only the native mask's local transform. The world holder never glides.
			world_shadow.transform *= transform
			world_shadow.render_target = null
			world_shadow.plane = pvp_view.shadow_plane
			world_shadows += world_shadow
		shadow_visual.overlays = world_shadows
	sync_beam()

/atom/movable/lighting_mask/flashlight_60/pvp/ensure_shadows_ready()
	. = ..()
	sync_beam()

/atom/movable/lighting_mask/flashlight_60/pvp/rotate(angle)
	. = ..()
	// World shadow copies are independent of rotation; do not rebuild their geometry.
	sync_beam()

/atom/movable/lighting_mask/flashlight_60/pvp/set_radius(new_radius, transform_time = 0)
	. = ..()
	sync_beam()

/atom/movable/lighting_mask/flashlight_60/pvp/set_intensity(intensity = 1)
	. = ..()
	sync_beam()

/atom/movable/lighting_mask/flashlight_60/pvp/set_color(colour = "#ffffff")
	. = ..()
	sync_beam()

/// Inherit actual carrier glide. Never estimate a movement duration or animate transfers.
/atom/movable/lighting_mask/flashlight_60/pvp/proc/sync_beam()
	if(!beam_visual)
		return
	var/obj/item/source = attached_atom
	var/atom/movable/new_carrier
	if(istype(source) && !QDELETED(source) && shadows_ready && mask_holder?.loc == get_turf(source))
		new_carrier = source.flashlight_world_carrier()
	set_visual_carrier(new_carrier)
	shadow_visual.invisibility = new_carrier ? INVISIBILITY_LIGHTING : INVISIBILITY_ABSTRACT
	if(!new_carrier)
		return
	beam_visual.icon = icon
	beam_visual.icon_state = icon_state
	sync_beam_rotation()
	beam_visual.color = color
	beam_visual.alpha = alpha
	beam_visual.blend_mode = blend_mode

/// Only the cone turns; the independent world shadow channel clips every intermediate frame.
/atom/movable/lighting_mask/flashlight_60/pvp/proc/beam_rotation_matrix(angle)
	var/matrix/result = matrix()
	result.Scale(radius / 4)
	result.Turn(angle)
	result.Translate((world.icon_size - 256) / 2, (world.icon_size - 256) / 2)
	return result

/atom/movable/lighting_mask/flashlight_60/pvp/proc/sync_beam_rotation()
	if(isnull(beam_visual_radius) || beam_visual_radius != radius)
		animate(beam_visual)
		beam_visual.transform = transform
		beam_start_angle = current_angle
		beam_target_angle = current_angle
		beam_started_at = world.time
		beam_visual_radius = radius
		return
	var/delta = current_angle - beam_target_angle
	while(delta > 180)
		delta -= 360
	while(delta < -180)
		delta += 360
	// Color/intensity/shadow updates must not restart a turn already in progress.
	if(!delta)
		return
	var/progress = clamp((world.time - beam_started_at) / beam_transition_time, 0, 1)
	var/visible_angle = beam_start_angle + (beam_target_angle - beam_start_angle) * progress
	delta = current_angle - visible_angle
	while(delta > 180)
		delta -= 360
	while(delta < -180)
		delta += 360
	beam_start_angle = visible_angle
	beam_target_angle = visible_angle + delta
	beam_started_at = world.time
	animate(beam_visual)
	beam_visual.transform = beam_rotation_matrix(visible_angle)
	if(abs(delta) > 90)
		animate(beam_visual, transform = beam_rotation_matrix(visible_angle + delta / 2), time = beam_transition_time / 2, easing = LINEAR_EASING)
		animate(transform = beam_rotation_matrix(beam_target_angle), time = beam_transition_time / 2, easing = LINEAR_EASING)
	else
		animate(beam_visual, transform = beam_rotation_matrix(beam_target_angle), time = beam_transition_time, easing = LINEAR_EASING)

/atom/movable/lighting_mask/flashlight_60/pvp/proc/set_visual_carrier(atom/movable/new_carrier)
	if(visual_carrier == new_carrier)
		return
	if(beam_visual)
		animate(beam_visual)
	beam_visual_radius = null
	if(visual_carrier)
		UnregisterSignal(visual_carrier, COMSIG_PARENT_QDELETING)
		visual_carrier.vis_contents -= beam_visual
	visual_carrier = new_carrier
	if(visual_carrier)
		RegisterSignal(visual_carrier, COMSIG_PARENT_QDELETING, PROC_REF(on_carrier_deleted))
		visual_carrier.vis_contents += beam_visual

/atom/movable/lighting_mask/flashlight_60/pvp/proc/on_carrier_deleted()
	SIGNAL_HANDLER
	set_visual_carrier(null)
	if(shadow_visual)
		shadow_visual.invisibility = INVISIBILITY_ABSTRACT

/// Keep the diagnostic mask path spawnable; it uses the same isolated production compositor.
/atom/movable/lighting_mask/flashlight_60/movement_diagnostic
	parent_type = /atom/movable/lighting_mask/flashlight_60/pvp

/// Different planes escape the carrier's KEEP_TOGETHER group. No TILE_BOUND is added here.
/// A TILE_BOUND carrier can nevertheless cull its child outside another player's view.
/atom/movable/directional_pvp_visual
	anchored = TRUE
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	invisibility = INVISIBILITY_LIGHTING
	appearance_flags = KEEP_TOGETHER|KEEP_APART|RESET_TRANSFORM|RESET_COLOR|RESET_ALPHA
	vis_flags = NONE

/atom/movable/directional_pvp_visual/cone
	blend_mode = BLEND_ADD

/atom/movable/directional_pvp_visual/cone/Initialize(mapload, ...)
	. = ..()
	add_filter("pixel_smoother", 3, gauss_blur_filter(2))

/atom/movable/directional_pvp_visual/shadow

/// Deliberately not /screen/plane_master: normal HUD enumeration must not create these.
/atom/movable/screen/directional_pvp_master
	icon = null
	clear_with_screen = FALSE
	screen_loc = "CENTER"
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = PLANE_MASTER|NO_CLIENT_COLOR
	blend_mode = BLEND_DEFAULT

/atom/movable/screen/directional_pvp_master/shadow

/atom/movable/screen/directional_pvp_master/beam

/atom/movable/screen/directional_pvp_relay
	icon = null
	clear_with_screen = FALSE
	screen_loc = "1,1"
	plane = LIGHTING_PLANE
	layer = LIGHTING_SECONDARY_LAYER
	blend_mode = BLEND_ADD
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	appearance_flags = PASS_MOUSE|NO_CLIENT_COLOR|KEEP_TOGETHER

/// One screen set per source, shared by clients. This costs two full-view surfaces per beam.
/// Preserve observer/login behavior without introducing polling or frame-position updates.
/datum/directional_pvp_view
	var/shadow_plane
	var/beam_plane
	var/list/screen_objects

/datum/directional_pvp_view/New(channel_id)
	. = ..()
	shadow_plane = DIRECTIONAL_PVP_FIRST_SHADOW_PLANE + (channel_id - 1) * 2
	beam_plane = shadow_plane + 1
	var/shadow_target = "*directional_pvp_shadows_[channel_id]"
	var/beam_target = "*directional_pvp_beam_[channel_id]"
	var/atom/movable/screen/directional_pvp_master/shadow/shadow_master = new
	shadow_master.plane = shadow_plane
	shadow_master.render_target = shadow_target
	GLOB.flashlight_world_settings.active_profile.apply_shadow(shadow_master)
	var/atom/movable/screen/directional_pvp_master/beam/beam_master = new
	beam_master.plane = beam_plane
	beam_master.render_target = beam_target
	// Both targets are full-view surfaces, not recentered per-object appearances.
	beam_master.add_filter("world_shadows", 1, alpha_mask_filter(render_source = shadow_target, flags = MASK_INVERSE))
	var/atom/movable/screen/directional_pvp_relay/relay = new
	relay.render_source = beam_target
	screen_objects = list(shadow_master, beam_master, relay)
	RegisterSignal(SSdcs, COMSIG_GLOB_CLIENT_LOGGED_IN, PROC_REF(on_client_login))
	RegisterSignal(SSdcs, COMSIG_GLOB_MOB_LOGGED_IN, PROC_REF(on_mob_login))
	for(var/client/viewer as anything in GLOB.clients)
		attach_view(viewer)

/datum/directional_pvp_view/Destroy()
	UnregisterSignal(SSdcs, list(COMSIG_GLOB_CLIENT_LOGGED_IN, COMSIG_GLOB_MOB_LOGGED_IN))
	for(var/client/viewer as anything in GLOB.clients)
		viewer.remove_from_screen(screen_objects)
	QDEL_LIST(screen_objects)
	return ..()

/datum/directional_pvp_view/proc/attach_view(client/viewer)
	if(!viewer)
		return
	for(var/atom/movable/screen/screen_object as anything in screen_objects)
		if(!(screen_object in viewer.screen))
			viewer.add_to_screen(screen_object)

/// Appearance-only profiles update the shadow surface without rebuilding native geometry.
/datum/directional_pvp_view/proc/apply_profile(datum/flashlight_world_profile/profile)
	for(var/atom/movable/screen/directional_pvp_master/shadow/shadow_master in screen_objects)
		profile.apply_shadow(shadow_master)

/datum/directional_pvp_view/proc/on_client_login(datum/source, client/viewer)
	SIGNAL_HANDLER
	attach_view(viewer)

/datum/directional_pvp_view/proc/on_mob_login(datum/source, mob/logged_in)
	SIGNAL_HANDLER
	// This follows client.screen reset and HUD recreation, including ghost/reentry.
	attach_view(logged_in.client)

#undef DIRECTIONAL_PVP_FIRST_SHADOW_PLANE
#undef DIRECTIONAL_PVP_CHANNEL_CAPACITY
