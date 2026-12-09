# Directional lighting

## No Light (player-only blackout)

Separate selectable profile under Game Master > Setting Round > FlashLight World, implemented in `no_light/blackout.dm`. PVP No Light remains functional stock lighting. Enabled managed player lamps flash seven times (0.1s off/on phases, about 1.4s total), then shut down through native switch/attachment paths. Already-off lamps do not flash. Native main/helper emitter gates prevent reactivation until profile exit; attempted toggles are reconciled back to off. Only active blink sequences keep the existing owner processor running, with fourteen finite phases and no sleeping loop or per-phase backend rebuild.

NPC and room lighting are unchanged. Equipment ownership/login changes re-evaluate the policy; an enabled newly acquired player source also flashes. Profile exit cancels an unfinished sequence; lamps that completed shutdown stay off and can be switched on normally. Native armor helpers and gun/helmet attachment state are included. Existing module exclusions (lanterns, flares, decorative lamps) remain. Static review only: compilation/tests were not run at user request; timing, seven visible flashes, lock, profile cancellation and NPC transfers need in-game confirmation.

## NPC armor spawn binding

Ownership reconciliation now also refreshes the native holder when owner policy is unchanged. NPC spawning can equip armor before placing the mob on a turf; previously the stock light could retain a null holder until player login rebuilt it. A deferred initial pass and turf/container presence transitions rebind the main overlay and native helper. Normal walking does not queue extra owner work. Lamp on/off and native/player policy are unchanged; no forced toggles or per-step rebuild. Static checks only, no build/tests; NPC spawn and container exit need manual confirmation.

## Equipment owner policy

Custom round lighting now applies only to equipment directly located on a living mob with a client. NPCs, disconnected bodies, floor items and items inside storage use the stock backend. A persistent ownership component coalesces item movement/equip/drop and holder login/logout into a one-shot update on SSdirectional_light (about0.1s); it rebuilds the backend only if the effective policy changes. This also handles off items. Player armor retains range4; NPC armor and stock helper lights retain their native parameters. Source on/off is not changed. Prototypes use their existing stock comparison settings when not player-owned. No per-tick global scan, sight/AI changes or new include. Compilation/tests not run; pickup/drop, NPC-player transfers, armor equip, logout/login and mode changes need manual verification.

## Darkness gate numeric correction and body tuning

The static visibility Boolean is no longer interpreted as full brightness. Adaptation samples numeric lumcount and static corner maxima; opaque neighbor turfs are not light sensors. Existing local forward samples, thresholds and timers remain. Own-body fill is now12%, without the additive adaptation fill on its silhouette. These values supersede earlier8%/18% descriptions. VV fields on vision_dark_adaptation: debug_state, debug_brightness, debug_sample (brightest cell coordinates), debug_last_process (world.time); they distinguish light resets, waiting, adapted and invalid view/render inputs without logs. No build/tests run; runtime acceptance pending.

## Vision dark adaptation

Light-gate correction: detection now uses the brightest native-visible sample in the forward radius2 area, including the origin, rather than only the player's cell. Native static_light_visible also resets adaptation (its corner-based decision can differ from average lumcount). Rear/out-of-radius tiles are excluded; native view excludes occluded terrain. The previous thresholds/timing remain, but only genuinely dark visible surroundings qualify. Fill/blur outputs are absent from client.screen initially and detached after fade-out; the private radius target is retained. No builds/tests run; illuminated-room/dark-room and doorway transitions require manual confirmation. This supersedes the origin-only description below.

Vision checks the owner's physical turf lighting at4Hz. At <=0.03 lumcount it starts a3-second dark timer; >=0.06 or positive overlay dynamic_lumcount resets it. Personal silhouette/adaptation surfaces do not affect those counters. After the delay, a client-only radius2-tile fill and blurred grayscale view fade in over2 seconds; light fades them out over0.3 seconds. Timing has up to0.25-second sampling latency. These are local illumination estimates, not a pixel/retinal sensor.

A cached radial mask on private plane-198 follows the body; no sight flags or world luminosity change. Native see_in_dark (ordinary humans2), walls/blackness and final Vision rear concealment remain authoritative. The softened copy reads the finished GAME target and is clipped after blur; HUD and own silhouette are excluded. Existing18% self fill remains. Only active Vision instances process, with no terrain scans or per-frame raster generation; destruction removes all surfaces and processing. Other profiles, armor and flashlights are unchanged. Source review only, no compilation/tests: manual checks needed for adaptation timing, light return, wall/door edges, moving/prone alignment, remote-eye and mode exit.

