# dwl animation research

Checked on 2026-12-11. Local refs point to `.local/src/dwl/dwl.c` as it was at 14:46 that day. The file was being edited while I read it, so line numbers may drift by a few lines.

## Answer

Yes, it is possible. Upstream dwl will never ship it, but an official patch exists and its code only uses wlr_scene calls that wlroots 0.19 already has.

* Upstream dwl lists "Animations and visual effects" as a non goal for the main code (`https://codeberg.org/dwl/dwl/src/branch/main/README.md`, `Feature non-goals` list).
* wlr_scene has no tween or animation API. It only has building blocks: node position (`wlr_scene.h:286`), buffer dest size (`:509`), buffer opacity (`:521`), a walk over buffers (`:323`) and subsurface clip (`:648`). Source: `https://gitlab.freedesktop.org/wlroots/wlroots/-/raw/0.19/include/wlr/types/wlr_scene.h`.
* So the compositor must move nodes itself on each tick. dwl already puts every managed window through one function, `resize()` (dwl.c:2586), which makes this cheap to add.

## Options found

* **dwl patches: `animation`** (official patch repo)
  * Animates: window open (zoom from half size) and every non interactive move or resize, with a cubic bezier curve. No close animation (the `CliClosing` enum is declared but never used). No tag switch animation (`view()` and `arrange()` are not touched).
  * How: keeps from/to/current boxes per client. A `wl_event_loop` timer fires every 16 ms, interpolates the box and moves the scene node, borders and clip. Window content is clipped, not scaled.
  * Target: dwl 0.9 (`animation-0.9.patch`) and dwl main at commit e203845 (`animation-e203845.patch`). dwl 0.9 needs wlroots 0.20 (`https://codeberg.org/dwl/dwl/raw/tag/v0.9/config.mk` line 11).
  * Status: added 2026-09-29, last fix 2026-09-30 ("fix: animation glitches and zoom logic"). Author pi66. Diffstat: 3 files, 144 insertions, 24 deletions.
  * Link: `https://codeberg.org/dwl/dwl-patches/src/branch/main/patches/animation`
* **dwl patches: `scenefx`** (also `blur`, which needs scenefx)
  * Animates: nothing. It adds rounded corners, shadows and blur.
  * Target: scenefx 0.5 and wlroots 0.20 (patch Makefile hunk uses `scenefx-0.5`, context shows `wlroots-0.20`). Raw file: `https://codeberg.org/dwl/dwl-patches/raw/branch/main/patches/scenefx/scenefx.patch`.
  * Status: active, last update 2026-12-05. It sat in stale patches from 2025-12-18 to 2026-10-29 (commits a9c57d0698 and 730f15e95e). The older live version targeted scenefx 0.2 and wlroots 0.18 (commit eae3d7ec62). So no version of this patch was ever made for wlroots 0.19.
  * Link: `https://codeberg.org/dwl/dwl-patches/src/branch/main/patches/scenefx`
* **scenefx library** (wlrfx), MIT license
  * A drop in replacement for the wlr_scene API with its own renderer for blur, shadow, rounded corners (README at `https://github.com/wlrfx/scenefx`).
  * Version to wlroots map, from each tag's `meson.build`: 0.2.1 and 0.3 need wlroots 0.18, 0.4.1 needs 0.19 (line 82), 0.5 needs 0.20 (line 91). Latest release is 0.5 (2026-07-08). Repo pushed 2026-12-06.
  * It gives effects, not animations. You still write the tween code.
* **mango** (was maomaowm by DreamMaoMao, the old GitHub name now redirects to `https://github.com/mangowm/mango`)
  * Animates: window open, move and close, tag transitions, layer surfaces (README line 30). Effects via scenefx: blur, shadow, corner radius, opacity (README line 33). Built on dwl, credits owl for the animation base (README lines 92 to 94).
  * How: frame driven. The output frame handler steps every client and fadeout tween, commits, then asks all outputs for a new frame while anything still moves (`src/manage/monitor.c:1437` to `1477`). Close animation uses a scene snapshot kept alive after unmap (`src/animation/client.c:1485` `init_fadeout_client`, `src/animation/common.c:383` `wlr_scene_tree_snapshot`). Tag slide lives in `src/animation/tag.c:11` and `:139`. All animation code is about 3750 lines (`src/animation/*.c`).
  * Target: wlroots 0.20 and scenefx 0.5 (`meson.build` lines 34 and 39).
  * Status: very active, release 0.19.14 on 2026-12-10. License GPL 3.0 (`LICENSE` line 9).
