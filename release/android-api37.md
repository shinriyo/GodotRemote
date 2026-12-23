# Android API 37 — next Remote client update
This branch uses the Android 4.0.1 TCP release source, not the WebSocket development branch. It does not publish anything or choose the next store version/code.

- Requires Godot 4.8 stable (4.7.2 also supported), JDK 17, SDK Platform 37.0, and Build Tools 37.0.0.
- From the repository root, run `python3 godot4/scripts/prepare_android_api37.py /path/to/4.8.stable/android_source.zip` once in a clean checkout. The script supports the official 4.8 and 4.7.2 templates. Use the template matching the engine version. It writes the ignored Gradle template only. Import the project and export the **Android** preset with Godot. Check the resulting manifest for target/compile 37, min 24, and `android.permission.ACCESS_LOCAL_NETWORK`.
- Android uses manual IP/hostname and TCP. The Bonjour picker is iOS-only. Android 17 asks for Nearby devices when the user taps Connect with a valid address; denial must not start a socket connection.
- Before publishing: verify the Android 17 permission prompt, denial, re-enable, and a successful manual connection to a running Godot game. Test Android 16 or older for no new prompt. Use the normal signing/release process only after verification. The Play declaration for broad LAN access applies from 2027-08-25; document that direct IP/hostname connection is a core feature and recheck the current form before submission.

## Godot 4.8 migration validation (2026-12-24)

- Godot 4.8 stable (6b1d9928d): script compilation, TCP integration, mobile UI, discovery, localization, plugin lifecycle and native Bonjour passed. Godot 4.7.2 passed the same five headless regression suites.
- Android: unsigned 4.8 AAB built; bundletool validation confirmed package `org.godotremote.client4`, min SDK 24, compile/target SDK 37, local network permission and five translation resources. Generated build directories are excluded from exports.
- iOS: Xcode 27.3 unsigned device build succeeded with the official 4.8 template and local Swift package. The simulator archive in that template is x86_64; the new 4.8 build has not been tested on Duo Simulator or physical mobile devices.
- Android headless export emitted a Godot editor settings shutdown diagnostic after a successful build. Xcode emitted existing template warnings.
- The 4.0.3 store artifacts are from Godot 4.7.2. This migration has separate validation outputs and requires a future store build.