## Vision own-body dim fill

Vision now adds a client-only neutral18% fill to LIGHTING_PLANE, bounded by the existing live own-body/equipment alpha silhouette. It does not restore the flashlight halo or draw an unlit sprite above the world. Existing composition supplies depth; overlapping scenery inside the silhouette may receive the small fill, so wall overlap still needs manual review. No blur, extra plane, world source or per-frame server polling. Fill follows the Vision lifecycle (including with flashlight off), and its relay is removed before the private silhouette target on cleanup. Other profiles, armor and beam smoothing are unchanged. Static review only; no tests/build run. Darkness, prone/crawl, equipment and mode exit require in-game confirmation.

## Flashlight origin halo removed (2026-12-08)

The shared beam aperture now contains only its feathered forward cone; the small radial origin halo is removed from both texture generation and light factors. The exact zero-distance sample remains lit for source-turf visibility, but the even-sized texture never samples that point, so it creates no visible circle. Smooth rotation, world shadows, armor and Vision are unchanged. Existing pixel smoothing remains. Static review only; no tests or compilation. User verification is needed to determine whether this removes the reported near-body stripe. The cached cone texture requires a rebuilt/restarted game to reflect the source change.

## Vision prone silhouette correction

The attached own-silhouette image now uses RESET_TRANSFORM together with KEEP_APART. Its render source already contains the player's pose transform; inheriting that transform again can rotate the mask away from the prone body and reveal floor beside it. Native loc attachment/gliding, mask geometry and target lifecycle are unchanged. Static review only; lying/standing transitions and crawling still need in-game confirmation. No tests/compiler run.

## Vision soft boundary and own silhouette (2026-12-08)

The approved visual concept replaces Vision's near-body clear pocket: no polynomial rear displacement and no circular color exemption remain in its raster. Total view stays210 degrees with central110 fully clear. The outer35 degrees per side now fade smoothly inward (70..105 off-axis); peripheral color still transitions55..95 degrees to55% desaturation.48 cached span bands replace24; no per-angle raster generation or full-image pixel scan is added. These values supersede earlier10-degree/near-body-patch descriptions below. PVP_All is unchanged.

`vision/self_visibility.dm` builds a private full-view alpha silhouette (-199) from the player's live render target and a client-only image attached to the player. Inverse alpha filters exempt that exact silhouette from blackout and desaturation. It restores original lit/composited world pixels, not a raw sprite on top of walls: native occlusion remains, and there is no floor halo or circular clear area. Current grouped equipment/pose/transform is supplied by BYOND; no appearance polling. Human sprites already use KEEP_TOGETHER. For other bodies the flag is temporarily added; owned target/flag are restored at cleanup if the target has not been replaced by another system. Existing targets are reused. Floating-plane overlays remain outside the body group.

The existing screen_loc anchor, TILE_BOUND bounds and0.08s rotation are preserved. Destroy removes the silhouette image/master and the shared relay filter on mode exit/death/logout/remote-eye transition. Additional client render cost is unmeasured. Static checks only; no compilation/tests. Manual checks: own body while turning/walking, held equipment changes, lying down, wall overlap, transparency and mode switching. Render-target alignment in BYOND516 remains runtime-unverified.

## Vision color pass restored

Peripheral desaturation is enabled again. The user clarified that the black squares were wall shadows, not confirmed rendering corruption; the temporary isolation was reversed.210-degree visibility, outer10-degree fade, corrected screen_loc anchor, TILE_BOUND and animation are preserved. Wall-shadow logic was not changed. No tests/compiler were run.

## Vision screen bounds correction (2026-12-07)

Vision's private masters, oversized rotors and public relays use `TILE_BOUND`: alpha clipping alone does not stop BYOND from expanding map borders to fit a large screen icon. This prevents these surfaces from requesting extra map-control space. The shared blackout relay's original flags are restored on Vision exit.210-degree perception, saturation, animation and All behavior are unchanged. Source checked only; screenshot acceptance pending, no compilation/tests performed.

## Folder layout

### Vision 210 perception (2026-12-07)

Vision alone uses210 degrees: central110 fully colored,50 degrees of sharp peripheral vision on each side, rear150 hidden. The proposed5-degree focus is nested in the central110 and has no separate visual effect. Saturation decreases gradually from55 to95 degrees off axis, reaching55% desaturation; only95..105 fades to black. Lighting and walls still apply. The compact near-body exception preserves the own sprite.

