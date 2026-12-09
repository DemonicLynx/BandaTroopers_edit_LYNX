/// Retained admin spawn path; it now uses the same isolated compositor as other PVP lamps.
/obj/item/device/flashlight/directional_prototype/movement_diagnostic
	name = "movement diagnostic flashlight"
	desc = "Diagnostic flashlight using the round's PVP Light or original stock light profile."
	directional_beam_mask_type = /atom/movable/lighting_mask/flashlight_60/movement_diagnostic
	raillight_compatible = FALSE
	ground_offset_x = 0
	ground_offset_y = 0

/obj/item/device/flashlight/directional_prototype/movement_diagnostic/get_examine_text(mob/user)
	. = ..()
	. += SPAN_NOTICE("FlashLight World: [GLOB.flashlight_world_settings.active_profile.name].")
	if(!directional_beam_enabled)
		. += SPAN_NOTICE("Штатный круговой свет обычного фонарика: дальность 5, мощность 1. Наш направленный луч отключён.")
		return
	. += SPAN_NOTICE("Луч привязан к изображению носителя; тени закреплены на карте. Каждый включённый источник имеет отдельный канал.")
	. += SPAN_NOTICE("Расчёт формы теней остаётся поклеточным. Производительность при большом количестве источников ещё не измерена.")
	var/datum/component/directional_beam/beam = GetComponent(/datum/component/directional_beam)
	var/atom/movable/lighting_mask/flashlight_60/pvp/mask = beam?.emitter?.our_mask
	if(mask)
		. += SPAN_NOTICE("Канал: [mask.channel_id]; геометрия: [mask.shadows_ready ? "готова" : "ожидание"].")
