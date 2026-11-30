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
- **Dim background windows (optional, off by default).** Everything except the window you're using fades toward black — on OLED, background windows at 100% darkness use almost no power. Clicks and taps still go straight through to them.
- **Per-display control.** With an external monitor connected, choose which screens TrueBlack touches. The built-in OLED screen is on by default; external monitors start off.
- **Battery-aware.** Run only on battery, and switch to a stronger *boost strength* you choose when the battery is low (you pick the level, e.g. 20%) or when Low Power Mode is on.
- **Per-app rules.** Full strength in WhatsApp, Slack, Terminal and code editors; off in Photos, Lightroom, QuickTime and other apps where shadow detail matters. Switches automatically as you change apps, with a quick fade. Sensible defaults included and fully editable.
- **Live power meter.** See how many watts your whole Mac is drawing, right in the menu bar panel.
- **Built-in battery savings test.** Measures your Mac's real power draw with TrueBlack off vs on, a minute at a time, and tells you how much battery time you gain — proof instead of guesses.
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

TrueBlack moves the large, dark-grey areas of your screen into the first row, and *Dim background windows* moves everything except your active window there too. How much battery you gain depends on what you have on screen, your brightness setting and your TrueBlack settings — darker apps, dark mode and a black wallpaper give it the most to work with.

**Measure it on your own Mac:** click **Measure savings** in the menu. TrueBlack switches itself off and on for about a minute at a time (5 minutes in total) and compares the Mac's real power draw, as reported by macOS's battery controller. Keep the same windows on screen while it runs.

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
- **Power line** — your Mac's current power draw (averaged over the last minute), battery level and power source.
- **Make near-black pure black** — the core feature. Drag **Default strength** until dark backgrounds turn fully black but nothing you care about disappears. The grey strip under the slider shows the effect live, and the line below it says what's applied right now.
- **Rule for the current app** — pick Default, Off or a fixed strength for whichever app is in front.
- **Dim background windows** — with a **Darkness** slider.
- **Black wallpaper** — swaps your desktop to pure black.
- **Displays** (shown when more than one screen is connected) — switch TrueBlack on or off per screen.
- **Measure savings** — runs the 5-minute battery test.
- **Settings…** — displays, battery rules, the full per-app list and the savings test.

**Battery settings** (Settings → Battery)

- **Only run on battery power** — TrueBlack steps aside while you're plugged in.
- **Boost when battery is low** — below the battery level you choose (default 30%).
- **Boost in Low Power Mode.**
- **Boost strength** — how strong TrueBlack gets while a boost applies (default 75%).

A boost only ever makes things stronger — if your normal or per-app strength is already higher, that's kept — and it never overrides an app you've set to **Off**.

**Tips for the best OLED battery life**

- Turn on macOS Dark Mode (System Settings → Appearance).
- Turn on **Black wallpaper**.
- Use dark themes in your editor, terminal and browser — TrueBlack turns their dark greys into true black.
- Turn on **Dim background windows** at a high darkness — it often saves more than anything else, because most of the screen isn't the window you're working in.
- Most apps look right at 75–100% strength. For apps where dark detail matters, add a per-app rule set to **Off** instead of lowering the strength everywhere.

## FAQ

**Does TrueBlack work on MacBook Air, iMac or external monitors?**
Yes, it works on any Mac display. The battery benefit comes from OLED screens; on LCDs it's purely a look (deeper blacks, more contrast). External monitors are off by default — switch them on under **Displays** in the menu or Settings. Black point, wallpaper and dimming then only change the screens you've switched on.

**Does it need any permissions?**
No. It doesn't record or read your screen. Per-app rules use the name of the active app; background dimming uses window positions only, never window contents or titles.

**Will it change my screenshots or screen recordings?**
The black point doesn't: it's applied in the display's output, after screenshots are taken. Background dimming does show in screenshots, because it's a real (click-through) window.

**Can it switch off for YouTube or Netflix in the browser?**
Not per tab — a browser counts as one app, and TrueBlack doesn't read tab contents. Add a rule for your browser, or pause TrueBlack from the menu while you watch.

**How accurate is the power meter?**
It reads the whole-system power figure that macOS's battery controller reports. macOS updates it about once a minute, so the meter and the savings test work in one-minute averages. Background activity (downloads, indexing, video calls) affects the numbers, so run the test with a steady workload.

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

**Background dimming** places a click-through black window on each display you've switched on. On the display with your active window it sits directly behind that window (and behind any extra windows the app stacks on it, like Chrome's toolbar); on other displays it sits in front of everything.

**The power meter** reads `PowerTelemetryData` from the `AppleSmartBattery` IOKit service. Its running totals (`AccumulatedSystemLoad` / `SystemLoadAccumulatorCount`) give an exact average for each ~60-second update.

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
- Per-app rules can't tell browser tabs apart.
- Background dimming covers normal windows only; floating panels, the menu bar and the Dock stay above it.
- The savings test needs a Mac that reports system power through its battery controller (Apple Silicon laptops do).

## Contributing

Issues and pull requests are welcome — especially battery measurements on OLED MacBook Pro models, and ideas for smarter curves.

## License

[MIT](LICENSE) — free to use, change and share.
