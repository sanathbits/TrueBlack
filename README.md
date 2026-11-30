<p align="center">
  <img src="assets/logo.png" width="160" alt="TrueBlack app icon: a half-lit circle with a green battery bolt">
</p>

<h1 align="center">TrueBlack</h1>

<p align="center">
  <strong>True black for OLED MacBook Pro — save battery by turning near-black pixels fully off.</strong><br>
  A free, open-source macOS menu bar app.
</p>

<p align="center">
  <a href="https://github.com/sanathbits/TrueBlack/releases/latest"><img src="https://img.shields.io/github/v/release/sanathbits/TrueBlack?label=download&color=30D158" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Swift-SwiftUI-F05138?logo=swift&logoColor=white" alt="Built with Swift and SwiftUI">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sanathbits/TrueBlack" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/sanathbits/TrueBlack/releases/latest/download/TrueBlack.zip"><strong>⬇ Download TrueBlack for macOS</strong></a>
</p>

---

## Why I made TrueBlack

I wanted more battery life from a **MacBook Pro with an OLED display**.

On an OLED screen every pixel makes its own light. A **pure black pixel is switched off** and uses almost no power. A *nearly* black pixel — the dark greys macOS and most apps use for "dark mode" backgrounds, sidebars, toolbars and code editors — is still switched on and still drawing power.

So even in dark mode, a large part of an OLED MacBook Pro's screen is lit up for no visible benefit: you can barely tell `#1C1C1E` from `#000000`, but the battery can.

There was no simple way on macOS to say "anything that's *almost* black should just *be* black". TrueBlack does exactly that, system-wide, from the menu bar, with a slider for how far it goes.

<p align="center">
  <img src="assets/before-after.png" alt="Before and after TrueBlack: dark grey tones become pure black while lighter tones and text stay bright">
</p>

## Features

- **Near-black → pure black, everywhere.** Works in every app, browser, video player and window — no per-app setup.
- **Aggressiveness slider.** Choose how dark a tone must be before it turns black, up to 14% brightness — where app backgrounds and panels live.
- **Apps stay usable.** Cards, chat bubbles, menus and hover states just above the black point stay visible as separate layers, and colours, images and text are left exactly as they were — no added contrast, no dulled text.
- **Black wallpaper toggle.** One click to a pure black desktop; your original wallpaper is remembered and restored.
- **Menu bar on/off switch.** Pause and resume instantly without losing your settings.
- **Light on resources.** No Screen Recording permission, no screen capture, no per-frame processing — so the app itself doesn't eat the battery it's trying to save.
- **Respects your display calibration.** Built on top of your display's colour profile; everything is restored when you pause or quit.

## How TrueBlack saves battery on an OLED MacBook Pro

| On screen | OLED pixel | Power use |
|---|---|---|
| Pure black `#000000` | Off | ~None |
| Dark-mode grey `#1C1C1E` | On (dim) | Some |
| White / bright content | On (bright) | Most |

TrueBlack moves the large, dark-grey areas of your screen into the first row. How much battery you gain depends on what you have on screen, your brightness setting and how aggressive you set the slider — darker apps, dark mode and a black wallpaper give it the most to work with.

> **Mini-LED MacBook Pro (Liquid Retina XDR)?** TrueBlack still works and can help a little, because local-dimming zones can dim further over pure black areas. The biggest gains are on OLED.

## Install

1. **[Download TrueBlack.zip](https://github.com/sanathbits/TrueBlack/releases/latest/download/TrueBlack.zip)** and unzip it.
2. Drag **TrueBlack.app** into your **Applications** folder.
3. Open it. Because the app is free and not notarized by Apple, macOS will block the first launch. Either **right-click → Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine /Applications/TrueBlack.app
   ```

4. Look for the half-filled circle in your menu bar.

**Start at login:** System Settings → General → Login Items → add TrueBlack.

**Requirements:** macOS 13 Ventura or later. The release download is for Apple Silicon Macs; Intel Macs can [build from source](#build-from-source).

## Using TrueBlack

Click the menu bar icon:

- **Main switch** (top right) — turns TrueBlack on or off.
- **Make near-black pure black** — the core feature. Drag **Aggressiveness** until dark backgrounds turn fully black but nothing you care about disappears. The grey strip under the slider shows the effect live.
- **Black wallpaper** — swaps your desktop to pure black.

**Tips for the best OLED battery life**

- Turn on macOS Dark Mode (System Settings → Appearance).
- Turn on **Black wallpaper**.
- Use dark themes in your editor, terminal and browser — TrueBlack turns their dark greys into true black.
- Most apps look right at 75–100% aggressiveness. If dark photos or videos lose too much shadow detail, lower it or pause TrueBlack while you watch.

## FAQ

**Does TrueBlack work on MacBook Air, iMac or external monitors?**
Yes, it works on any Mac display. The battery benefit comes from OLED screens; on LCDs it's purely a look (deeper blacks, more contrast).

**Does it need any permissions?**
No. It doesn't record or read your screen.

**Will it change my screenshots or screen recordings?**
No. The change happens in the display's output, after screenshots are taken, so captures look normal.

**Does it hurt colour accuracy?**
Only the darkest tones change: they are crushed to black, and the next band up is gently darkened. Everything above about 35% brightness — colours, skin tones, text — is untouched. Pause TrueBlack from the menu bar when doing colour-critical photo or video work.

**Is it compatible with Night Shift and True Tone?**
Yes. Those can occasionally reset the display's colour curve, so TrueBlack quietly re-applies its own every couple of seconds.

**How do I uninstall it?**
Quit it from the menu bar (your normal colours and wallpaper are restored), then delete `TrueBlack.app` from Applications.

## How it works

TrueBlack rewrites each display's gamma (transfer) table — the same macOS mechanism tools like f.lux use — so the change happens inside the display pipeline, with zero per-frame cost.

The curve, for a brightness level `x` and a black point `t` set by the slider (up to 14%):

- `x ≤ t` → `0` — the pixel switches off. Typical dark-mode backgrounds sit at 4–12%.
- `t < x < 2.5t` → a smooth ease back up to normal, so surfaces layered on the background (12–35%) stay distinguishable.
- `x ≥ 2.5t` → unchanged — colours, mid-tones and text look exactly as before.

An earlier version went up to 35% and boosted contrast to compensate; that turned whole apps into flat black with harsh text, so the range was narrowed to where the battery savings actually are.

It's composed on top of your display's own ColorSync calibration, and restored when you pause or quit.

## Build from source

Needs Swift 5.9 or later (Xcode or the Command Line Tools).

```bash
git clone https://github.com/sanathbits/TrueBlack.git
cd TrueBlack
./build.sh            # builds build/TrueBlack.app
./build.sh --install  # also copies it to /Applications
```

The logo, app icon and README images are generated by [`scripts/make-assets.swift`](scripts/make-assets.swift).

## Known limitations

- The curve works per colour channel, not on overall brightness, so very dark saturated colours (e.g. a deep navy) are also pushed toward black.
- macOS wallpapers are per Space. TrueBlack applies black to each Space as you visit it, and restores the same saved wallpaper on every Space.
- Animated / aerial wallpapers may come back as a still image after restoring.

## Contributing

Issues and pull requests are welcome — especially battery measurements on OLED MacBook Pro models, and ideas for smarter curves.

## License

[MIT](LICENSE) — free to use, change and share.
