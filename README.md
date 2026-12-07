# ShenWal — iOS starter

Premium neon `.tendies` wallpaper manager concept.

## Current MVP foundation
- SwiftUI interface with blue/violet neon styling
- System-language selection with Russian, English, German, Spanish and Simplified Chinese localizations
- `.tendies` file import through the Files picker
- Local list of imported files and basic file validation
- Preview placeholder and diagnostics/settings screens

## Important limitation
This starter does **not** implement PosterBoard installation, Escape, Airlift, private APIs, or sandbox bypasses. The successful KAMUI log proves that KAMUI's own Escape path worked on that device; it does not provide reusable code or authorization for another app. ShenWal's installation adapter must be implemented only against a documented, authorized interface or a separately verified integration method.

## Open/build
Create a new iOS App project in Xcode (SwiftUI, iOS 17+) named `ShenWal`, then add the files in `ShenWal/` to the app target. A Mac or hosted macOS build service is required to produce a signed IPA.