* **fwm** by Faevon
  * Began as a dwl fork. README line 13 claims window, layer and workspace animations with named curves. Ties to wlroots 0.20 (README line 102).
  * Status: archived on Codeberg (API `archived: true`, last update 2026-08-11). Not a real option.
  * Link: `https://codeberg.org/Faevon/fwm`

## Hook points in ur dwl.c

* Frame event: `createmon()` binds `wlr_output.events.frame` to `rendermon()` (dwl.c:1321). `rendermon()` (dwl.c:2531) commits the scene. A frame driven tween steps there, then calls `wlr_output_schedule_frame()` (`wlr_output.h:370` in 0.19) while anything still moves. That is the mango way and it syncs to vsync, unlike the 16 ms timer in the patch.
* Catch: `rendermon()` skips the commit while any tiled client has a pending resize (dwl.c:2543). During an animation that freezes frames until the client acks the configure. Mango only skips when animations are off (`src/manage/monitor.c` about line 1450).
* Move and resize: `resize()` (dwl.c:2586) is the only place that sets node position, borders and clip for managed windows. `tile()`, `monocle()`, `setmon()`, `setfullscreen()` and the alwayscenter code in `mapnotify()` all go through it. Interactive drag passes `interact = 1`, which the patch keeps instant.
* Open: `mapnotify()` (dwl.c:2138) creates the scene tree. Only a flag is needed here.
* Close: `unmapnotify()` destroys the scene tree right away (dwl.c:3622). A close animation needs a snapshot of the buffers, kept alive until the tween ends.
* Tag switch: `view()` (dwl.c:3803) calls `arrange()`, which turns nodes on or off instantly (dwl.c:620). A slide needs `arrange()` to keep leaving windows enabled, move them off screen, then disable them at the end.

## Porting cost into this setup

* `git apply` of the animation patch will fail on several hunks. Its base is dwl 0.9, ur tree is 0.8 with 4 patches. Port by hand.
* Hunks u can drop:
  * `client.h` `client_set_size` returning the serial: already done in ur tree (client.h:341).
  * `rendermon()` hunk: ur `rendermon()` already has the same skip with `c->resize` (dwl.c:2543). The patch only renames it to `c->serial`.
* Hunks that conflict:
  * `tile()`: the patch rewrites its body, and gaps already rewrote it (dwl.c:3447). Fix: skip this hunk and put the 6 line "opening" reset at the top of `resize()` instead. Then gaps stays as is.
  * `mapnotify()`: context differs (ur version has per app share and alwayscenter edits). It is a 1 line insert, add it by hand.
* No conflict: bar (draws to its own `m->scene_buffer`), pertag (only `view()`, which the patch does not touch).
* Estimated lines for open plus move or resize: about 110 added in dwl.c and 4 in config.h (curve and duration).
* Switch timer to frame driven: about 15 more lines in `rendermon()` and `setup()`.
* Close fade or shrink: about 80 to 120 lines (snapshot in `unmapnotify()`, list of dying trees, opacity via `wlr_scene_node_for_each_buffer` and `wlr_scene_buffer_set_opacity`).
* Tag slide: about 60 to 100 lines in `arrange()` plus a per client "leaving" state.
* scenefx effects: not possible on wlroots 0.19 with an existing patch. It needs dwl 0.9, wlroots 0.20 and scenefx 0.5. CachyOS repos have both (`wlroots0.20` 0.20.2, `scenefx` 0.5 in cachyos extra v3), but that means rebasing all 4 patches plus ur dwl.c edits onto dwl 0.9.

## Recommendation

* Want only smooth tiling? Hand port the animation patch: open plus move or resize, about 110 lines, no new deps, works on wlroots 0.19. Drop the `tile()` hunk as above so gaps stays untouched.
* Want close and tag slides too? Add them later on top, about 150 to 220 more lines. Only do it if u really miss them.
* Want blur, rounded corners and full animations out of the box? Mango does all of it, but it is a different compositor with its own config. U would lose ur dwl.c edits and patches.
* Skip scenefx for now: no wlroots 0.19 path exists.