`vision/perception.dm` caches north-facing blackout and peripheral masks (16 entries), generated with24 column-span bands and a small local body patch. Both private rotors (-201/-200) share the existing0.08-second animation; changing direction does not regenerate raster pixels. The peripheral mask mixes a grayscale copy of the existing lit game-world render target below all fullscreen/runechat/HUD relays, without changing global world filters or revealing hidden geometry. Own-body color is exempt. Cleanup removes both targets and the world copy. Click gating follows210 degrees; PVP_All keeps180. This is visual FOV, not network anti-cheat. Two masks plus the copied viewport add client GPU work; runtime performance and appearance remain unverified. No tests/build were run.

### Vision cursor look

#### Vision smooth rotation (2026-12-06)

Vision now bypasses per-angle raster publication: vision/smoothing.dm owns a private plane-201 (outside beam channels ending-202), a full-viewport master target and one rotating north-facing mask. The existing fullscreen screen object relays only that target at1,1; an alpha filter clips it to the viewport. The large rotor is never directly published on FULLSCREEN_PLANE. Coverage accounts for viewport diagonal and camera offsets. Angle changes animate only its transform over0.08 seconds; unchanged target notifications do not restart the transition. New targets cancel the old chain and use the shortest signed delta; large turns split into at most two<=90-degree segments. Initial placement or view/camera resize snaps to avoid uncovered corners. Exit, remote camera, death and logout destroy the private surfaces. PVP_All retains its direct viewport-raster path.

The existing5-degree/10Hz target policy remains; client animation supplies intermediate visual angles. Body/beam/click targeting still use the target angle, so the visible boundary intentionally lags by up to0.08s. No crossfade or intermediate server raster loop is introduced. This replaces the earlier per-sector generation cost in Vision, but adds one private client rendering surface; no performance improvement is claimed without measurement. Runtime clipping/HUD scale, rotation and client cost require manual verification. No compile/tests were run.

Only Vision ties body, view and player-held beam direction to the map cursor. It reuses screen-coordinate mouse tracking (including obscured cells behind walls); HUD/chat/off-map cursor events retain the last look. Conscious, unbuckled players viewing their own body can strafe/backpedal without movement replacing the look. Unconscious/buckled/remote-camera cases retain native facing; ghosts are unchanged. The sprite uses4 cardinal directions; view targets use5-degree steps with the client transition described above. Existing SSdirectional_light coalesces events into one-shot0.1-second updates (at most10Hz); there is no permanent polling. Profile exit/logout removes queued work. Texture generation now occurs on layout changes/cache misses, not every uncached angle. No compile/tests were run. PVP_All and other profiles retain body-facing behavior.

- [`vision/`](vision/): independent Vision profile tuning, inheriting PVP_All equipment and aim rules without copying the renderer.

- [`pvp_light/`](pvp_light/): PVP Light profile (`profile.dm`), beam renderer/controller, cursor aiming, transforms, shadow priority and armor halo (`armor.dm`).
- [`pvp_no_light/`](pvp_no_light/): PVP No Light profile (`profile.dm`) and restoration of native helper lamps (`helpers.dm`). The native overlay engine remains upstream; it is not copied here.
- [`pvp_all/`](pvp_all/): PVP_All inherits PVP Light and adds private forward player-view concealment (`vision.dm`).
- [`shared/`](shared/): round selector, equipment lifecycle/backend switching, common lighting hooks, diagnostic items and existing test source.

The root `_directional_light.dme` includes every source once. Each profile uses the common integration; PVP_All reuses the PVP Light backend rather than duplicating it.

## FlashLight World — global equipment profiles (2026-11-22)

**Vision** is a fourth selectable profile: PVP_All lighting with cursor-facing210-degree perception described above. PVP_All retains its180-degree body-facing view and8-degree fade; PVP Light remains the default. Selecting between All and Vision refreshes existing masks even while stationary. Tune Vision in `vision/profile.dm`. No blur is applied; runtime visual verification remains outstanding.

Admins with `R_ADMIN` can open **Game Master -> Setting Round -> FlashLight World**. Selection is round-owned server memory, not per-player settings or a saved disk preset.

