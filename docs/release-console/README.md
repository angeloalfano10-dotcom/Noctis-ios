# NOCTIS control center and OS release console

One signed-in page for the whole system. It is served by the Cloudflare bridge at **/releases** (also **/console**):

| Tab | What it does |
|---|---|
| Home | Is NOCTIS online and what it is doing, Wi-Fi, uptime, firmware, linked phones, the voice assistant, Calendar and Gmail, recent bridge activity. |
| Alarms | View, edit, add and delete the alarms on the bedside NOCTIS. Saved with the device's own revision, so a change made on the phone first is never overwritten. |
| Controls | Volume, brightness, night display, face style, morning briefing, hop, Start and End sleep, and a message NOCTIS delivers at a chosen time. |
| Updates | Upload an OS build and queue it for the fleet (see below). |

The control tabs use the same owner operations as the iPhone app, so everything is validated, confirmed by the board and shown in the app. The page never touches the Xiaozhi voice assistant and shows no chat, notes, contacts, e-mail or sleep data. The Apple Watch talks only to the phone, so it appears here as phone activity.

**The release token now unlocks device control as well as rollouts.** Treat it like a password, keep it out of the repo, and put Cloudflare Access in front of /releases and /admin/console before sharing it. Ten wrong tokens lock the page for a minute.

## Local rehearsal

With Node 22 or later, run the following from the iOS checkout.

~~~sh
cd docs/release-console
npm test
npm start
~~~

Open [the rehearsal console](http://127.0.0.1:4862/releases) and enter **preview**. The bedside NOCTIS (alarms, controls, messages) and four fleet units are simulated. The process binds only to loopback, uses temporary keys and keeps the image and queue in memory. Restarting clears everything. Queue one unit first, then the others. Bedroom cycles between busy and ready. Refresh after two check-ins. The test suite also works without a firmware file.

## Set up the live bridge

1. Apply the [matching patch](../bedside-controls.patch) in the firmware workspace as described in [Bedside update](../BEDSIDE_UPDATE.md). The working firmware checkout already includes these edits.
2. Keep the existing Cloudflare Durable Object, board records and bindings. Set a new high-entropy **RELEASE_TOKEN** using Wrangler secrets. It grants rollout access. Never put it in a page, link, repo or phone. Restrict the administrative routes with Cloudflare Access before opening the console to a team.
3. The current bedside owner unit is included automatically. Add further devices using **NOCTIS_FLEET**, a secret JSON array. Each entry needs a unique name, a unique topic matching its provisioned route, the corresponding unique 64-character hexadecimal key and an IANA timezone matching the device. Never distribute one unit’s private image to another. The fleet list grants OTA access only. The existing phone bridge still targets its configured owner unit.
4. In the firmware workspace run **npm test** and **npx wrangler deploy --dry-run** from cloud. After sign-in and release approval, deploy that Worker with its AI binding. Open **/releases** over HTTPS on the deployed host. The bootstrap firmware and Worker must use the same relay host. The existing device transport uses HTTP with authenticated encrypted messages. The generic binary is observable in transit. Its hash is authenticated separately.
5. Existing units need one private USB bootstrap with the new firmware and the unit’s own private-sync header, the matching two-slot partition table and rollback-enabled bootloader. Preserve NVS. Check clock, alarm, Wi-Fi, voice and phone pairing after restart. Wait for a check-in before selecting a board. Typical idle checks are two to two and a half minutes apart.

## Build and roll out

From an ESP-IDF 6.1 environment with the existing configured Xiaozhi build tree, run **python tools/build_fleet.py**. It builds the unprovisioned application, restores the normal build and bypasses the compiler cache during the switch. Upload only **build/noctis-fleet.bin**. Keep the private bootstrap image, merged flash image, NVS, board keys and credentials off the release site. The uploader checks the S3 app header, project, fleet marker, embedded digest and slot size. Treat the build host and release operator as trusted. These checks do not establish publisher identity through secure boot.

1. Choose **Upload OS**, add notes and verify the build ID and SHA-256 against the local build. Uploading stages one release. Keep a known-good generic image offline.
2. Select a test board and use **Queue selected**. The board waits for idle, a safe alarm window, no snooze and a transferred night report. Sync any pending night using the paired phone and allow five minutes. A board that never transfers a pending report can remain queued.
3. A one-use grant expires in three minutes. The board streams to the inactive slot and checks the authenticated SHA-256 before switching. **Installed** requires the expected application build and a valid OTA boot state. Confirm retained Wi-Fi, time, identity, alarm, sound, voice and room tracking on the test board before choosing **Queue all eligible**.
4. **Pause** blocks new grants. **Cancel queued** withdraws outstanding offers. In-flight downloads still finish. A missing confirmation after ten minutes can be marked failed. Check power, Wi-Fi, time zone and the build reported on the next contact before retrying. The linked owner can retry their failed release from Device health. A private per-device encrypted update can also be offered via NOCTIS_RELEASE using tools/pack_noctis_update.py.
5. For a regression, pause, cancel waiting units and wait for active transfers to finish. Stage the previous known-good generic image, test on one board, then resume in batches. ESP-IDF boot rollback covers an unvalidated boot only. For a device that cannot reconnect, recover over USB with its matching private bootstrap and preserve the original provisioning.
