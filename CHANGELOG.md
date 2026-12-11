# Changelog

What each release added, for guest authors (which runner a feature needs) and
embedders. The ABI version is still 0: additions keep it (see
[ABI.md, Versioning](https://github.com/emdzej/gasm/blob/main/spec/ABI.md#gasm-abi-v0));
guests can probe for newer imports with `gasm.has`. Versions are the git tags and
the package versions (`gasm-sdk`, `gasm-host`, `@emdzej/gasm-host`).

## 0.17.0 (2026-12-11)

Guests:
- Godot 4.8 (was 4.7.2): `godot.wasm`, `godot-2d.wasm` and `godot-mt.wasm` load packs
  exported with the 4.8 editor; export with 4.8 (packs from a newer engine are refused).
  The engines are smaller: `godot.wasm` 26.8 MB (was 32.1), `godot-2d.wasm` 22.1 MB
  (26.4), `godot-mt.wasm` 26.6 MB (31.5). 4.8's additions that reach the Compatibility
  renderer work on gasm: the 3D example has a `Decal` and a `Trail3D`, the UI example
  theme sounds on its buttons (mixed by the gasm audio driver, so they are in the audio
  hash) and a `Label` with `resize_font_to_fit`.

C SDK:
- `gasm_add_game` links with `--no-wasm-opt`: clang otherwise runs any `wasm-opt` on
  `PATH` after the link (Homebrew's binaryen), which strips the names the loop helper's
  Asyncify removelist needs, so games with their own main loop or threads trapped.

## 0.16.1 (2026-11-03)

Runners:
- `gasm-run` (window): audio no longer goes silent after a long frame (a load). After
  an underrun the device callback played silence while it threw away the samples it
  was waiting for, so the queue rarely got back to the target latency and the game
  stayed silent or garbled. It now keeps them. `GASM_AUDIO_LOG=1` logs the audio queue
  once a second.

## 0.16.0 (2026-10-24)

Runners:
- `gasm:media` (ABI addition; NIP #23, design/media.md, phase 1): audio streams the
  runner fetches, decodes and plays after the game's own audio: internet radio
  (live, with ICY titles) and tracks. `open({"url"})`, `play`, `pause`, `close`,
  `set_volume`, `set_lowpass`, `caps`, `state`, `error`, `position`, `duration`,
  `metadata`, `metadata_version`. `gasm-run` decodes MP3, AAC-LC, Ogg Vorbis and FLAC
  (Symphonia, MPL-2.0: THIRD-PARTY.txt), buffers about 2 s, reconnects live streams
  that drop. The permission is its own: the manifest's `"media": true` and the
  player's yes (asked up front), or `--allow-media[=hosts]`; https only, private and
  loopback addresses only when listed, 4 streams. Headless runs refuse without the
  flag. Browsers (phase 2): the JS host's `MediaStreams` with the same rules, played
  by a backend the embedder gives (`mediaBackend: new ElementMedia()`, an `<audio>`
  element per stream: Web Audio's gain and low-pass with CORS, element volume
  without, no ICY titles); Worker mode relays to the page; the player has
  `?allowmedia[=hosts]` and asks the manifest's question; `gasm-headless` refuses. SDK:
  `gasm::media::Stream`. Test guest `mediatest`, `scripts/media-test.sh` (a local
  https radio).
- `gasm.set_fullscreen(on)` and `gasm.is_fullscreen()` (ABI addition): a game asks
  for fullscreen and reads back what the player sees. Honoured only within 5 s of a
  key press or click, as browsers require (so a game can't take the screen on its
  own); leaving always is. Native window runner and the web player (the stage
  element; Worker mode too); headless runs answer 0 on every runner. JS embedders
  opt in with `onFullscreen` and keep `host.fullscreen` current. SDKs:
  `gasm::set_fullscreen` / `gasm::is_fullscreen`, `gasm_set_fullscreen` /
  `gasm_is_fullscreen`. Godot: `window_set_mode(FULLSCREEN / WINDOWED)` and
  `window_get_mode` (which said `MINIMIZED` before). `inputtest`: F switches.
- Fullscreen in `gasm-run`'s window: F11 (`--fullscreen-key`), Alt+Enter and, on
  macOS, Ctrl+Cmd+F switch to borderless fullscreen on the window's monitor and
  back; `--fullscreen` starts that way. The game doesn't get those keys; it sees the
  resize (a GL game draws at the display's full resolution).
- `gasm-run --profile <out.json>` (NiP #22): the game's main thread sampled every
  millisecond with wasmtime's `GuestProfiler`, written in the Firefox Profiler's
  format when the game ends, with the share of the run spent inside calls to the
  runner. Time in those calls counts for the guest function that made them.

C SDK (`gasm_gl.c`, so SDL 3 and Godot too):
- GL calls that set what is already set never leave the guest (NiP #22): vertex
  attributes per vertex array, the array and element buffers, the active unit and its
  textures, the program and small uniform values. Godot's Compatibility renderer
  repeats state freely: NiP's Głowno went from 57.7k to 35.0k calls a frame, and the
  time inside calls to the runner from 26.5 % to 19.7 % of a headless run (8 % less
  in all; in a window ANGLE's share of each call is saved too). Only state is
  skipped, never uploads; frames render pixel-identical (checked through ANGLE).
  Rust guests forward these calls as before.
- `glMapBufferRange` with an invalidate bit zeroes the mapped copy (GL leaves it
  undefined): what a game left unwritten was uploaded from leftover heap bytes, so
  `gltest`'s hash depended on memory layout.
- Godot's and `gltest`'s golden hashes change (the cache's tables move Godot's heap,
  and its hash maps key on addresses; the runners agree).

Godot:
- Audio streams through the `Gasm` singleton (gasm:media, phase 3): `can_play_media`,
  `media_open(url)`, `media_refusal`, `media_play`, `media_pause`, `media_close`,
  `media_set_volume`, `media_set_lowpass`, `media_caps` (a Dictionary),
  `media_state` (`MEDIA_*` constants), `media_error`, `media_position`,
  `media_duration`, `media_metadata` (a Dictionary), `media_metadata_version`. A
  handle it didn't hand out is an error, not a trap. New example `media`.
- `make godot-mt-names`: `godot-mt.wasm` with its function names (SCons option
  `gasm_names=yes`: the link without `-s`, `wasm-opt -g`), for profiles.
- Measured for NiP #22 (headless, NiP's Głowno, 8 workers): an engine built for
  speed (`optimize=speed`, `wasm-opt -O3`) is 3.7 % faster than `-Oz` (96.8 against
  93.4 frames/s) at 1.7 times the size, and SIMD (`-msimd128`) adds nothing; the
  release engines stay as they are. A third of that run's main thread is gasm-run's
  GL layer (the model alone, no ANGLE).

## 0.15.0 (2026-10-10)

Godot:
- `godot-mt.wasm` headless draws big scenes again (NiP #20): with no pool threads
  `WorkerThreadPool::get_thread_count()` said 0, so the scene culler's threaded path
  (over 1000 instances) ran a group task of 0 elements and culled, so drew, nothing.
  It says at least 1 on gasm now, as in `godot.wasm`.
- Textures in RGB8, L8 and LA8 (fonts' glyph caches, WebP pictures without alpha)
  go up as RGBA8 (NiP #19): ANGLE emulates those formats on Metal and D3D, and an
  upload took 10-60 ms in a busy frame (a 500 x 500 RGBA8 one takes 0.3 ms).
  Measured in a window, NiP's Łódź, 25 s driving: frames over 33 ms 85 -> 10, mean
  43.7 -> 55.3 fps. Godot's golden hashes change (the uploads hash as RGBA8).

## 0.14.0 (2026-10-10)

Runners:
- Real threads natively (wasi-threads; NiP #17, phase 1): a game built for
  `wasm32-wasip1-threads` (plain pthreads, imported shared memory) runs each
  thread on an OS thread with its own instance sharing the memory. `--threads
  <n>` caps them (the CPU count in a window, 0 headless: `thread-spawn` fails, so
  hashes compare). Worker threads compute (WASI, `gasm.time_ms`, `gasm.log`); a
  trap on any thread ends the game. The Node runner and the player load such
  games single-threaded (`GasmHost.load(module, { bytes })`). New test guest
  `mttest` (4 threads: 3.9 times the speed of one on an M1 Pro).
- Real threads in the JS host (NiP #17, phase 3): the same wasi-threads games on a
  pool of Workers started with the game (`threads: n`; `gasm-headless --threads`),
  in Node and on cross-origin isolated pages in Worker mode. The player gives them
  threads there (and says why not elsewhere); the website's player isolates itself
  with a service worker (`isolate-sw.js`), since GitHub Pages can't send the headers.
  `scripts/serve-isolated.mjs` serves the repo isolated for development.
- `gasm:gl` games in Worker mode: WebGL 2 on a transferred canvas (`glCanvas`); the
  copy key works there too.
- `gasm.max_threads()`: how many worker threads the run allows (0 headless and in
  the JS host), so a game sizes its pool instead of failing to spawn. Worker
  threads read assets too (a copy taken when the thread starts).

Godot:
- `godot-mt.wasm`, the engine with threads (NiP #17): `WorkerThreadPool` and
  threaded resource loading on OS threads in `gasm-run` (`--threads`; the pool
  sized from `gasm.max_threads()`) and on Workers in the web player (isolated
  pages: the website's is), on the calling thread where the runner allows none
  (headless runs), with the same hashes as `godot.wasm`. The player's new
  "Godot: worker threads" example uses it (eight deflate blocks: 303 ms on one
  thread, 51 ms on eight workers in Chrome).
  New example `threads` (eight deflate blocks: 318 ms on one thread, 63 ms on
  eight on an M1 Pro). Engine fixes in `godot.patch`: no DNS resolver thread
  and no ThorVG thread on gasm, and the pool's calling-thread fallback works in a
  threaded build (it indexed a pool thread that didn't exist).
- The window runner's catch-up frames (it fell behind and runs several in a row,
  showing the last) are skipped by Godot, which steps by real time anyway; their
  input is kept for the next frame (NiP #18). Before, a slow frame was followed by
  up to three more frames of work at once with deltas near 0, so the hitch got
  worse and the frame rate hid it. `Time.get_ticks_usec()` was right all along
  (µs, monotonic). Headless runs never catch up, so hashes don't change.

## 0.13.0 (2026-10-08)

Runners:
- The window's icon (NiP #16): `--icon <png>`, or the manifest's `"icon"` (a PNG
  asset), on Windows and Linux (macOS uses the app bundle's); `--app-class
  <name>` sets the X11 class / Wayland app id so Linux desktops match a
  `.desktop` entry.
- A game's id (its saves, remembered answers, default folders) is `--storage-id`,
  else the `id` of a manifest the launcher gives (`--manifest`, asset
  `gasm.manifest`), else a Godot pack's file name (`--asset game.pck=mygame.pck`),
  else the module's file name (NiP #15). Every Godot game no longer shares
  `gasm/godot/`, and a versioned launcher file keeps its saves. An `id` embedded
  in the game is ignored (namespaces are the runner's choice). The player keeps
  an opened Godot pack's saves under its file name too.

Godot:
- High-level multiplayer through gasm-relay (NiP #7): `Gasm.create_relay_peer(url)`
  is a `MultiplayerPeer` (RPCs, `MultiplayerSynchronizer`, `MultiplayerSpawner`)
  with no Godot server: the room's first player serves (peer 1), Godot's server
  relay connects the clients. New example `relaymp`; `scripts/net-test.sh` runs a
  native and a Node peer that must get each other's RPCs.
- `user://` writes that can't be stored now fail where the game sees it: a file
  that would pass 1 MiB makes `store_buffer()` return `false` at once, a full
  store or a path too long sets `get_error()`, and the log says which limit
  (NiP #15). Folders in `user://` work (documented).
- The examples turn Godot's boot splash off
  (`application/boot_splash/show_image=false`): gasm's runners show their own
  while the engine loads, so a game no longer gets two in a row. Godot's MIT
  license asks only for its notices (shipped in `THIRD-PARTY.txt`), not a logo;
  the Godot guide says how to turn it off or replace it. The Godot golden hashes
  moved (their first frames are the game now).

## 0.12.0 (2026-10-06)

ABI:
- The capabilities manifest (the roadmap item): JSON in the custom section
  `gasm.manifest` (Rust `gasm::manifest!`, C `GASM_MANIFEST` in
  `gasm_manifest.h`), or the asset `gasm.manifest` / `gasm-run --manifest`.
  `requires`: a runner lacking one refuses the game before it starts (both
  runners); `hosts` and `files`: the window runner and the player ask once,
  before the game starts. `gasm-run --info` prints it and whether this runner can
  run the game. `GasmHost.manifest`, `parseManifest`, `moduleManifest`.
  `fetchtest` has one.

Runners:
- Mods with permissions: a mod's manifest (`<stem>.json` next to the pack) can ask
  for hosts; the player is asked before the game starts, and a refused mod isn't
  mounted (`mods.refused` says why; headless runs need `--allow-net` to cover
  them). A broken manifest refuses its mod.
- The player takes mods for Godot games: "mods…" picks a folder of packs, used
  from the next start, with the same questions. New player game `godot-mods`.
- Mods (NiP #13): `--mods <dir>` (both runners) mounts the folder's resource packs
  (`*.pck`, `*.zip`) as assets `mods/<name>`, read on demand, in name order;
  unreadable ones are refused, logged and listed in asset `mods.refused`;
  `--no-mods` turns them off. The release bundles' `run-godot` passes
  `~/Documents/<game>/mods/`. No ABI change.

Godot:
- `Gasm.get_mods()` (load order, ready for `ProjectSettings.load_resource_pack`)
  and `Gasm.get_refused_mods()`. New examples `mods` and `modpack` (a mod that
  replaces a settings file and adds a scene); determinism cases with and without
  the mod.

## 0.11.0 (2026-10-05)

ABI:
- `gasm:clipboard` (optional): `set_text` and `get_text`. Copying is always
  allowed; pasted text is readable only during the frame that carries the
  player's paste key press (Ctrl/Cmd+V). Both runners (the window runner and the
  player; headless runs have an empty clipboard), the Rust SDK
  (`gasm::clipboard`), and Godot's `DisplayServer.clipboard_*`, so pasting into
  `LineEdit`/`TextEdit` works. `GasmHost` takes `onCopyText` and a step's
  `paste`.
- `gasm:files` (optional): `save(name, mime, data)` and `state(handle)`: files
  for the player (NiP #11). Natively images go to `Pictures/<game>/`, the rest
  to `Downloads/<game>/` (`--save-dir`, `--no-save`; names made safe, never
  overwritten); the player offers a download; headless runs write only with
  `--save-dir` (both runners). Rust SDK `gasm::files`; Godot:
  `Engine.get_singleton("Gasm").save_file(bytes, name, mime)`. `GasmHost` takes
  `onSaveFile`.
Godot:
- A smaller engine for 2D games, `godot-2d.wasm` (no 3D: 26.4 MB, 6.7 MB
  gzipped, against 32.1 / 8.1 MB), built by `make godot` next to the full one and
  shipped in the release bundles and the player (which runs the 2D examples on
  it); `make godot-custom GODOT_PROFILE=game.gdbuild` builds a game's own engine
  from a Godot build profile.
- `WebSocketPeer` on `gasm:net` (NiP #7), so multiplayer works: clients
  in a `gasm-relay` room, or `WebSocketMultiplayerPeer` against a Godot server
  outside gasm. Binary messages, no servers. New example `net` (players as
  squares in a relay room; `scripts/net-test.sh` runs a native and a Node peer).
  The `Gasm` singleton also has `get_param(name)` for launch parameters.
- Modifier keys follow the frame's key events in order, so a quick
  Ctrl+V (Ctrl released within the same frame) is still Ctrl+V.

Runners:
- `@emdzej/gasm-host/splash`: `playSplash(canvas or draw)`, the gasm splash screen
  for pages that run games with `GasmHost` (until now only the player showed it).
  It holds on the logo until `ready()`; a key or click shortens it. The player
  uses it too.
- Player consent (the roadmap item): the window runner and the browser player
  ask before a game connects to a host nobody allowed up front (`gasm:net`,
  `gasm:fetch`; once per host) and, natively, before its first save for the
  player. Four answers: allow this time, always allow, not now, never; "always"
  and "never" are remembered per game (natively `<data dir>/gasm/consent/`,
  `--forget-consent <game|all>`; in the player `localStorage`, "forget answers").
  The request waits for the answer (natively the game pauses while the question
  is on screen); no ABI change. `--allow-net`/`--save-dir` answer in advance,
  `--no-ask` refuses instead of asking, headless runs never ask. The player no
  longer allows every host: `?allownet[=hosts]`, or the relay field's host.
  `GasmHost` and `GasmWorker` take `ask(subject)`.
- A screenshot on the clipboard (NiP #6): F2 copies the game's frame, in
  `gasm-run`'s window (2D and `gasm:gl` games; `--copy-key <code|none>`) and in
  the web player (every kind of game; `?copykey=`). The key also reaches the game.

## 0.10.0 (2026-10-05)

Website:
- The home page's background is a gasm game: `guests/bricks`, a brick breaker
  that plays itself in gasm's colours (26 KB), running on `@emdzej/gasm-host`
  behind the hero. It takes the hero's shape, pauses off screen and shows a still
  frame with reduced motion.

SDKs:
- SDL 3: OpenGL ES on `gasm:gl` for programs linked with `lib/gasm_gl.o`
  (CMake `SDL3::GL`): `SDL_GL_CreateContext` (ES up to 3.0), `SDL_GL_GetProcAddress`,
  `SDL_GL_SwapWindow`, GL windows at the drawable's size and following it, and
  `SDL_Renderer` on SDL's GLES 2 renderer (on the GPU). SDL itself doesn't import
  `gasm:gl` (it finds GL through a weak `gasm_gl_get_proc_address`), so programs
  without it are unchanged, hashes included. Examples: `sdk/sdl3/examples/gl`,
  SDL's snake on GLES 2 (`sdl3-snake-gl`); both are determinism cases.
- C SDK, GLES: `gasm_gl_get_proc_address(name)` (`src/gasm_gl_proc.c`, generated)
  for loaders; client-side vertex and index arrays (GLES 2 code, SDL's GLES 2
  renderer) are copied into buffers at the draw.

Runners:
- gasm:gl is much cheaper per call (NiP #10). The model kept vertex array
  attributes in one table that every draw and delete scanned, so Godot, which
  makes and frees a buffer and a vertex array per 2D polygon each frame, slowed
  down with the square of its draw count. Each vertex array now has its own
  record and buffers know which arrays use them. Natively, imports take their
  arguments without a heap allocation and the model hashes with FxHash; in JS
  the imports are bound methods. Godot drawing 660 polylines a frame: 22 -> 97
  fps on ANGLE (gasm-run), 19 -> 309 frames/s null GL natively, 9 -> 226 in Node.
  Hashes are unchanged.
- `gasm-run --gl-stats`: gasm:gl calls a frame, by name, printed when the game
  ends.
- `--app-id <text>` (`gasm-run`, `gasm-headless`): gasm:fetch requests identify
  the game, `User-Agent: <text> gasm-run/<version>` (NiP #8). Without it the
  runner sends `gasm-run/<version>` (`gasm-headless/<version>` in Node);
  browsers keep their own. `GasmHost` takes it as `userAgent` (Node only).
- Audio keeps playing when the game drops below its frame rate or the output
  device changes (NiP #12). Natively the stream is rebuilt when it fails or the
  default device changes (checked once a second; a macOS system sound could
  stall it), and the buffer grows from 60 ms by 30 ms steps, up to 150 ms, after
  repeated underruns. `gasm_gl.frame_shown` now answers 0 only during catch-up
  frames on both runners (1 headless).
- Godot: audio is mixed by elapsed time instead of one frame's worth per frame,
  so sound no longer stutters or stops when the game runs below 60 fps; it skips
  drawing on catch-up frames (`frame_shown`).
- Guest memory is capped: 1 GiB by default, `--memory-limit <MiB>` (0: none) on
  both runners, `memoryLimit` for `GasmHost` and `GasmWorker`. Natively a
  growth past it traps (a wasmtime resource limiter); browsers can't refuse a
  guest's own growth, so the JS runner checks after each guest call and traps
  with the same message. `gasm-host`: `LoadOptions::memory_limit`.
- gasm:gl model (both runners): a draw with an enabled attribute that has no
  buffer is `INVALID_OPERATION`, and attribute indices from 16 are
  `INVALID_VALUE`, as in WebGL (Chrome reported them, the null GL didn't).
- The gasm splash screen: a moment of Pong in the style of gasm's icon that
  turns into the logo and the name, about 1.6 s, while the game loads (natively
  the module compiles meanwhile, so a slow-to-compile game like Godot starts no
  later than before). The same frames on both runners
  (`runners/native/src/splash.rs`, `lib/splash.js`, compared by `gen-abi.mjs
  --check`), shown like 2D frames. A key or click shortens it; off with
  `gasm-run --no-splash` and the player's `?nosplash`, and never in headless runs
  or `--window-screenshot`. `@emdzej/gasm-host` exports `splashFrame` for pages
  that embed games. `gasm-host`: `Game::compile` / `load_module` and
  `Session::compile_in_background` / `start_compiled` split compiling from
  starting.

## 0.9.1 (2026-10-05)

Games:
- Godot: resizing the window (or the browser canvas) resizes the game. The gasm
  platform never told Godot the drawable's size had changed, so games kept
  rendering at their starting size in a corner of a larger window.

## 0.9.0 (2026-10-04)

ABI (additions, ABI version still 0):
- `gasm:fetch` (optional module): HTTP(S) requests made by the runner, TLS
  included, polled per frame: `request` (JSON method/URL/headers + body),
  `state`, `status`, `headers`, `read` (the body as it arrives), `close`. Both
  runners (natively ureq on rustls/ring with the OS certificates; in JS
  `fetch()`), the same refusals everywhere (forbidden headers, methods, URLs),
  16 requests, 64 MiB bodies. Off natively unless `--allow-net`;
  `--allow-net=host,*.domain` limits gasm:fetch and gasm:net to those hosts
  (every redirect hop is checked). Headless `--fetch-record DIR` /
  `--fetch-replay DIR` make runs reproducible (both runners, one format).
  Rust `gasm::fetch::Request`; Godot: `HTTPRequest`/`HTTPClient` work (a gasm
  `HTTPClient`), `https://` too. Design: design/fetch.md. Asked for by Nowhere
  in Particular.
- `gasm.utc_offset_minutes()`: the player's time zone, minutes east of UTC now
  (daylight saving included); 0 in headless runs. Both runners; Rust
  `gasm::utc_offset_minutes()` (0 on older runners), C `gasm_utc_offset_minutes()`
  (probe `gasm.has` first). Godot's `Time.get_datetime_*_from_system()` and
  `get_time_zone_from_system()` now give local time and the offset instead of UTC.

- `gasm.asset_version(name)`: assets the embedder replaces while the game runs
  get a new version (0 as launched). Embedders: `Game::set_asset` /
  `remove_asset` (`gasm-host`), `GasmHost.setAsset` / `removeAsset`,
  `GasmWorker.setAsset` (`@emdzej/gasm-host`). Launchers:
  `gasm-run --watch-asset name=path` (and the Node runner) re-reads a file
  whenever it changes, in place or by a rename. Rust `gasm::asset_version`,
  C `gasm_asset_version`; Godot: `FileAccess.get_modified_time("res://...")`.
  `gasm-host`: `Session` has a new field, `watch_assets`. Asked for by Nowhere in
  Particular.

SDKs:
- Rust: `gasm::net::Conn::open` returned `None` for a denied connection only
  after closing handle -1, which traps: a game without `--allow-net` crashed
  instead of seeing `None`.

Runners:
- Browser runner, gasm:gl: pixels that aren't bytes reach WebGL as the typed
  array it requires (`Float32Array` for `FLOAT`, `Uint16Array` for `HALF_FLOAT`
  and packed 16-bit types, `Uint32Array`, `Int*Array`), copied when the guest's
  pointer isn't aligned for it, in `tex(Sub)Image2D/3D` and `readPixels`. WebGL
  rejected them as bytes ("type FLOAT but ArrayBufferView not Float32Array"), so
  float textures (Godot's `FORMAT_RF`, half floats) sampled zeros in browsers.
  Reported from Nowhere in Particular.
- gasm:gl model (both runners): binding a texture to a target other than its
  first one is `INVALID_OPERATION`, as in GLES and WebGL (before, only WebGL
  reported it, so Chrome's hashes differed).
- gasm:gl null GL (headless, natively and in Node): reports every WebGL 2
  minimum limit. `GL_MAX_VERTEX_OUTPUT_COMPONENTS` and
  `GL_MAX_FRAGMENT_INPUT_COMPONENTS` were 0, so Godot rejected every shader
  with a `varying` in headless runs ("Too many varyings"); the uniform-block,
  uniform-component, texel-offset, LOD-bias and element-index limits were 0
  too, and `0x8C8A` answered 4 (it is
  `MAX_TRANSFORM_FEEDBACK_INTERLEAVED_COMPONENTS`, 64; `SEPARATE_ATTRIBS` is
  `0x8C8B`). `gen-abi.mjs --check` now compares the native and JS tables.
  Hashes of guests that query these limits change.

Games:
- Godot scene3d example: a custom spatial shader with a `varying`. The
  determinism suite also fails when a Godot example logs an error on either
  null GL.

## 0.8.0 (2026-10-04)

Games:
- Godot 4.7 (guests/godot): a gasm platform for Godot (MIT), so Godot games
  exported as a `.pck` run on every runner with the Compatibility renderer on
  gasm:gl: `gasm-run godot.wasm --asset game.pck=mygame.pck`, or the player
  (open or drop a `.pck`). GDScript, 2D and 3D, Godot Physics, audio (mixed per
  frame), keyboard, text, mouse, gamepads, `user://` on gasm:storage. Five example
  projects (hello2d, platformer, scene3d, ui, audio) are determinism cases and
  demos. `make godot` builds the engine (wasi-sdk, LTO, `wasm-opt -Oz`: 32 MB,
  8 MB gzipped) and exports the examples with the Godot editor
  (`scripts/fetch-godot.sh` pins the source, the editor and SCons). The release
  bundles have `godot.wasm`, the example packs and `run-godot`.
- C SDK: `gasm_key_name(code)` in `gasm.h` (the W3C name of a key code).

SDKs:
- Rust: OpenGL ES through glow. `gasm::gles` is the GLES 3.0 C API on gasm:gl
  (the same functions as the C SDK's `gasm_gl.c`), and `sdk/glow` is glow 0.17
  with its native backend on wasm32: with
  `[patch.crates-io] glow = { git = "https://github.com/emdzej/gasm" }`,
  `glow::Context::from_loader_function_cstr(gasm::gles::get_proc_address)`
  works, and so do crates built on glow, such as egui_glow (`guests/eguidemo`:
  egui's demo, unchanged). Examples and determinism cases: `glowtest`, `eguidemo`.
- Rust: cooperative threads. `gasm::thread` (`spawn`, `Builder::stack_size`,
  `JoinHandle::join`/`is_finished`, `yield_now`, `sleep`, `wait_frame`) and
  `gasm::sync` (`Mutex`, `Condvar` with timeouts, `Semaphore`) on the same
  deterministic scheduler as the C SDK, with `gasm::threaded_main_loop!` (an
  Asyncify build, as for `main_loop!`). Closures needn't be `Send`. `gasm-sdk`
  now has a build script: on wasm32 it links a 360-byte helper that reads and
  sets the wasm stack pointer (stable Rust can't). Test: `guests/rthreadtest`.
- Rust: a game no longer has to be `Send` on wasm32 (guests are
  single-threaded), so it can hold `Rc`, egui state and the like.

Runners:
- Native `gasm:gl`: gasm-run draws OpenGL ES games with ANGLE (Metal on macOS,
  Direct3D 11 on Windows, Vulkan on Linux, SwiftShader without a GPU or with
  `--gl-software`), in a WebGL compatibility context: the validation Chrome
  uses for WebGL 2. Calls pass the same model as in the browser first, so GL
  errors and hashes don't change. ANGLE is loaded at run time from next to
  gasm-run (`--gl-lib DIR`, `$GASM_ANGLE_DIR`); the release bundles ship it
  (from Electron 43.7.7, licenses in `ANGLE-NOTICES.txt`), and
  `scripts/fetch-angle.sh` fetches it for builds from the repository.
- `GASM_ANGLE_BACKEND` (metal, opengl, vulkan, d3d11) picks ANGLE's backend; on a
  macOS virtual machine's paravirtual GPU (no Metal argument buffers) gasm-run
  uses ANGLE's OpenGL backend by itself.
- Headless `--screenshot` renders `gasm:gl` games with ANGLE offscreen.
  `--window-screenshot <frames>:<out.png>` writes a frame as the window shows
  it and quits (gasm:gl games; for tests).
- Linux: gasm:gl games open X11 windows (XWayland on Wayland desktops).
- `gasm-host` library: `Session::start` takes the GL backend
  (`Option<angle::Angle>`; `Session::open_gl` makes one), `Session` has
  `gl_lib` and `gl_software`.
- The release bundles include `gltest.wasm` (`run-gltest`).

## 0.7.0 (2026-10-03)

ABI (additive):
- Stack switching: an optional export `gasm_run() -> i32` and the import
  `gasm.yield_frame()`. Runners that can suspend a wasm stack (natively with
  wasmtime's async calls; JSPI in Chromium and Node 24+) run such a guest's
  whole loop in one call and resume it every frame; the frames, input and
  hashes are those of `gasm_frame`. Runners without it keep calling
  `gasm_frame`.
- `gasm:gl`: OpenGL ES 3.0 with WebGL 2's rules (224 functions), an optional
  module next to `gasm:gfx` (a game imports one of them). The browser runner
  forwards it to WebGL 2; headless runs (native and Node) use a null GL that
  tracks names, bindings and the pixel store, reports the same GL errors and
  hashes every buffer, texture and uniform upload (ABI.md, `gasm:gl`).
  The native window refuses `gasm:gl` games until ANGLE lands (roadmap).

SDKs:
- Cooperative threads for games with their own loop (C SDK, `gasm_thread.h`):
  threads, mutexes, conditions, semaphores, thread-local keys, deterministic
  scheduling on the guest's one wasm thread (design/threads.md). Build with
  `gasm_add_game(<target> LOOP THREADS ...)` (gasm_loop.c with
  `-DGASM_LOOP_THREADS`); Asyncify builds only.
- POSIX threads on the same scheduler (`sdk/c/src/gasm_pthread.c`, added by
  `LOOP THREADS`): pthread code builds unchanged against wasi-libc's headers
  (threads, mutexes, conditions, rwlocks, once, keys, semaphores, spinlocks,
  `nanosleep`).
- SDL 3: threads work (`SDL_CreateThread`, `SDL_AddTimer`, mutexes,
  conditions, semaphores, read/write locks, TLS) on those cooperative threads,
  in classic `main()` apps linked with the threaded loop helper
  (`gasm_sdl3_app(<target> LOOP THREADS)`, `lib/gasm_loop_threads.o`). The SDL
  CMake helper now also writes `<target>-run.wasm` for `LOOP` apps.
- C SDK: drop-in `<GLES3/gl3.h>` / `<GLES2/gl2.h>` and `sdk/c/src/gasm_gl.c`
  (CMake: `${GASM_GL_SOURCE}`), generated from the Khronos registry: the whole
  GLES 3.0 API on `gasm:gl`, including string arrays, `glGetString` caching,
  exact upload lengths from the pixel store and `glMapBufferRange` emulated in
  guest memory. `guests/gltest` is the example and a determinism case.
- The loop helpers (`gasm_loop.h`, `gasm::main_loop!`) export `gasm_run` too.
  Own-loop games now build twice from one link: `game.wasm` with Asyncify
  (every runner) and `game-run.wasm` without (stack switching only): ScummVM
  10.6 MB instead of 16.1 MB, SDL 3 classic 0.81 MB instead of 1.15 MB. CMake's
  `gasm_add_game(... LOOP ...)` writes both.

Runners:
- Native: guests that export `gasm_run` run that way (`--no-stack-switching`
  forces `gasm_frame`); a run build is refused with a message when switching is
  off. `Game::with_host` reaches the host between frames for every guest
  (`host()`/`host_mut()` don't work while a `gasm_run` guest is suspended);
  `Host` is `Send` (`AudioOut: Send`; `AudioSink::open` returns the cpal
  stream separately). Loading ScummVM's run build peaks at 506 MB RSS instead
  of 904 MB for the Asyncify build.
- `@emdzej/gasm-host`: `GasmHost.frameAsync()` / `runFramesAsync()` (required
  for gasm_run guests, `host.switching`), `STACK_SWITCHING`, the
  `stackSwitching` option; Worker mode and `gasm-headless`
  (`--no-stack-switching`) use them. The player loads the run builds where the
  browser has JSPI (`?asyncify` forces the Asyncify build).
- Player: `gasm:gl` games get a WebGL 2 canvas at display size (main thread;
  Worker mode is a roadmap item).
- Native release bundles ship ScummVM's run build (`games/scummvm-run.wasm`).
- CI runs on Node 24.

## 0.6.0 (2026-10-02)

ABI (additive):
- `gasm.has(name)`: does the runner provide an import module or function.
- `gasm.set_title(title)`: name the window or browser tab (`<title> — gasm`;
  control and bidi characters removed, at most 256 bytes; headless runs log
  it). SDKs: `gasm::set_title`, `gasm_set_title_str`, no-ops on older runners.
  Used by DOOM, ScummVM and SDL 3 (`SDL_SetWindowTitle`).
- Custom section `gasm.title`: a game's built-in name, the default window
  title (and readable by launchers without running the game). SDKs:
  `gasm::title!("Sumo")`, `GASM_TITLE("Sumo")`. The demo games have one.
- `gasm.video_set_aspect(num, den)`: show frames at a display aspect instead of
  square pixels; the pointer's frame position follows. SDKs:
  `gasm::video_set_aspect`, `gasm_video_aspect` (return false/0 on older
  runners). DOOM now presents its 320×200 at 4:3 (a quarter of the bytes per
  frame) and ScummVM 320×200/640×400 games at 4:3, instead of scaling
  themselves; both still scale on older runners. Their video hashes changed.
- `gasm.asset_size64`, `gasm.asset_read_at64`: assets of any size (the 2 GiB limit
  is gone); `asset_size` reports assets of 2 GiB and more as `-2`.
- `gasm:gfx.destroy(handle)`: release GPU objects (handles are never reused).
- `gasm:storage.set` returns `GASM_STORAGE_ERR_KEY`/`_SIZE`/`_QUOTA`/`_IO`
  instead of `-1` for every failure.
- Constants for the `pointer`/`gamepad` field offsets (`GASM_POINTER_OFF_*`,
  `GASM_GAMEPAD_OFF_*`) and `GASM_KEY_EVENT_BYTES`.

Stricter (both runners, identically; previously accepted or a crash):
- gfx: wrong handle kinds and destroyed handles, buffer ranges and usages
  (`VERTEX`/`INDEX`), vertex buffer slots (0–7) and bind group indices (0–3),
  index formats other than 0/1, set/draw calls outside a frame, draws without a
  pipeline or reading past their vertex/index buffers, bind groups that don't
  match the pipeline, invalid pipeline enums. Natively a vertex/index buffer
  offset past the end used to crash the runner.
- net: handles `open` never returned trap; a closed handle reports `CLOSED`.
  At most 16 connections, bounded send/receive queues, connect timeouts.
- String arguments must be UTF-8.

Behaviour:
- Headless virtual time is monotonic when the guest changes its frame rate, and
  fixed within a frame on every runner. WASI clocks are virtual and `random_get`
  is a fixed sequence in headless runs.
- Both runners implement the same WASI subset (`wasmtime-wasi` is gone):
  `fd_prestat_get` answers `EBADF`, unknown functions `ENOSYS`; guest stdout goes
  to the log, never to the runner's stdout (the hash lines).
- Native: a precompiled `.cwasm` needs `--allow-precompiled`; a guest call that
  runs longer than `--call-timeout` (default 30 s) traps; folder assets are opened
  lazily; storage writes are synced and their temp files can't collide with keys;
  audio uses a lock-free ring and any device sample format; the mouse is released
  when the window loses focus.
- Upscaling filters for 2D frames: `sharp` (the new default: exactly nearest
  neighbour at whole factors, even pixels at other factors), `nearest`, `xbr`
  (edge-directed, for pixel art), `fsr` (AMD FSR 1: EASU upscaling + RCAS
  sharpening, for rendered or dithered content), `crt` (scanlines and an
  aperture grille), and integer scaling. Native:
  `--filter`, `--integer-scale`, `--screenshot-filtered` (saves what the window
  shows). Browser: `@emdzej/gasm-host/present` (`GlPresenter`, WebGL 2), in the
  player as `?filter=`/`?integer` and header controls. Both runners render the
  same pixels (`scripts/present-test.mjs`, with golden images of the test
  pattern in `tests/golden/present/`). Frames larger than the output are
  now shrunk with linear filtering. Display only: hashes don't change. With
  integer scaling the pointer's frame position follows the smaller letterbox
  (`framePosition`/`frame_position` take the flag; `letterbox` is exported).
- `gasm-relay` is its own crate (`runners/native/relay`): connection and queue
  limits, handshake timeouts, LEAVE ordered with JOIN.
- `gasm-host` (crate): runners in the library (`headless::run`, `window::run`),
  feature `window` (default) for winit/cpal/gilrs, `audio::AudioOut` trait.
- `@emdzej/gasm-host`: split into `lib/` modules; `GasmHost.runFrames`,
  `shutdown`, `dead`; storage `set` throws `StorageError`; GfxModel validates and
  numbers handles for every backend; `GasmWorker.start` takes a compiled
  `WebAssembly.Module`; `headless.mjs` has `--storage-dir`/`--storage-id` and
  rejects unknown options.
- Rust SDK: `gasm::has`, `asset_size`, 64-bit `asset_read_at`, `gfx::destroy`,
  `storage::try_set`; `main_loop!(run, on_exit)`; ordinary games no longer carry
  the main-loop export and Asyncify imports.
- C SDK: `gasm_vfile.h` (`FILE*` over assets and storage), used by DOOM and SDL 3.
- ScummVM reads assets through a 16 KB read-ahead buffer.
- Tests: golden hashes for the determinism suite on every CI platform
  (`tests/golden/determinism.txt`); releases run CI and rebuild the GPL games
  from their source archives before publishing. Every download is checksum-pinned.

## 0.5.0 (2026-10-01)

- Raw input: keyboard (`key_state`, `key_events`, `GASM_KEY_*`), pointer,
  gamepads and joysticks (`gamepad`, `gamepad_name`), `input_mode`; hold Escape
  to quit; storage listing (`storage.count`, `storage.key`).

## 0.4.0 (2026-09-30)

- `gasm:gfx`: textures, samplers, explicit bind group layouts, dynamic offsets,
  viewport and scissor; `text_input`; gfx games in Worker mode.
- DOOM (doomgeneric) with OPL music and saves; the "Built for gasm" badge.

## 0.3.0 (2026-09-30)

- File-backed assets, asset folders (case-insensitive names), `asset_count` and
  `asset_name`; Worker mode with OPFS and File assets; keyboard layouts.

## 0.2.0 (2026-09-30)

- Packages: `gasm-sdk`, `gasm-host` (crates.io), `@emdzej/gasm-host` (npm), C
  SDK; machine-readable ABI (`spec/abi.json`); TLS (`wss://`, `gasm-relay
  --tls-cert`).

## 0.1.0 (2026-09-30)

- The core ABI (video, audio, pads, assets, params), `gasm:gfx`, `gasm:net`,
  `gasm:storage`, `asset_read_at`, `gasm_exit`; native, browser and Node runners.
