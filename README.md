# Airwaves

A free, native macOS network toolkit with four tools: a Wi-Fi analyzer for 2.4, 5 and 6 GHz networks, a LAN scanner, an internet connectivity check and a speed test.

## Features

**Wi-Fi Analyzer**
- Band filter: All, 2.4, 5 or 6 GHz, plus search
- Sortable table with customizable columns: SSID, band, channel, width, signal, noise, security and more
- Signal history per network, with a signal-over-time chart
- Channel graphs showing each network's channel width
- Network details and CSV export
- Auto-refresh every 10 s, with pause

**LAN Scan**
- Finds devices on your local subnet with IP, MAC, hostname and latency
- Names devices without a hostname by their maker, from a bundled copy of the IEEE OUI registry (refresh with `scripts/update-oui.py`)
- Search, sort and copy IP or MAC addresses

**Internet Check**
- Tests your router, DNS and internet reach, then explains where a problem is

**Speed Test**
- Measures download, upload and responsiveness with Apple's built-in `networkQuality` tool and Apple's servers
- Keeps a history of past results

Everywhere:
- No third-party dependencies
- No data leaves your Mac, apart from the Internet Check and Speed Test traffic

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
5. Allow Local Network access when macOS asks. LAN Scan needs it to find devices.

## Known limitations

- macOS hides access point hardware addresses (BSSIDs) from apps like this one. Access points with identical names and channels appear as separate rows labelled #2, #3.
- Some Macs report noise only for the connected channel. Missing values show —.
- 40 MHz networks on 2.4 GHz are drawn assuming the common secondary-channel direction.
- Wi-Fi networks show no maker name, because macOS hides access-point BSSIDs.
- LAN Scan covers at most 4,094 addresses (a /20). Larger subnets scan the /20 around this Mac.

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

Debug builds are ad-hoc signed, so macOS asks for Location access again after each rebuild. To avoid that, sign Debug builds with your own Apple ID team: see `Config/Debug.xcconfig`.

## Releasing

Push a `v*` tag (for example `v1.0.0`). The workflow builds a universal app and attaches the `.zip` and `.dmg` to a GitHub release.

## License

GPL 3.0, see [LICENSE](LICENSE). Copyright (c) 2026 Sev Nazarian ([@SudoSev](https://github.com/SudoSev)).