- **PVP Light** (default): the accepted carrier-attached, approximately60-degree beam for portable flashlights, weapon lamps and helmet lamps. Range10/power8 and the existing feathered cone are retained. Armor has only a circular halo covering the source tile and three neighboring tiles in each direction, retaining native power and soft falloff. PVP_All and Vision inherit this halo; their blind zones still hide the rear world.
- **PVP_All**: all PVP Light equipment settings plus a 180-degree forward view for living players, following body direction rather than cursor aim. The rear world is covered by an opaque private screen mask; a small area around the player's own sprite remains visible. HUD, ghosts and remote camera views are not restricted. Ordinary clicks on rear world targets are blocked. This is rendering concealment, NOT server LOS, AI perception, network filtering or an anti-cheat guarantee.
- **PVP No Light**: original equipment lighting, not darkness. It uses the native movable overlay component and each item's existing stock parameters. Original directional-cast lights (guns/Mjolnir) remain directional-cast in this mode. Stock armor/PMC helmet helper lamps are restored. Diagnostic prototypes use the ordinary stock flashlight range5/power1.

Scope includes handheld/pen/low-power flashlights, guns, marine helmets, hardhats and pressure helmets, and both marine armor families including their subtypes. Area lamps, lanterns, flares, glowing slime, static fixtures and environmental lights are unchanged.

All managed items register before their lighting backend is initialized and unregister on destruction. Mode changes traverse that registry, including off/stored items; new items inherit the selected mode. There is no world scan or new polling. Existing `on`, `light_on`, attachment/armor flags, color and runtime gun attachment range/power remain intact. Switching does not call item toggle actions or play their sounds. Gun light values must not be reset to `initial()`: attachments add and subtract their contribution.

Backend switching destroys the outgoing component/direct light before creating the incoming one. Native teardown removes underlays, illumination contributions, subscriptions and custom screen surfaces. Managed native `update_light()` routes through the overlay component rather than creating a second hybrid light. Armor's native overlay clamps positive ranges to4 only in PVP: this engine's range4 mask is224px wide, i.e. three adjacent32px tiles around the source. The item retains its stock range for toggles and restoring No Light. PVP removes the legacy armor directional helper, so no extra cone survives outside the halo.

Selecting the current profile is a no-op. Authorization is checked before and after modal input; choices are server-whitelisted and actual changes are admin-logged. Appearance-only future profiles can update shadow filters without rebuilding geometry.

## Accepted carrier/world compositor

PVP_All uses one raster mask exactly matching getviewsize(client.view) times world.icon_size, anchored at screen1,1 with no transform or external pixel offsets. An inward8-degree smoothstep feather uses24 native column-span bands. Near the player, a compact smooth boundary bend replaces the circular cutout: rear displacement is0.75*tile_size*(1-(lateral/(2*tile_size))^2)^2 within lateral±2 tiles. Both displacement and slope reach zero at its ends. Maximum rear reach is now24px for32px tiles (previously32px); the local8px feather and lateral support are unchanged. Check sprite overlap on turns after this tuning. Distant180-degree visibility is unchanged. Camera offsets are baked into the clipped bitmap. A shared bounded16-entry cache keys width, height, direction, camera offsets and icon size. Cache misses draw clipped spans and a local per-pixel boundary patch; cached turns/movement do not regenerate textures. First-use generation and client texture costs remain unmeasured. No changes to client.view, zoom, global rendering plates, light/shadow processing or polling are introduced.

PVP_All also restricts held player-directed beam aiming to the body's forward half-plane. A cursor behind the player makes the lamp point along body direction; returning the cursor in front restores mouse aim. The policy runs after raw cursor caching, including on body turns, and profile switches wake existing beams without rebuilding them. Exact sideways aim is allowed. This constrains the beam axis, not its existing cone width; range, armor halo, dropped-item direction and other profiles are unchanged.

PVP_All installs one private screen object with one centered raster appearance per living client, above world/light rendering and below HUD. Geometry changes only on facing/view/camera-offset changes; movement signals do only a cached refresh. Login, logout, death/revival, camera reset and switching away clean up or hide the mask. There is no per-turf scan or new processing subsystem. Scope camera offsets use the existing camera-change notification; other custom camera effects that directly modify client offsets need the same notification. The ordinary client view-change path has one post-change refresh hook. PVP Light remains the default. Manual verification is still required for cardinal/diagonal turns, movement, scopes, reconnect, ghosts and switching all three modes; no compile or runtime tests were run for this addition at the user's request.

`pvp_light/pvp_renderer.dm` generalizes the accepted movement diagnostic. The cone is a visual child of the actual carrier (or dropped item), inheriting native client glide without estimating movement duration or altering mob movement. Worn helmets use their wearer as carrier. Copies of native shadow triangles remain in world-holder coordinates. The original combined mask is hidden, while its geometry, opacity subscriptions and gameplay luminosity ledger remain authoritative.

