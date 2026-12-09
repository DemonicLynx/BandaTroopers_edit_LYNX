/// Canonical north-facing masks. Rotation never calls this rasterizer.
/proc/vision_perception_texture(size, datum/flashlight_world_profile/profile, peripheral = FALSE)
	var/static/list/cache = list()
	var/key = "[size]|[world.icon_size]|[profile.view_angle_degrees]|[profile.view_clear_degrees]|[profile.view_feather_degrees]|[profile.view_desaturation]|[peripheral]"
	if(cache[key])
		return cache[key]
	var/icon/texture = icon('icons/mob/hud/screen1.dmi', "black")
	texture.Scale(size, size)
	texture.DrawBox("#00000000", 1, 1, size, size)
	var/center = (size + 1) / 2
	var/outer = profile.view_angle_degrees / 2
	var/fade_start = outer - profile.view_feather_degrees
	var/band_start = peripheral ? profile.view_clear_degrees / 2 : fade_start
	// Color remains gradual across the full periphery even with a wider blackout fade.
	var/band_end = peripheral ? outer - 10 : outer
	var/strength = peripheral ? profile.view_desaturation : 1
	// Each angular contour is y = abs(x) * cot(angle), including angles over90.
	// Increasing contours overwrite smaller rear regions, not alpha-composite bands.
	for(var/step in 1 to 48)
		var/fraction = step / 48
		var/angle = band_start + (band_end - band_start) * fraction
		var/slope = cos(angle) / sin(angle)
		var/opacity = round(255 * strength * fraction * fraction * (3 - 2 * fraction))
		for(var/column in 1 to size)
			var/top = min(size, floor(center + abs(column - center) * slope))
			if(top >= 1)
				texture.DrawBox(rgb(0, 0, 0, opacity), column, 1, column, top)
	// No near-body deformation or clear circle: live own-alpha handles self visibility.
	if(length(cache) >= 16)
		cache.Cut(1, 2)
	cache[key] = texture
	return texture
