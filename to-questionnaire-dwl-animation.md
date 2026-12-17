# dwl animation: decide what to build

**Purpose:** decide if I add animations to my dwl, which ones, and how (hand port, switch to Mango, or wait for dwl 0.9).

**From:** me now, **To:** me later, **How your answers will be used:** the answers pick the plan: what gets ported into `.local/src/dwl/dwl.c`, or what gets dropped.

## Context

I run dwl 0.8 dev on wlroots 0.19 with the bar, gaps, pertag and per app share patches, plus my own edits in `dwl.c` (status drawer, tray icons). The official `animation` patch in dwl patches animates window open (zoom from half size) and every move or resize with a bezier curve on a 16 ms timer. It targets dwl 0.9 on wlroots 0.20, but it only uses wlr_scene calls that 0.19 has. A hand port costs about 110 lines. Close fade adds about 80 to 120 lines, and tag slide adds about 60 to 100 lines. Mango is a dwl based compositor that animates everything, but switching means losing my `dwl.c` setup. Full notes with sources: `docs/research/dwl-animation.md`.

## How to answer

Takes about 10 minutes. Write short answers. "Don't know" is fine: then write what would help u find out.

## Which animations

### Which single animation would I miss most if I had only 1?

_Why this matters: if the answer is close or tag switch, the official patch alone does not cover it._

>

### Do I want window open animation (zoom from half size)?

>

### Do I want move and resize animation, even for every tiling change when a window opens or closes?

_Why this matters: in tiling, 1 new window moves every other window, so the screen moves a lot._

>

### Do I want a close fade, at about 80 to 120 extra lines?

>

### Do I want a tag switch slide, at about 60 to 100 extra lines?

>

### What max duration feels ok before it feels slow (eg 150 ms, 250 ms)?

>

## Port or switch

### Is keeping my own `dwl.c` (drawer, tray, patches) worth more than getting every animation from Mango?

_Why this matters: this decides port vs switch._

>

### Am I ok to maintain about 110 to 330 extra lines of C by hand in `dwl.c`?

>

### Would I rather wait for dwl 0.9 and apply the patch as it is, instead of a hand port now?

>

## Risks and pitfalls

### Do I play games or use apps where any input delay or frame drop matters?

_Why this matters: animations draw extra frames; a timer based patch can add work while things move._

>

### Is it ok if a window looks stretched for a moment during a resize animation?

_Why this matters: the app resizes after the animation, so the buffer is scaled while it moves._

>

### Must I keep a keybind or setting to turn animations off fast?

>

### How will I test it before using it daily (nested dwl, second tty, other)?

>

## Upgrade path

### When do I plan to move to wlroots 0.20 and dwl 0.9?

>

### If I move, am I ok to rebase all 4 patches plus my edits at the same time?

_Why this matters: the port could be done during that rebase, so the work happens 1 time, not 2._

>

### Do I want scenefx effects (blur, shadow, rounded corners) at the same upgrade?

>

## Anything else?

Anything I did not ask that should change the plan?

>