Every active PVP source owns a unique pair of full-view planes and render targets. This is necessary: shared planes would let one flashlight's shadow clip another flashlight's beam. The reserved band is-9999 through-202, below ordinary world planes; `LOWEST_EVER_PLANE` is-10000. The allocator has4899 pairs (an engine resource bound, not a gameplay quota), reuses only released pairs and reports exhaustion explicitly. A profile switch checks availability before mutating equipment. World children and screen surfaces are removed before a pair can be reused.

The two aligned inputs are composed into existing additive lighting. The cone retains its2px smoothing. A zero-offset opaque black drop-shadow underlay with blur size1 feathers the merged shadow silhouette while keeping its opaque core. Rotating the cone does not rebuild world-shadow geometry. No second geometry solver or per-frame server position loop is introduced.

Screen objects are shared between clients, but each source has independent targets. Client/mob login repairs rebuilt HUDs; ordinary HUD clearing preserves these surfaces. Off, storage and deletion release the source's visuals and surfaces. Same-turf equipment transfers rebind the cone without recalculating geometry. Publication requires geometry for the source's current turf.

The admin spawn paths remain available:
- `/obj/item/device/flashlight/directional_prototype`
- `/obj/item/device/flashlight/directional_prototype/movement_diagnostic`

Both now follow the same round profile. The diagnostic examine text reports profile, channel and geometry status. There is no longer a one-diagnostic-light restriction.

## Limits and performance

This rollout is **not a measured performance optimization**. Each active beam installs two full-view client surfaces for connected clients, including observers away from the source. Many simultaneous lamps may therefore be expensive on clients; performance with100 sources has not been established. Future visibility subscriptions must account for actual camera eye/view, not only mob position, and must not reintroduce movement delays.

Shadow geometry is still tile-based, so the silhouette may change discretely during a smooth step. A carrier's `TILE_BOUND` can cull its child beam for an observer outside the carrier's view. This change does not remove that flag globally or guarantee offscreen light spill. Obstacles remain world-anchored; no shadow-following animation was added.

The separate experimental edge renderer remains parked in `C:/BandaTroopers_RenderLab`, outside the build. This rollout does not import it.

## Native geometry and event costs retained

`shared/accounting.dm` tracks independent static state, area base lighting and actual positive hybrid contributors. Native turf `luminosity` is a boolean output, not a counter. `hybrid_lights_affecting` is a LOS-limited dependency set, not proof that a directional beam illuminates a cell. Rotation, intensity changes, destruction and turf replacement reconcile the same ledger.

`shared/occlusion.dm` distinguishes solid cells from opaque `ON_BORDER` edges. Border occluders trigger bounded local geometry collection (normally at most441 turfs for radius10), because native LOS can hide walls behind the border cell. Extra geometry subscriptions are separate from gameplay illumination. Opacity changes and moving/rotating blockers invalidate only relevant masks.

New masks remain hidden until geometry is ready. After lighting initialization, source movement synchronously moves the world holder without glide and rebuilds shadows; completed work is removed from the native queue. Initialization retains queued calculation. Other obstacle changes retain that queue's cadence. This can move work into movement handling and is not a whole-server CPU saving claim.

The0.1-second directional subsystem remains a deduplicated event queue, not a permanent list of enabled lamps. Full lifecycle events dominate coalesced aim-only work. Mouse angles are cached; unchanged cursor events and sub-degree mouse rotations are suppressed. Turning updates transforms and luminosity over cached candidates, not geometry. Disabled sources release their emitter and subscriptions; stored sources retain only the lifecycle notifications needed for restoration.

## Verification

This change is source-reviewed only. **Compilation, tests and server restart were not run**, per user instruction. In-client behavior and large-source performance remain unverified.

When the user runs a rebuilt version, acceptance should cover:
- Handheld, gun and helmet beams together, facing different directions around a wall; verify independent shadows.
- Walking/running with handheld and worn helmet lamps, dropping/picking up/storing them and reconnecting/observing from a second client.
- Both armor families, repeat off/on: one-tile circular halo, no long secondary beam.
- PVP Light -> PVP No Light -> PVP Light with enabled, disabled and stored equipment; attachment switches and brightness values must remain consistent.
- New item creation in either mode; repeated current-mode selection and deletion should not duplicate lights/screens.

These are manual acceptance steps, not executed results.
