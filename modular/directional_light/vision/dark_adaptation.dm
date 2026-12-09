#define VISION_DARK_MASK_PLANE -198

PROCESSING_SUBSYSTEM_DEF(vision_dark_adaptation)
	name = "Vision dark adaptation"
	priority = SS_PRIORITY_OBJECTS
	flags = SS_NO_INIT
	wait = 0.25 SECONDS

/atom/movable/screen/vision_dark_master
	icon = null
	screen_loc = "CENTER"
	plane = VISION_DARK_MASK_PLANE
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR | TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE

/// Only existing, natively visible world pixels are brightened and softened.
/datum/vision_dark_adaptation
	var/client/viewer
	var/mob/living/owner
	var/atom/movable/screen/vision_dark_master/master
	var/image/radius_mask
	var/atom/movable/screen/vision_self_fill/fill
	var/atom/movable/screen/pvp_all_view_mask/soft_world
	var/dark_since
	var/adapted = FALSE
	var/hide_after = 0
	/// VV diagnostics: distinguish the gate from missing render inputs without log spam.
	var/debug_state = "created"
	var/debug_brightness = 0
	var/debug_sample = ""
	var/debug_last_process = 0

/datum/vision_dark_adaptation/New(datum/vision_self_visibility/self_view)
	. = ..()
	viewer = self_view.viewer
	owner = self_view.owner
	master = new
	master.render_target = "*vision_dark_radius_\ref[src]"
	radius_mask = image(icon = radius_texture(), loc = owner)
	radius_mask.icon_state = ""
	radius_mask.plane = VISION_DARK_MASK_PLANE
	radius_mask.appearance_flags = KEEP_APART | RESET_TRANSFORM | RESET_COLOR | RESET_ALPHA | NO_CLIENT_COLOR
	radius_mask.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	// Four tile widths: radius two tiles from the source center, not two plus half a tile.
	radius_mask.pixel_x = -1.5 * world.icon_size
	radius_mask.pixel_y = -1.5 * world.icon_size
	fill = new
	fill.render_source = master.render_target
	fill.color = "#303030"
	fill.alpha = 0
	// The body has its own dim fill; adaptation must not add a second light to it.
	fill.add_filter("self", 1, alpha_mask_filter(render_source = self_view.master.render_target, flags = MASK_INVERSE))
	soft_world = new
	soft_world.plane = RENDER_PLANE_NON_GAME
	soft_world.layer = 0.1
	soft_world.appearance_flags |= TILE_BOUND
	soft_world.alpha = 0
	soft_world.color = list(0.2126,0.2126,0.2126,0, 0.7152,0.7152,0.7152,0, 0.0722,0.0722,0.0722,0, 0,0,0,1, 0,0,0,0)
	soft_world.add_filter("softness", 1, gauss_blur_filter(0.8))
	// Clip after blur; do not soften HUD, the own body or pixels outside the radius.
	soft_world.add_filter("radius", 2, alpha_mask_filter(render_source = master.render_target))
	soft_world.add_filter("self", 3, alpha_mask_filter(render_source = self_view.master.render_target, flags = MASK_INVERSE))
	viewer.screen |= master
	viewer.images |= radius_mask
	START_PROCESSING(SSvision_dark_adaptation, src)
	process()

/datum/vision_dark_adaptation/proc/radius_texture()
	var/static/icon/texture
	if(texture)
		return texture
	var/size = 4 * world.icon_size
	texture = icon('icons/mob/hud/screen1.dmi', "black")
	texture.Scale(size, size)
	var/center = (size + 1) / 2
	var/radius = size / 2
	for(var/x in 1 to size)
		for(var/y in 1 to size)
			var/distance = sqrt((x - center) ** 2 + (y - center) ** 2) / radius
			var/weight = clamp((1 - distance) / 0.4, 0, 1)
			weight = weight * weight * (3 - 2 * weight)
			texture.DrawBox(rgb(255, 255, 255, round(255 * weight)), x, y, x, y)
	return texture

