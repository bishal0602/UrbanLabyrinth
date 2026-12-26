# Running Urban Labyrinth in a browser

The original Windows Desktop export remains available. The new **Web** preset
uses the Compatibility renderer on the Web (WebGL 2), leaving Forward+
untouched on desktop. The existing campus models are reused; no new visual
assets or external services are required. The Web preview deliberately excludes the original music tracks and disables the music-zone playback on Web, pending music reuse rights. Desktop behaviour is unchanged.

## Requirements

- Godot 4.2.x and its matching official export templates. The unused raw FBX and Blend source files are not imported, avoiding external import tool setup. Install the templates
  via **Editor > Manage Export Templates**.
- A desktop browser with WebGL 2, WebAssembly and SharedArrayBuffer (try a
  current Chromium browser or Firefox). Godot 4.2 has known limitations on
  Safari/macOS and iOS; mobile-browser support is not guaranteed.
- Python 3 for the optional local preview script.

## Export and preview locally

In the Godot editor, open `src/project.godot`, select **Project > Export**, and
export the **Web** preset to `exports/web/index.html` (relative to repo root).
Alternatively, from the root directory:

```sh
GODOT_BIN=godot ./scripts/export-web.sh
python3 scripts/serve-web.py
```

If the first headless import reports existing grass shader warnings, the script attempts a fresh export and validates its PCK index; alternatively open the project in Godot first, then set `SKIP_IMPORT=1`.

If needed, set `GODOT_BIN` to the executable's full path (for example the
Godot executable inside the macOS .app bundle).

Open **http://127.0.0.1:8060/** and click the game canvas to focus it. The server
adds the required cross-origin isolation headers and the WebAssembly MIME type.
Opening the HTML directly with a file browser does not work.

## Hosting

Host all generated files from `exports/web` together, not just `index.html`.
Do not commit the generated artifacts (the `exports/` directory is ignored).
Configure the static host to serve via HTTPS and send these response headers:

```text
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
```

The `.wasm` file should be served as `application/wasm`. The export uses
Godot 4.2 multi-threading, which needs the above headers and a secure context.
Use a dedicated origin for the game if a parent site uses third-party content
incompatible with cross-origin isolation.

This PR adds the build/export path, not a hosted production deployment.
See the [Godot 4.2 Web exporting docs](https://docs.godotengine.org/en/4.2/tutorials/export/exporting_for_web.html)
for platform limitations and troubleshooting.
