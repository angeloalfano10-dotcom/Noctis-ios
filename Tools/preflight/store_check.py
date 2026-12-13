#!/usr/bin/env python3
"""Before the app goes to the App Store: the things Apple turns an app away for that a file can show.

It reads the project (no network, no build) and says, in plain words, what is fine, what must be fixed before submitting
(STOP) and what only needs a look (note). It can't see the App Store Connect forms or the live website; docs/APP_STORE.md
covers those.

    python3 Tools/preflight/store_check.py

Exit status is 1 if anything says STOP.
"""
import plistlib
import re
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "App" / "NOCTIS"

results = []  # (kind, text)


def ok(text):
    results.append(("ok", text))


def stop(text):
    results.append(("STOP", text))


def note(text):
    results.append(("note", text))


def read(path):
    try:
        return path.read_text(encoding="utf-8")
    except OSError:
        return ""


def swift_files():
    return sorted(APP.rglob("*.swift"))


# 1. Sign in with Apple (guideline 4.8) ---------------------------------------------------------------------------------
features = read(ROOT / "Config" / "Features.xcconfig")
siwa = re.search(r"^\s*SIGN_IN_WITH_APPLE\s*=\s*(\w+)", features, re.M)
offers_google = "signInWithGoogle" in "".join(read(p) for p in swift_files())
if offers_google and (not siwa or siwa.group(1) != "YES"):
    stop("Sign in with Apple is off, and the app offers Google sign-in. Apple's guideline 4.8 turns that app away. "
         "Join the Apple Developer Program, then set SIGN_IN_WITH_APPLE = YES in Config/Features.xcconfig (README, step 'Sign in with Apple').")
elif offers_google:
    ok("Sign in with Apple is on next to Google sign-in (guideline 4.8).")
    if not (ROOT / "Config" / "NOCTIS-AppleSignIn.entitlements").exists():
        stop("Sign in with Apple is on, but Config/NOCTIS-AppleSignIn.entitlements is missing.")

# 2. The Firebase file ----------------------------------------------------------------------------------------------------
plist_path = APP / "GoogleService-Info.plist"
if not plist_path.exists():
    stop("App/NOCTIS/GoogleService-Info.plist is missing, so the build says sign-in isn't set up and a reviewer can't sign in "
         "(guideline 2.1). README, 'Firebase', has the click-by-click steps.")
else:
    try:
        info = plistlib.loads(plist_path.read_bytes())
        if info.get("BUNDLE_ID") != "tech.offhours.noctis":
            stop(f"GoogleService-Info.plist is for the app '{info.get('BUNDLE_ID')}', not tech.offhours.noctis.")
        elif not info.get("REVERSED_CLIENT_ID"):
            stop("GoogleService-Info.plist has no REVERSED_CLIENT_ID: turn on Google as a sign-in method in Firebase and download the file again.")
        else:
            ok("GoogleService-Info.plist is there and is for tech.offhours.noctis.")
    except Exception as error:  # a damaged file
        stop(f"GoogleService-Info.plist can't be read ({error}).")

# 3. The app icon: no transparency -----------------------------------------------------------------------------------------
icons = sorted((APP / "Resources" / "Assets.xcassets" / "AppIcon.appiconset").glob("*.png"))
if not icons:
    stop("There is no app icon.")
for icon in icons:
    data = icon.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        stop(f"{icon.name} isn't a PNG.")
        continue
    width, height, depth, colour = struct.unpack(">IIBB", data[16:26])
    has_alpha = colour in (4, 6) or b"tRNS" in data[:4096]
    if (width, height) != (1024, 1024):
        stop(f"{icon.name} is {width}x{height}; the App Store icon is 1024x1024.")
    elif has_alpha:
        stop(f"{icon.name} has a transparent channel. The App Store turns that icon away; save it without transparency.")
    else:
        ok(f"{icon.name}: 1024x1024, no transparency.")

# 4. Privacy manifest -----------------------------------------------------------------------------------------------------
manifest = APP / "Resources" / "PrivacyInfo.xcprivacy"
try:
    data = plistlib.loads(manifest.read_bytes())
    if data.get("NSPrivacyTracking"):
        stop("PrivacyInfo.xcprivacy says the app tracks. It doesn't; fix the file (and the App Privacy answers).")
    else:
        kinds = [d["NSPrivacyCollectedDataType"].replace("NSPrivacyCollectedDataType", "") for d in data.get("NSPrivacyCollectedDataTypes", [])]
        ok("PrivacyInfo.xcprivacy: no tracking; data types declared: " + ", ".join(kinds) + ".")
        note("The App Privacy answers in App Store Connect must say the same as PrivacyInfo.xcprivacy (docs/APP_STORE.md lists them).")
except Exception as error:
    stop(f"PrivacyInfo.xcprivacy is missing or can't be read ({error}).")

