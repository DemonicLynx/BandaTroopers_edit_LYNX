#define VISION_SELF_PLANE -199

/// Private full-view alpha silhouette, not a raw sprite drawn above walls or lighting.
/atom/movable/screen/vision_self_master
	icon = null
	screen_loc = "CENTER"
	plane = VISION_SELF_PLANE
	appearance_flags = PLANE_MASTER | NO_CLIENT_COLOR | TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE

/datum/vision_self_visibility
	var/client/viewer
	var/mob/living/owner
	var/atom/movable/screen/vision_self_master/master
	var/image/silhouette
	var/atom/movable/screen/vision_self_fill/self_fill
	var/source_target
	var/owns_target = FALSE
	var/added_group_flag = FALSE
	var/datum/vision_dark_adaptation/dark_adaptation

/datum/vision_self_visibility/New(client/new_viewer)
	viewer = new_viewer
	owner = viewer.mob
	// A non-hidden target leaves the original player in the ordinary world compositor.
	source_target = owner.render_target
	if(!source_target)
		source_target = "vision_actor_\ref[src]"
		owner.render_target = source_target
		owns_target = TRUE
	if(!(owner.appearance_flags & KEEP_TOGETHER))
		owner.appearance_flags |= KEEP_TOGETHER
		added_group_flag = TRUE
	master = new
	master.render_target = "*vision_self_\ref[src]"
	silhouette = image(loc = owner)
	silhouette.render_source = source_target
	silhouette.plane = VISION_SELF_PLANE
	silhouette.layer = 1
	// Detach from the owner's group: never feed its own silhouette back into its target.
	// render_source already contains the pose transform; do not inherit it a second time.
	silhouette.appearance_flags = KEEP_APART | RESET_TRANSFORM | RESET_COLOR | RESET_ALPHA | NO_CLIENT_COLOR
	silhouette.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	viewer.screen |= master
	viewer.images |= silhouette
	self_fill = new
	self_fill.render_source = master.render_target
	viewer.screen |= self_fill
	dark_adaptation = new(src)
	return ..()

/datum/vision_self_visibility/Destroy()
	QDEL_NULL(dark_adaptation)
	if(viewer)
		viewer.screen -= self_fill
		viewer.images -= silhouette
		viewer.screen -= master
	QDEL_NULL(self_fill)
	if(owner && !QDELETED(owner))
		// Do not overwrite a target subsequently taken over by another renderer.
		if(owner.render_target == source_target)
			if(owns_target)
				owner.render_target = null
			if(added_group_flag)
				owner.appearance_flags &= ~KEEP_TOGETHER
	QDEL_NULL(silhouette)
	QDEL_NULL(master)
	owner = null
	viewer = null
	return ..()

/// Light the existing world only inside the own silhouette, never draw a sprite over walls.
/// Private to the owner client; no turf luminosity, radial halo or blur is introduced.
/atom/movable/screen/vision_self_fill
	icon = null
	screen_loc = "1,1"
	plane = LIGHTING_PLANE
	layer = LIGHTING_SECONDARY_LAYER
	blend_mode = BLEND_ADD
	appearance_flags = PASS_MOUSE | NO_CLIENT_COLOR | KEEP_TOGETHER | TILE_BOUND
	mouse_opacity = MOUSE_OPACITY_TRANSPARENT
	clear_with_screen = FALSE
	// Neutral 12% fill, preserving the render target's silhouette alpha.
	color = list(0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,1, 0.12,0.12,0.12,0)

#undef VISION_SELF_PLANE
