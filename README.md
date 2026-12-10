# Airwaves

A free, native macOS Wi-Fi scanner. Finds 2.4, 5 and 6 GHz networks and shows them as a sortable list and a channel graph.

## Features

- Band filter: All, 2.4, 5 or 6 GHz
- Sortable table: SSID, band, channel, width, signal, noise, security
- Channel graph showing each network's channel width
- Auto-refresh every 10 s, with pause
- No third-party dependencies
- No data leaves your Mac

## Screenshots

<!-- screenshots coming soon -->

Screenshots are coming soon.

## Requirements

- macOS 14 Sonoma or later
- Apple silicon or Intel

## Install

Download the `.dmg` or `.zip` from the [Releases page](../../releases), then drag Airwaves to Applications.

## First launch

Builds are not notarized, so macOS Gatekeeper blocks them at first. Use one option:

1. **Option A:** Control-click (right-click) `Airwaves.app`, choose **Open**, then click **Open**. On macOS 15 or later, if no Open button appears, go to System Settings → Privacy & Security and click **Open Anyway**.
2. **Option B (Terminal):** run `xattr -cr /Applications/Airwaves.app`, then open the app normally.
3. Allow Location Services when prompted. macOS hides Wi-Fi network names (SSIDs) from apps without Location permission. Airwaves never stores or sends your location.
4. To enable it later: System Settings → Privacy & Security → Location Services → Airwaves.

## Known limitations

- macOS hides access point hardware addresses (BSSIDs) from apps like this one. Access points with identical names and channels appear as separate rows labelled #2, #3.
- Noise is only reported for the channel you are connected to. Other rows show —.
- 40 MHz networks on 2.4 GHz are drawn assuming the common secondary-channel direction.

## Build from source

Requires Xcode 16 or later.

```sh
git clone <repository-url>
cd <repository-folder>
open Airwaves.xcodeproj   # then run
```

Or from the command line:

```sh
xcodebuild -project Airwaves.xcodeproj -scheme Airwaves -configuration Release build
xcodebuild test -project Airwaves.xcodeproj -scheme Airwaves
```

## Releasing

Push a `v*` tag (for example `v1.0.0`). The workflow builds a universal app and attaches the `.zip` and `.dmg` to a GitHub release.

## License

MIT, see [LICENSE](LICENSE).