# 5. The app's Info.plist (from project.yml) ------------------------------------------------------------------------------
spec = read(ROOT / "project.yml")
if re.search(r"ITSAppUsesNonExemptEncryption:\s*false", spec):
    ok("Export compliance: ITSAppUsesNonExemptEncryption is false, so App Store Connect doesn't ask on every upload.")
else:
    stop("ITSAppUsesNonExemptEncryption isn't set to false in project.yml.")
asks = sorted(set(re.findall(r"(NS\w+UsageDescription)", spec)))
if asks == ["NSMicrophoneUsageDescription"]:
    ok("The app asks for one permission, the microphone, for sleep tracking only (no camera, location or contacts).")
    if re.search(r"UIBackgroundModes:\s*\n\s*-\s*audio", spec):
        ok("Background audio is declared, so a tracked night goes on with the screen locked (guideline 2.5.4: the app is "
           "recording in the background, which is what the mode is for).")
    else:
        stop("The microphone is asked for but background audio isn't declared: a tracked night would stop at the lock screen.")
elif asks:
    stop("project.yml asks for more than the microphone: " + ", ".join(asks) + ". Each one needs a reason in the app and in "
         "the App Privacy answers.")
else:
    stop("The microphone text is missing: sleep tracking can't ask for it, and iOS ends the app the first time it tries.")
if re.search(r"NSAllowsArbitraryLoads|NSAppTransportSecurity", spec):
    stop("project.yml loosens App Transport Security. Everything the app talks to is https; remove it.")
else:
    ok("Everything goes over https (no App Transport Security exceptions).")
for line in spec.splitlines():
    if re.match(r"\s*(MARKETING_VERSION|CURRENT_PROJECT_VERSION):", line):
        note("Version setting: " + line.strip())

# 6. What Apple wants to find in the app ----------------------------------------------------------------------------------
sources = {p: read(p) for p in swift_files()}
everything = "\n".join(sources.values())
if "Delete account and data" in everything and "deleteEverything" in everything:
    ok("The app can delete the account and its data from inside the app (guideline 5.1.1(v)).")
else:
    stop("There is no way to delete the account inside the app (guideline 5.1.1(v)).")
if "Agree and continue" in everything and "sharingAllowed" in everything:
    ok("The app asks the owner to agree before anything is sent to NOCTIS's services, and can take that back (guideline 5.1.2(i)).")
else:
    stop("The agreement before sharing is missing (guideline 5.1.2(i)).")
if "Look around with sample data" in everything:
    ok("A reviewer without a NOCTIS can look around with sample data (guideline 2.1).")
else:
    stop("There is no preview for a reviewer without the device (guideline 2.1).")
if re.search(r"offhours\.tech/privacy", everything):
    ok("The privacy notice is linked from inside the app.")
    note("Check by hand: https://offhours.tech/privacy must be the notice in docs/PRIVACY_POLICY.md, not just the website's.")
else:
    stop("The app doesn't link a privacy notice.")

# 7. Nothing half-finished or debug-only leaks into a release --------------------------------------------------------------
for path, text in sources.items():
    rel = path.relative_to(ROOT)
    if re.search(r"\b(TODO|FIXME|XXX)\b", text):
        stop(f"{rel} has a TODO or FIXME.")
    if "/Demo/" in str(path) and not text.lstrip().startswith("#if DEBUG"):
        stop(f"{rel} is demo code and isn't wrapped in #if DEBUG, so it would ship.")
if not any(kind == "STOP" and "TODO" in text for kind, text in results):
    ok("No TODO or FIXME left in the app, and the debug demo is compiled out of release builds.")

# 8. The words ------------------------------------------------------------------------------------------------------------
lint = subprocess.run([sys.executable, str(ROOT / "Tools" / "lint" / "copy_lint.py")], capture_output=True, text=True)
if lint.returncode == 0:
    ok("Copy check passed (no exclamation marks, emoji or stray 'AI').")
else:
    stop("Copy check found problems:\n" + lint.stdout.strip())

# 9. Things the files can't show -------------------------------------------------------------------------------------------
disclosure = read(APP / "Screens" / "ConsentSheet.swift")
services = re.findall(r'static let \w+ = "([^"]+)"', disclosure)
note("The agreement sheet names these services: " + ", ".join(services) + ". They must be the ones NOCTIS really uses.")
note("Weather uses Open-Meteo's free service, which is for non-commercial use only. Selling the app or the device needs their paid plan "
     "(or another forecast source) before launch.")
note("In App Store Connect: privacy policy URL, support URL, age rating, App Privacy answers, review notes with the preview steps "
     "and a short video of the device (docs/APP_STORE.md).")

# Output ------------------------------------------------------------------------------------------------------------------
width = {"ok": "  ok  ", "STOP": " STOP ", "note": " note "}
for kind, text in results:
    print(f"[{width[kind]}] {text}")
stops = sum(1 for kind, _ in results if kind == "STOP")
print()
if stops:
    print(f"{stops} thing(s) to fix before the App Store will take this app.")
    sys.exit(1)
print("Nothing here stops the app going to the App Store. Read the notes, then docs/APP_STORE.md.")
