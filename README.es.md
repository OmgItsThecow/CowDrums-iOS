[English](README.md) | [Español](README.es.md)

# CowDrums para iOS

Caja de ritmos SoundFont (`.sf2`), bajo expresivo, secuenciador por pasos, mezclador y rack de efectos máster nativos con **SwiftUI + AVAudioEngine + CoreMIDI** para iPhone y iPad.

## Descarga

- **Plataformas compatibles:** iOS 16.0+ (iPhone y iPad)
- **Última versión:** [Releases de CowDrums-iOS (`v1.0.5`)](https://github.com/OmgItsThecow/CowDrums-iOS/releases/latest)
- **Artefacto:** `.ipa` sin firmar (`CowDrums-v<version>.ipa`)

Instala el archivo `.ipa` en iPhone o iPad (sideload) usando **AltStore**, **SideStore**, **Sideloadly** o **TrollStore**.

## Características

- **103 presets de género integrados** que abarcan Rock, Indie y Pop, Electronic, Rap y Hip-Hop, Reggae y Ska, Funk y R&B, Jazz y Blues, Latin, Odd Time, Post-Punk, Metal y Afro y R&B
- **21 kits de batería SoundFont** incluidos en `GeneralUser_GS_Drums.sf2`
- **Cuadrículas de pads configurables** (`4×3`, `3×4`, `6×2`, `2×6`, `3×3`, `4×2`, `2×4`, `3×2`, `2×3`, `2×2`, `4×1`, `1×4`, `2×1`, `1×2`, `1×1`) con paginación de bancos e intercambio de sonidos entre kits con 1 toque
- **Bajo expresivo de 3 octavas** con sostener al mantener pulsado, velocidad táctil vertical, liberación suave y dinámica de ataque sincronizada con el pulso
- **Secuenciador de 16/32 pasos**, **Song Mode**, **Mezclador** y **Rack de FX Máster a mitad de tasa** (Drive, filtro resonante SVF, Delay Ping-Pong sincronizado al BPM y Studio Reverb)
- **Soporte nativo CoreMIDI** para controladores MIDI USB-C/Lightning y Bluetooth, incluyendo controles de transporte **M-VAVE** automáticos (Mackie, MMC, Real-Time, CC 115–119) y mapeo de perillas de FX
- **Degradación silenciosa de audio con poca RAM** para mantener la reproducción sin cortes bajo presión de memoria

## Stack Tecnológico

- **UI:** SwiftUI (Swift 5.9)
- **Audio:** AVAudioEngine + parser SoundFont 2 integrado (`GeneralUser_GS_Drums.sf2`)
- **MIDI:** CoreMIDI
- **Generación de proyecto y CI:** XcodeGen (`project.yml`) + GitHub Actions (`.github/workflows/build-ios.yml`)

## Compilar desde el Código Fuente

Requiere macOS con Xcode 16+, Swift 5.9 y [XcodeGen](https://github.com/yonaskolb/XcodeGen).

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

El flujo de CI empaqueta `build/Build/Products/Release-iphoneos/CowDrums.app` dentro de `dist/Payload/` y lo comprime como `CowDrums-v<version>.ipa`.

## Parte de la Cow Music Suite

Explora todas las aplicaciones de la suite en [omgitsthecow.github.io](https://omgitsthecow.github.io).

## Licencia

El SoundFont incluido (`GeneralUser_GS_Drums.sf2`) está sujeto a la licencia en [`CowDrums/Resources/GENERALUSER_GS_LICENSE.txt`](CowDrums/Resources/GENERALUSER_GS_LICENSE.txt).