/datum/vision_dark_adaptation/process()
	debug_last_process = world.time
	if(viewer && !adapted && world.time >= hide_after)
		viewer.screen -= list(fill, soft_world)
	if(!viewer || QDELETED(owner) || viewer.mob != owner || viewer.eye != owner || owner.stat != CONSCIOUS)
		debug_state = "inactive view or consciousness"
		dark_since = null
		set_adapted(FALSE)
		return
	var/datum/hud/hud = owner.hud_used
	var/atom/movable/screen/plane_master/world_plate
	if(hud)
		world_plate = hud.plane_masters["[RENDER_PLANE_GAME]"]
	soft_world.render_source = world_plate?.render_target
	var/turf/origin = get_turf(owner)
	if(!origin || !soft_world.render_source)
		debug_state = "missing turf or world render source"
		dark_since = null
		set_adapted(FALSE)
		return
	// Personal client surfaces never enter either physical lighting counter.
	var/brightness = visible_light_level(origin)
	debug_brightness = brightness
	if(brightness >= 0.06)
		debug_state = "reset by light"
		dark_since = null
		set_adapted(FALSE)
		return
	if(isnull(dark_since))
		if(brightness > 0.03)
			debug_state = "too bright to start"
			return
		dark_since = world.time
	if(world.time - dark_since >= 3 SECONDS)
		set_adapted(TRUE)
	debug_state = adapted ? "adapted" : "waiting for darkness delay"

/// Native visibility first: do not let hidden or rear-room lights affect adaptation.
/datum/vision_dark_adaptation/proc/visible_light_level(turf/origin)
	var/brightness = turf_light_level(origin)
	debug_sample = "[origin.x],[origin.y],[origin.z]"
	if(brightness >= 0.06)
		return brightness
	var/datum/component/pvp_all_view/vision = owner.GetComponent(/datum/component/pvp_all_view)
	var/angle = dir2angle(owner.dir)
	if(vision?.cursor_controls_body() && !isnull(vision.cursor_look_angle))
		angle = vision.cursor_look_angle
	var/sine = sin(angle)
	var/cosine = cos(angle)
	var/view_limit = cos(GLOB.flashlight_world_settings.active_profile.view_angle_degrees / 2)
	for(var/turf/nearby in view(2, owner))
		if(nearby == origin || nearby.z != origin.z || nearby.opacity)
			continue
		var/dx = nearby.x - origin.x
		var/dy = nearby.y - origin.y
		var/distance = sqrt(dx * dx + dy * dy)
		if(distance > 2 || dx * sine + dy * cosine < view_limit * distance)
			continue
		var/sample = turf_light_level(nearby)
		if(sample > brightness)
			brightness = sample
			debug_sample = "[nearby.x],[nearby.y],[nearby.z]"
		if(brightness >= 0.06)
			return brightness
	return brightness

/datum/vision_dark_adaptation/proc/turf_light_level(turf/target)
	var/area/lighting_area = target.loc
	if(lighting_area.area_has_base_lighting || target.dynamic_lumcount > 0)
		return 1
	var/brightness = target.get_lumcount()
	// Visibility is Boolean, not brightness. Measure the corners numerically instead.
	if(target.static_lighting_object)
		brightness = max(brightness, target.lighting_corner_NE?.largest_color_luminosity || 0, target.lighting_corner_SE?.largest_color_luminosity || 0, target.lighting_corner_NW?.largest_color_luminosity || 0, target.lighting_corner_SW?.largest_color_luminosity || 0)
	return clamp(brightness, 0, 1)

/datum/vision_dark_adaptation/proc/set_adapted(enabled)
	if(adapted == enabled)
		return
	adapted = enabled
	if(enabled)
		viewer.screen |= list(fill, soft_world)
	else
		hide_after = world.time + 0.3 SECONDS
	var/duration = enabled ? 2 SECONDS : 0.3 SECONDS
	animate(fill, alpha = enabled ? 255 : 0, time = duration)
	animate(soft_world, alpha = enabled ? 255 : 0, time = duration)

/datum/vision_dark_adaptation/Destroy()
	STOP_PROCESSING(SSvision_dark_adaptation, src)
	if(viewer)
		viewer.screen -= list(master, fill, soft_world)
		viewer.images -= radius_mask
	QDEL_NULL(soft_world)
	QDEL_NULL(fill)
	QDEL_NULL(radius_mask)
	QDEL_NULL(master)
	owner = null
	viewer = null
	return ..()

#undef VISION_DARK_MASK_PLANE
