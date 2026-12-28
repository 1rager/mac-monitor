# Mac Monitor

**English** · [Português](README.pt-BR.md)

A native resource monitor for macOS. See CPU, memory, GPU, network, disk, battery and temperature in the menu bar, on the desktop and in Apple widgets, and choose exactly what appears and how it looks.

![Blocks on the desktop](images/blocks.png)

- **Menu bar:** live numbers and charts, in the order you want.
- **Desktop blocks:** live panels that sit on the wallpaper, aligned to the same grid as Apple's widgets.
- **Apple widgets:** two widgets for the desktop and Notification Center, with up to 24 hours of history.
- **Click to investigate:** a click opens Activity Monitor on the matching tab.
- **Yours:** line, bar, ring or number; colors; 10 themes; transparency; four block sizes or any size you drag.
- **Light:** it reads only what is on screen. With six blocks and three menu bar items, it used about 0.05% of the total CPU and 25 MB of memory on an M3 Pro.
- **Private:** it has no network code. Nothing leaves your Mac.
- **Six languages:** English, Portuguese (Brazil), Spanish, French, German and Italian.

## Requirements

- A Mac with Apple silicon (M1 or later), laptop or desktop
- macOS 26 or later
- [Xcode](https://apps.apple.com/app/xcode/id497799835), free on the App Store. The Command Line Tools alone are not enough.
- Optional: a free Apple Development certificate, needed only for the Apple widgets

There is no ready-made download: you build the app on your own Mac with one command.

## Install

1. **Install Xcode** and open it once, to accept the license and finish its setup.

2. **Create the free certificate** (skip this if you do not want the Apple widgets):
   1. In Xcode, open **Settings > Accounts** (the name can vary a little between versions) and add your Apple Account. A paid developer account is not needed.
   2. Select your team and choose **Manage Certificates…**
   3. Click **+** and choose **Apple Development**.

3. **Download and install.** In Terminal:

   ```bash
   git clone https://github.com/1rager/mac-monitor.git
   cd mac-monitor
   scripts/install.sh
   ```

   The script tests, builds, signs and copies the app to `/Applications`, then opens it. It never asks for an administrator password. If something fails, it says why and leaves the installed version as it was.

   macOS may ask to use your certificate's key: enter your Mac password and choose **Always Allow**.

If you have more than one certificate, choose one with `MACMONITOR_IDENTITY="<name>" scripts/install.sh`.

**Update:** run `git pull` and then `scripts/install.sh` again. Your settings stay, and there is always a single copy of the app.

## Use

Mac Monitor lives in the menu bar and shows a Dock icon only while its settings are open.

| To… | Do this |
|---|---|
| Open Activity Monitor | Click an item in the menu bar, a block or a widget |
| Open the settings | Right-click the menu bar item or a block, or open the app again |
| Hide or show the blocks | Right-click, then **Hide from Desktop** / **Show on Desktop** |
| Move and resize blocks | Right-click, then **Edit Desktop** |
| Start with the Mac | Settings > **General** > **Open at login** |

### Menu bar

In Settings > **Menu bar**, use **Add** to include a metric and drag the cards to change the order. Select a card to change its chart, label, value and color.

![Menu bar settings](images/tray.png)

### Desktop blocks

In Settings > **Desktop**, choose a block from the list to see it at real size and change it. **Edit Desktop** lets you drag and resize the blocks on the desktop itself. Each display keeps its own layout.

![A block's options](images/desktop.png)

**All blocks**, at the top of the list, has the theme, the transparency and the display.

![Themes and transparency](images/themes.png)

### Apple widgets

1. Right-click the desktop and choose **Edit Widgets…**
2. Search for **Mac Monitor** and drag a widget to the desktop.
3. Right-click the widget and choose **Edit "Mac Monitor"** to pick the metrics, the chart, the period and the color.

macOS decides when widgets refresh, usually every 15 to 60 minutes. The ↻ button on the widget updates it right away. For live numbers, use the blocks. The app must be open for widgets to get new readings.

### Metrics

| Group | Metrics |
|---|---|
| CPU | total, per core, performance cores, efficiency cores |
| Memory | used, pressure, swap, breakdown |
| GPU | usage, memory |
| Network | download, upload, both |
| Disk | read, write, free space |
| Battery | charge, power draw, health, time remaining |
| Temperature | chip average, chip hottest, battery, SSD |

Metrics for parts your Mac does not have, such as a battery on a Mac mini, are not offered.

## Good to know

- **Tested on one Mac:** a MacBook Pro with M3 Pro and macOS 27. Other Apple silicon Macs should work, but were not tested.
- **Temperature uses an interface Apple does not document.** Sensor names change between chips, so on some Macs it can be partial or show `--`, and a macOS update can break it. Nothing else depends on it.
- **M5 Pro and M5 Max:** their two kinds of cores may be shown together as "performance cores".
- **Not notarized.** You build and sign the app yourself. A copy sent to another Mac may be blocked there.
- **The app is not sandboxed,** because it reads system counters. The widgets are.

## Privacy and data

Mac Monitor has no network code, no accounts and no analytics. It writes only to your Mac:

| What | Where |
|---|---|
| Settings | `~/Library/Application Support/MacMonitor/` |
| Window position and last page | `~/Library/Preferences/local.macmonitor.plist` |
| Up to 24 hours of readings, only for metrics used by widgets | `~/Library/Group Containers/<your team>.local.macmonitor/` |

It also tells Activity Monitor which tab to open on, and runs Apple's `system_profiler` if you choose to show battery health.

**Before sharing an exported settings file,** know that it includes the names and identifiers of the displays you have used.

If a settings file is damaged, or comes from a newer version, the app keeps a copy of the original next to it before saving.

## Uninstall

Turn off **Open at login** in Settings > General and remove the widgets from the desktop. Then:

```bash
scripts/uninstall.sh        # removes the app and keeps your settings
scripts/uninstall.sh --all  # also removes the settings and readings
```

macOS manages one last folder, `~/Library/Containers/local.macmonitor.widgets`. You can delete it in Finder.

## Problems

| Problem | What to do |
|---|---|
| "Xcode is not ready" | Open Xcode once. If you have only the Command Line Tools selected, run `sudo xcode-select -s /Applications/Xcode.app` |
| The menu bar item does not appear | The menu bar may be full, and macOS hides what does not fit. Open the app again to reach the settings and remove some items |
| Mac Monitor is not in the widget gallery | Check that the installer did not say "without the Apple widgets". If it did, create the certificate and install again. If not, log out and back in |
| A widget shows old numbers | Check that the app is open, then click ↻ on the widget |

Found a bug or have an idea? [Open an issue](https://github.com/1rager/mac-monitor/issues) and include your Mac model and macOS version. For a security problem, see [SECURITY.md](SECURITY.md).

## License

Copyright © 2026 **OMNIZE**.

The source code is available, but this is not open source software. Under the [PolyForm Strict License 1.0.0](LICENSE.md) and the [additional permissions](ADDITIONAL-PERMISSIONS.md):

- **You may** use Mac Monitor for free, at home or at work, and read, build and install it.
- **You may not** modify it, redistribute it or sell it.

Because of this, code contributions are not accepted. Reports and ideas are very welcome.

Mac, macOS, Xcode and Activity Monitor are trademarks of Apple Inc. This project is not affiliated with Apple.

---

Powered by **OMNIZE**
