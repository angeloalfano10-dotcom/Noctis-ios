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

For an existing Xiaozhi build tree, copy all three changed overlay files (night_sync.inc, night_transport.inc and noctis_board.cc) to ai/xiaozhi-esp32/main/boards/noctis/ before rebuilding. Run the bridge tests in cloud with npm test and the rebuilt simulator with --alarmflow.

## Release console

See the [fleet rollout and recovery guide](release-console/README.md). The release console folder includes the same queue and page as the patch, with a loopback rehearsal server. Only the full Worker integrates with the existing owner and alarm service.

## Companion acceptance checklist

Enable HealthKit on the iPhone app ID, update signing profiles and regenerate the project. Test the paired Watch with the smart alarm background mode on hardware. Check both phone entitlement variants and keep the widget limited to the shared group.

| # | Feature | Check on hardware |
|---|---|---|
| 1 | Shared expression | Tap the awake device on Tonight and on My NOCTIS. Check that the bedside eyes hop and sleep takes priority. |
| 2 | Good night | Start from Tonight, Siri or Watch. Confirm tracking and dimming, check the alarm and test timed rain and waves on the locked iPhone. Use Shortcuts to add Set Focus. |
| 3 | Conversation | Load the latest exchange, ask an explicit follow-up, then send the new context back. Verify the next voice exchange can recall it. |
| 4 | Visual continuity | Check the eyes, amber accents, sleep states and clock labels across phone, wrist and bedside. |
| 5 | Device activity | Test idle, listening, connecting, speaking, alarm, briefing and tracking, then block the network and check status expiry. Connecting drives the thinking animation. Short phases may pass between samples. |
| 6 | Sleep comparison | Allow and refuse Health access. Compare only overlapping Watch sleep from the last recorded night. Check that the room estimate stays unchanged. |
| 7 | Wind-down time | Compare before and after three measured nights. Verify the recommendation subtracts the wake window, goal and typical settling time. |
| 8 | Wake profiles | Apply School, Weekend and Exam. Confirm a single routine slot, sound, glow, calendar briefing and repeat days. Other alarms must survive. |
| 9 | Wrist wake | Schedule taps while the Watch app is active. Test cancellation, rescheduling and a disconnected phone. Wrist wake uses the confirmed deadline. A changed alarm can leave stale taps until Watch sync. |
| 10 | Morning recap | Check tracked duration and briefing on NOCTIS, sleep estimate, forecast and calendar on the phone. Test speech opt-in and explicit screen sharing. |
| 11 | Personalization | Enable suggestions. Check typical bedtime after three nights, then approve individual preferences before saving. |
| 12 | Forgetting | Edit and remove individual About me lines. Separately clear the last exchange, restart the board and check again. |
| 13 | Face styles | Preview each style, apply and reboot. The phone illustrates the mood while the physical device runs its own eye engine. |
| 14 | Celebrations | Check annual birthday, one dated occasion, New Year and clearing a date. |
| 15 | Reminder | Schedule, replace and cancel a message. Check time zone, a long message and delivery after waking. |
| 16 | Device health | Refresh signal strength, uptime, build and last contact. Verify offline guidance and recovery. |
| 17 | Updates | Rehearse the queue. Then use a dedicated hardware test unit for integrity, interruption, rollback and identity retention. |
| 18 | Device preview | Drag the face, adjust the viewing angle with VoiceOver, reset and compare brightness on the physical display. This is a perspective preview of the front. |
| 19 | Weekly letter | Compare week-ending Sunday with the previous week, including missing nights. |
| 20 | Backup | Export with and without nights, restore from Files on another phone signed into the same account and verify wrong key and wrong account rejection. Confirm no change to physical alarms. |

## Night delivery and reliability (board, bridge and website)

What changed and how to check it on hardware:

| Change | Check |
|---|---|
| NOCTIS no longer goes to sleep by itself at night hours. It sleeps only after Start sleep on the device, in the app, from the Watch or from the website. At night it stays on the dimmed face, so it can take updates and remote changes. | At night, leave it alone: it stays on the face. Press Start sleep on the device and in the app: both put it to sleep. |
| A night survives a restart. Every 15 minutes the recorded slices are copied to the last 8 KB of the assets partition (the settings storage is nearly full, so it is not used). Two sectors alternate, with a sequence number and CRC, so a power cut while writing never loses the last good copy. A night nobody collected for 36 hours stops blocking updates. | Start a night, wait 16 minutes, pull the power, plug it back in, then Bring your night home: the night is there, up to the last 15 minutes. Check the serial log for "restored a saved night". |
| The board asks the bridge for commands every 2.5 s, and every 0.7 s for 90 s after a command, and it answers every command it missed instead of only the newest. It never holds a connection open (that costs the assistant memory). | Open the app and change something: the board answers in about a second. The assistant must still start normally after a conversation. |
| The bridge drops a background refresh the moment you do something, retries Bring your night home once, and gives a refresh 7 s instead of 24. | Open the Sleep tab right after waking: the night arrives, with no "NOCTIS is syncing" message. |
| While on mains power the assistant's deepest Wi-Fi sleep is replaced by light sleep (on battery nothing changes). | Check the serial log for "WiFi power save level: BALANCED" while idle. |
| The website can start and end sleep (Controls tab). | It shows only how long the night is, never its contents. |
