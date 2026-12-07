# Android API 37 — next Remote client update
This branch uses the Android 4.0.1 TCP release source, not the WebSocket development branch. It does not publish anything or choose the next store version/code.

- Requires Godot 4.7.2 stable, JDK 17, SDK Platform 37.0, and Build Tools 37.0.0.
- From the repository root, run `python3 godot4/scripts/prepare_android_api37.py /path/to/4.7.2.stable/android_source.zip` once in a clean checkout. The script writes the ignored Gradle template only. Import the project and export the **Android** preset with Godot. Check the resulting manifest for target/compile 37, min 24, and `android.permission.ACCESS_LOCAL_NETWORK`.
- Android uses manual IP/hostname and TCP. The Bonjour picker is iOS-only. Android 17 asks for Nearby devices when the user taps Connect with a valid address; denial must not start a socket connection.
- Before publishing: verify the Android 17 permission prompt, denial, re-enable, and a successful manual connection to a running Godot game. Test Android 16 or older for no new prompt. Use the normal signing/release process only after verification. The Play declaration for broad LAN access applies from 2027-08-25; document that direct IP/hostname connection is a core feature and recheck the current form before submission.
