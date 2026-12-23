[English](README.md) | [Español](README.es.md)

# CowDrums for iOS

Native **SwiftUI + AVAudioEngine + CoreMIDI** SoundFont (`.sf2`) drum machine, expressive bass, step sequencer, mixer, and master FX rack for iPhone and iPad.

## Download

- **Supported platforms:** iOS 16.0+ (iPhone & iPad)
- **Latest release:** [CowDrums-iOS Releases (`v1.0.5`)](https://github.com/OmgItsThecow/CowDrums-iOS/releases/latest)
- **Artifact:** Unsigned `.ipa` (`CowDrums-v<version>.ipa`)

Sideload the `.ipa` on iPhone or iPad using **AltStore**, **SideStore**, **Sideloadly**, or **TrollStore**.

## Features

- **103 built-in genre presets** covering Rock, Indie & Pop, Electronic, Rap & Hip-Hop, Reggae & Ska, Funk & R&B, Jazz & Blues, Latin, Odd Time, Post-Punk, Metal, and Afro & R&B
- **21 SoundFont drum kits** bundled in `GeneralUser_GS_Drums.sf2`
- **Configurable pad grids** (`4×3`, `3×4`, `6×2`, `2×6`, `3×3`, `4×2`, `2×4`, `3×2`, `2×3`, `2×2`, `4×1`, `1×4`, `2×1`, `1×2`, `1×1`) with bank paging and 1-tap cross-kit sound swapping
- **Expressive 3-octave bass** with hold-to-sustain, vertical touch velocity, smooth release, and beat-synced attack dynamics
- **16/32-step sequencer**, **Song Mode**, **Mixer**, and **Half-Rate Master FX Rack** (Drive, Resonant SVF Filter, BPM Ping-Pong Delay, Studio Reverb)
- **Native CoreMIDI** support for USB-C/Lightning & Bluetooth MIDI controllers, including automatic **M-VAVE** transport controls (Mackie, MMC, Real-Time, CC 115–119) and FX knob mapping
- **Silent low-RAM audio degradation** to keep playback glitch-free under memory pressure

## Tech Stack

- **UI:** SwiftUI (Swift 5.9)
- **Audio:** AVAudioEngine + bundled SoundFont 2 parser (`GeneralUser_GS_Drums.sf2`)
- **MIDI:** CoreMIDI
- **Project generation & CI:** XcodeGen (`project.yml`) + GitHub Actions (`.github/workflows/build-ios.yml`)

## Building from Source

Requires macOS with Xcode 16+, Swift 5.9, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
xcodegen generate

xcodebuild \
  -project CowDrums.xcodeproj \
  -scheme CowDrums \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build
```

The CI workflow packages `build/Build/Products/Release-iphoneos/CowDrums.app` into `dist/Payload/` and zips it as `CowDrums-v<version>.ipa`.

## Part of the Cow Music Suite

Explore all apps in the suite at [omgitsthecow.github.io](https://omgitsthecow.github.io).

## License

Bundled SoundFont (`GeneralUser_GS_Drums.sf2`) is subject to the license in [`CowDrums/Resources/GENERALUSER_GS_LICENSE.txt`](CowDrums/Resources/GENERALUSER_GS_LICENSE.txt).
