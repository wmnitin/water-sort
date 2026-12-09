# Building Lumina Vials for Android

Debug package for a phone such as a Samsung Galaxy S25 Ultra (arm64, Android 15/16). The export preset is `Android` in `export_presets.cfg`.

| Setting | Value |
| --- | --- |
| Package | `com.wmnitin.luminavials` |
| App name | Lumina Vials |
| Version | `0.1.1` (version code 2) |
| ABI | `arm64-v8a` only |
| Min / target SDK | 24 / 36 (Godot 4.7 defaults) |
| Orientation | Portrait (`display/window/handheld/orientation`) |
| Display | Immersive, edge-to-edge |
| Permission | `VIBRATE` only |
| Window / boot colour | Twilight `#05040D` (`Color(0.02, 0.016, 0.05)`) |

The APK is never committed. `*.apk`, `build-apk/`, and the generated `android/` Gradle project are gitignored. Keystores and their passwords stay on your machine, in Godot's editor settings, not in the project. The export skips `docs/` and `tools/` so screenshots and the headless test script are not packed into the app.

## Mac setup

1. Install **Godot 4.7 stable** (the same version as this project) and its **export templates**. Editor: *Editor → Manage Export Templates → Download*. The template version string must be `4.7.stable`.

2. Install **JDK 17** (Godot 4.7's Android Gradle build rejects newer JDKs as the configured version). Homebrew: `brew install openjdk@17`.

3. Install the Android command-line tools (Android Studio's SDK manager is fine too) and these packages:

   - `platform-tools`
   - `platforms;android-36`
   - `build-tools;36.1.0`
   - `ndk;29.0.14206865` (the NDK version pinned by the Godot 4.7 Gradle project)

   ```bash
   export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
   sdkmanager --install "platform-tools" "platforms;android-36" "build-tools;36.1.0" "ndk;29.0.14206865"
   ```

4. In Godot: *Editor → Editor Settings → Export → Android*

   - **Android SDK Path**: the SDK root (the folder that contains `platform-tools` and `platforms`)
   - **Java SDK Path**: the JDK 17 home (the folder that contains `bin/java`)
   - **Debug Keystore**: a debug keystore on your machine, with its alias and passwords filled in only here

   Generate a debug keystore if you do not have one (this is the usual Android debug alias). Do not put the file or the passwords in the repo:

   ```bash
   keytool -genkeypair -keystore "$HOME/Library/Application Support/Godot/keystores/debug.keystore" \
     -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
     -dname "CN=Android Debug,O=Android,C=US"
   ```

   `keytool` will prompt for the store and key passwords. Use the same value for both, and enter that value in the editor settings. A debug-signed APK installs on a device. **Google Play requires a separate release keystore**, created the same way with your own alias, then set under the preset's release keystore fields locally. Never commit that file or its passwords.

5. From the project root, with the Godot binary on your `PATH`:

   ```bash
   mkdir -p build-apk
   godot --headless --install-android-build-template --export-debug "Android" build-apk/lumina-vials-0.1.1-debug.apk
   ```

   `--install-android-build-template` copies Godot's Gradle project into `android/build/` (same as *Project → Install Android Build Template*). That folder is gitignored; regenerate it from the matching 4.7 templates whenever you export. The first export downloads Gradle 8.11.1 and the Android Gradle plugin dependencies.

6. Install on the phone (USB debugging on, or copy the APK and allow install from that source):

   ```bash
   adb install -r build-apk/lumina-vials-0.1.1-debug.apk
   ```

Check the package before installing:

```bash
apksigner verify --verbose build-apk/lumina-vials-0.1.1-debug.apk
aapt dump badging build-apk/lumina-vials-0.1.1-debug.apk
```

`aapt` and `apksigner` live under `build-tools/36.1.0`.

If the app closes on its own, the debug build writes `user://luminavials.log` and mirrors each line to logcat with the prefix `LUMINA`. From a Mac, with the phone connected:

```bash
adb logcat -c
adb shell am force-stop com.wmnitin.luminavials
adb shell am start -n com.wmnitin.luminavials/com.godot.game.GodotApp
adb logcat -v time Godot:V libc:F DEBUG:F AndroidRuntime:E ActivityManager:I *:S
```

In another terminal, after it closes:

```bash
adb shell run-as com.wmnitin.luminavials cat files/luminavials.log
```

Godot's `user://` directory is the app's internal files dir. `run-as` works on this debug build. A Play release build is not debuggable, so use logcat for that one.
