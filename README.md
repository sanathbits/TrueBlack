# TrueBlack

A tiny macOS menu bar app that turns near-black into **pure black** across your whole screen, with an optional black wallpaper. Great for OLED / mini-LED displays and dark-mode purists.

## Features

- **Near-black → pure black**, system-wide (every app, video and window).
- **Aggressiveness slider**: from off up to crushing everything below 35% brightness.
- **Keep text bright** (on by default): lifts greys and whites so text stays crisp instead of looking dull at high aggressiveness.
- **Black wallpaper** toggle that remembers and restores your original wallpaper.
- **Menu bar master switch** to pause/resume everything without losing your settings.
- No Screen Recording permission, no per-frame processing, no lag.

## How it works

TrueBlack rewrites each display's gamma (transfer) table — the same mechanism tools like f.lux use — so the change happens in the display pipeline itself. Your display's calibrated ColorSync profile is preserved: the curve is composed on top of it, and everything is restored when you pause or quit.

## Install

1. Download `TrueBlack.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move `TrueBlack.app` to `/Applications`.
3. The app is ad-hoc signed, not notarized, so the first launch is blocked by Gatekeeper. Either right-click → **Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/TrueBlack.app
   ```

Requires macOS 13 or later. The release build is for Apple Silicon; Intel Macs can build from source.

To start it at login: System Settings → General → Login Items → add TrueBlack.

## Build from source

Needs Swift 5.9+ (Xcode or the Command Line Tools).

```bash
./build.sh            # builds build/TrueBlack.app
./build.sh --install  # also copies it to /Applications
```

## Limitations

- The gamma curve works per colour channel, not on overall brightness, so a very dark saturated colour (e.g. dark blue) is also pushed toward black.
- macOS wallpapers are per Space. TrueBlack applies black to each Space as you visit it, and restores the same saved wallpaper on every Space.
- Animated/aerial wallpapers may come back as a still image after restoring.
- Night Shift and other colour tools can fight over the gamma table; TrueBlack re-applies its curve every 2 seconds.

## License

MIT
