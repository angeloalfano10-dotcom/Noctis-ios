# NOCTIS for Android

offhours · version 3.0.0 (3) · `tech.offhours.noctis` · Kotlin, Jetpack Compose, Material 3

The Android companion of the iPhone app, with the same features, the same sealed protocol and the same privacy words.
The old four-tab app (version 2.0.0, ntfy.sh, dark only) was replaced.

## What it does

- **Tonight, Sleep, NOCTIS** tabs. Follows the phone's Light or Dark. One accent (amber). The one decorated thing is the
  "night window", a dark sky card that follows the real time of day, with the device drawn in white plastic.
- **Link** NOCTIS with the six-digit code it reads out (after an agreement sheet that says who receives what).
- **Alarms** are set on NOCTIS (time, days, wake window, tone). NOCTIS keeps and rings them. There is no alarm in the app.
- **Sleep**: the phone never listens. NOCTIS's own microphone tracks the night; `finish` returns one byte per 30 s and the
  app estimates the phases (`data/Sleep.kt`, a port of the iPhone `SleepStager`). Shown as estimates, never as medical data.
- **How it talks** (personality, voice), **calendar and email** (Google, held by NOCTIS's own service), **people** NOCTIS
  may write to, **weather** place.
- **Privacy**: four-part notice, turn off sharing (NOCTIS forgets), delete account and data, licences.
- **Look around with sample data**: the whole app on invented data, for App Review and for people without a NOCTIS.

## How it reaches NOCTIS

Through the NOCTIS bridge on Cloudflare (`data/Relay.kt`, ntfy-compatible). Pairing is ECDH P-256 on a topic derived from
the code, then HKDF-SHA256 and AES-256-GCM on a private channel. `src/test/resources/test-vectors.json` is the same file
the iPhone app and the bridge are held to; `VectorsTest` matches it byte for byte. Alarm and night messages:
`../docs/NOCTIS_ALARMS.md`.

## Build

```
cd android
./gradlew testDebugUnitTest        # 30+ tests, no phone needed
./gradlew assembleDebug            # app/build/outputs/apk/debug/app-debug.apk
./gradlew bundleRelease            # app/build/outputs/bundle/release/app-release.aab
./gradlew validateReleaseBundle
```

Needs JDK 17+, the Android SDK (platform 36, build-tools 36.0.0) and `local.properties` with `sdk.dir`.

**Signing.** `app/build.gradle` signs the release with `~/.offhours-signing/noctis-upload.p12` (password in
`upload-password.txt` beside it) when that exists, and leaves the bundle unsigned when it does not. Never commit either.
`app/google-services.json` (Firebase project `offhours-noctis`) is kept out of git, as the iPhone plist is: copy it into `app/` to build with sign-in. Without it the app builds and says sign-in isn't set up. After the first Play upload,
add Play's app signing SHA-1 to that Firebase Android app so Google sign-in works for Play installs.

**Pictures.** `NOCTIS_SHOTS=/some/folder ./gradlew testDebugUnitTest --tests '*Shots*'` draws every screen (Robolectric,
no emulator) into `screens/` and `store/` (the 2:1 shape Play allows).

## Not checked

Never run on a real phone or an emulator, never against a real NOCTIS, never uploaded to Play. The screens were drawn on
the JVM only (Light and Dark, one phone size). Not seen: TalkBack, largest text, tablets, Android 8 to 13 devices.

## Where things are

`data/` protocol, models, sleep, alarms, stores · `AppModel.kt` all the app's logic, tested on in-memory stand-ins ·
`preview/Sample.kt` the sample-data stand-ins · `ui/` screens (`Main.kt` tabs, `Sheets.kt` profile and agreement,
`Theme.kt` tokens: never hard-code a colour or a font).
