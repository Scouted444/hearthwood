# Hearthwood

A cozy, cute multiplayer survival game for Windows, made with Godot 4.

You wake up in a quiet forest clearing. Gather sticks and berries, craft tools, chop trees, build a little log cabin, plant a garden, cook by the campfire and fish in the lake, alone or with friends.

## Features
- **Stylized human characters** with a jointed rig and fully procedural animation: walk/run cycles with knees & elbows, idle breathing and fidgets (stretching, looking around, foot tapping), jump & landing squash, chopping, fishing, sitting, sleeping, dancing, and heads that turn to look at things. 8 skin tones, 10 hairstyles, 11 hair colors, 9 hats, 7 outfits (incl. dress & jacket), top & pants colors, a Randomize button and outline toon shading
- **Survival (the cozy kind)**: tummy, warmth and coziness meters. Nights and rain get chilly, so stay near a campfire or under a roof. If you run out you just wake up back at camp.
- **Gathering**: sticks, pebbles, berries, mushrooms and flowers by hand; chop trees and mine rocks (some hold crystals!). Everything regrows.
- **Crafting**: axe, pickaxe, fishing rod
- **Building**: snap-to-grid floors (they become docks over water), log walls, window walls with flower boxes, doorways, thatch and peaked roofs, fences, plus lots of furniture and decor: beds, chairs, benches, tables, bookshelves, lanterns, tiki torches, rugs, picnic blankets, flower pots, bird houses, crystal lamps, pumpkin lanterns, boot planters and a golden fish trophy
- **Fishing**: cast, wait for the bite, then play the reel minigame. 10 fish species plus an old boot, with some only around at night, in the daytime or in the rain, and a legendary Golden Carp.
- **Farming**: garden plots with carrots, strawberries and pumpkins
- **Cooking**: 8 campfire recipes (grilled fish, veggie stew, pumpkin pie, flower tea, ...)
- **A dense, lively forest**: 950 choppable trees in 7 kinds, ferns, shrubs, flower meadows, reeds and cattails, fallen logs, mossy boulders and thick grass. The forest runs all the way out to snowy mountains.
- **Landmarks**: a starter camp, a lake dock with a lantern and bench, a signpost, dirt paths, an old well, mysterious stone ruins and an abandoned camp
- **Day/night cycle** with sunsets, stars, a moon and fireflies, plus **weather** (sun, clouds, rain)
- **Wildlife**: deer that graze and run off, bird flocks, fish jumping in the lake, hopping bunnies, duck families and butterflies
- **Cozy Journal** with 15 goals and a fish collection
- **Multiplayer** for 2-16 players over LAN/internet (ENet): chat with speech bubbles, emotes (wave, dance, sit, love, cheer), shared building and farming, and sleeping together to skip the night
- **A living world**: trees, bushes and grass sway in the wind (harder in storms), grass parts around players, nearby trees fade out of the camera's way
- Generated music-box soundtrack, footsteps, birdsong, crickets at night, rain, lapping water, crackling fires and wind, all synthesized in code
- Graphics setting (Low / Medium / High) for older or integrated GPUs, autosave

## Controls
WASD move - Shift run - Space jump - Mouse look - Scroll zoom - E interact - Click use tool / place - 1-4 tools - B build - R rotate - X remove - Tab bag & crafting - J journal - G emotes - T chat - Q snack - F5 save - Esc menu

## Multiplayer
One player clicks **Host for Friends**. Others type the host's IP and click **Join Friend**. The host's local IP shows in the Esc menu. On the same Wi-Fi that's all you need. Over the internet, the host forwards **UDP port 24680**.

## Building
Every push to `main` builds `Hearthwood.exe` with GitHub Actions. Before the export, the workflow runs headless self-tests for solo play and for a real host+join multiplayer session. Download the exe from the latest release.
