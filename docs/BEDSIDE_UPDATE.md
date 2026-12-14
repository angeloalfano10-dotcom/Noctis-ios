# Bedside update

The iPhone, widget extension and paired Watch app are generated from project.yml. The iPhone stays on iOS 17 and the Watch target uses watchOS 10. Run XcodeGen before opening the project. Build the NOCTIS scheme with the iOS and watchOS SDKs installed.

## Signing and rollout

- The app and widget use the App Group `group.tech.offhours.noctis`. Configure it for `tech.offhours.noctis` and `tech.offhours.noctis.widgets`. The Watch bundle is `tech.offhours.noctis.watchkitapp`. Use the same team for all three targets. Both phone entitlement variants include the group.
- The firmware and Worker changes live in the sibling noctis checkout. Update the Worker and board to enable live brightness, volume, night display, hop and single-occurrence edits. The phone hides those controls until the owner receives the new snapshot fields. No production service or device is changed by building the app.
- A one-time change to a repeat consumes one spare slot. It copies sound, glow and smart wake settings. A skip needs no spare slot. Both require the next repeat, a matching alarm ID, occurrence and revision, and must happen before dawn begins. A rejected or unconfirmed operation should be checked on the board.
- The four audio samples are six-second AAC excerpts of the board’s field sounds. Personality samples use iOS speech synthesis, so voices can differ from NOCTIS.

## Acceptance checks

1. Run the core package tests, then the NOCTIS scheme tests. Exercise Tonight and Sleep in the preview at large text sizes, light and dark. Verify that tapping the last-night card opens the latest report even after browsing another night.
2. On a paired device, set an alarm. Confirm the alarm on the board. Disconnect and try an edit. Restore connectivity and retry. A concurrent change to that alarm must not be overwritten. Test a skip and one-time change against a repeat.
3. Enable Apple Watch from the NOCTIS tab. Verify the last check time and latest duration, start tracking, minimize the night and reopen it. Turn sharing off and verify the paired watch clears on its next connection. The Watch is a remote and summary display. It does not record biometrics.
4. Add the alarm widget to the Home Screen, Lock Screen and StandBy. Check the last confirmed time, offline status and expired alarm message. The widget gets snapshots from the phone and never polls the board.
5. Turn on Live Activity, start a night and verify the Lock Screen and Dynamic Island where supported. End the session and verify dismissal. Test the Start sleep and Manage alarms shortcuts, including cold launch.
6. Verify forecast and first event before and after midnight. Check the 7, 30 and 90 day charts with gaps and sessions spanning midnight. Each date uses the longest eligible night. Missing dates do not lower the average.

## Device and Worker patch

[bedside-controls.patch](bedside-controls.patch) contains only the matching changes for the sibling firmware checkout. The development checkout already includes them. On an unmodified matching checkout, run these commands from its root.

```powershell
git apply --check --ignore-space-change ../Noctis-ios/docs/bedside-controls.patch
git apply --ignore-space-change ../Noctis-ios/docs/bedside-controls.patch
```

For an existing Xiaozhi build tree, also copy the updated ai/noctis-overlay/board/night_sync.inc to ai/xiaozhi-esp32/main/boards/noctis/night_sync.inc before rebuilding. Run the bridge tests in cloud with npm test and the rebuilt simulator with --alarmflow.
