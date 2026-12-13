# Privacy notice: the NOCTIS app and offhours.tech

> **Draft for offhours to publish at https://offhours.tech/privacy.** The notice that is live today covers only the website
> and the waitlist. Apple turns an app away if its privacy notice doesn't cover the app (guideline 5.1.1(i)), and Google
> asks for the same before it approves the Calendar and Gmail connection.
>
> Every `[CONFIRM: …]` left is a fact only offhours can know (13 Dec 2026: 8 left, down from 14; the rest were filled from
> the code of the app and of NOCTIS's service on Cloudflare). Check each one, correct it, delete the marker, and keep the rest
> true to how NOCTIS really works. Keep the website part of today's notice where it says `[KEEP: …]`.
> This is written for people, not as legal advice: have a parent, teacher or adviser read it before it goes live.

**Last updated:** [CONFIRM: the day it is published]

## Who is responsible

offhours, a Junior Achievement student company in Limassol, Cyprus. [CONFIRM: the company's registered name, address and the
person or school who answers for it.]
Write to us at **hello@offhours.tech**.

## The short version

- Your phone never uses its microphone. During a tracked night NOCTIS sends room sound levels, never audio.
- It never uses your camera, location, contacts or notifications. It reads your calendars only if you connect Apple Calendar.
- It has no analytics, no ads and no tracking.
- It sends what you set up to NOCTIS's online services only after you agree, and you can take that back any time in
  **Profile > Privacy > Turn off sharing**.
- You can delete your account and what the app holds from inside the app: **Profile > Delete account and data**.

## What the app keeps on your phone

- Your settings: what NOCTIS calls you, its personality, voice and answer length, and anything you tell it about yourself.
- The people NOCTIS may write to for you (names and email addresses), and the place you chose for tomorrow's forecast.
- Whether you agreed to sharing, and when. How far you got in setup.

This is one file in the app's private storage. It is kept out of backups and is locked until the phone has been unlocked
once after a restart. The key that links the phone to your NOCTIS is in the iOS Keychain, on this phone only, and does not
sync to iCloud.

Uninstalling the app removes the file. The key is removed the next time the app is installed fresh.

## Sleep tracking, and the microphone

Tap **Start sleep** on the bedside device or start from Tonight on the phone. For each 30-second interval, the bedside device keeps a relative sound level and a count of short bursts. It does not record or send audio for sleep tracking. Voice conversations are a separate feature.

The device stops after 16 hours or when it receives the end request. It keeps the latest readings in volatile memory until another night starts or it restarts. When you end a night, NOCTIS's online service opens the numbers and seals them again for the owner's phone; it does not store them. The relay holds sealed messages for up to 12 hours. The service keeps one-way hashes of request IDs so a request can't be replayed.

The app estimates sleep from these readings and keeps up to 90 nights on the phone, excluded from backups. Delete individual nights in Sleep or all nights under **Profile > Erase sleep history**. This clears the phone’s copy. Sleep stages are estimates. Room sound alone cannot identify sleep stages reliably.

## Your account (optional)

You can use the app without an account. If you make one, you sign in with Google, with Apple, or with an email address and
a password. Google's Firebase Authentication keeps your name, email address, a unique id, and how you signed in. For an email
address and password it keeps a protected form of the password, not the password. [CONFIRM: the Firebase project's data region.]

We use it to sign you in, and to tell NOCTIS who you are.

## What the app sends to NOCTIS's services, after you agree

Before the first link, the app shows what goes where and asks you to agree. After that, when you link NOCTIS and whenever
you change something, it sends:

- the name NOCTIS should call you, how it should speak, and what you told it about yourself;
- the names and email addresses of the people it may write to for you;
- your name and email address, if you signed in;
- requests to connect or disconnect Google Calendar and Gmail, and to read the next events on your calendar;
- if you connect **Apple Calendar**: the titles and times of the events on this iPhone's calendars for the next two days
  (up to 12), sent again when they change. The app asks iOS for calendar access only when you tap Connect, only reads, and
  never adds, changes or deletes an event. Disconnecting stops it and NOCTIS drops what it had;
- the alarms you set for NOCTIS (time, days and wake window), and the "light moment" message described above.

All of it is sealed on your phone with a key shared only with NOCTIS's own online service, so nothing on the way can read
it. That service runs on Cloudflare (Cloudflare, Inc.) and is run by offhours. Its relay can see that messages are sent, when,
and the network address they come from. It holds sealed messages in memory for up to 12 hours, then drops them.

## Who receives it

| Who | What it receives | Why |
| --- | --- | --- |
| NOCTIS's online service, run by offhours on Cloudflare (Cloudflare, Inc., hosting) | Everything in the list above | It is NOCTIS: it holds your settings, talks to the device and carries out what you ask. It also holds your Google connection, if you make one |
| xiaozhi.me [CONFIRM: the company behind it] | What you say to NOCTIS in a conversation; and, so it can answer as you asked: the name NOCTIS calls you, how it speaks and how long its answers are, what you told it about yourself, the first names of your people (not their email addresses), your calendar events when you ask about them, and who a note went to and its subject | The online voice and chat service NOCTIS talks through. It turns speech into text and back, and its answers are written by an AI service run by another company |
| Google | Your sign-in, if you use Google; your calendar and the notes NOCTIS sends, if you connect them | Sign-in and the connection you chose. NOCTIS's own service talks to Google directly, with no other company in between. Google asks you before it shares anything |
| Open-Meteo (open-meteo.com) | The coordinates of the place you chose for the forecast, and the network address of your phone | The forecast for tomorrow morning. No account is involved |
| Apple | Your sign-in, if you use Sign in with Apple | Sign-in |

None of them is given anything to advertise to you, and none of it is sold.

**What NOCTIS does with sound.** For sleep tracking, NOCTIS keeps a sound level and a count of short sounds every 30
seconds; no audio is recorded or sent. For a conversation (after "Hey Willow", or a double tap on its face), NOCTIS sends
what you say to xiaozhi.me, which turns it into text, writes an answer and speaks it back. [CONFIRM: whether xiaozhi.me keeps
the audio or the text of conversations, for how long, and how to have it deleted. The website says conversations are not
stored and audio stays on the device: for conversations that isn't so, so the website sentence must change too.]

## What NOCTIS does with Google data

If you connect **Google Calendar**, NOCTIS reads the titles and times of your next events to tell you what is first in the
morning, and adds or moves plans when you ask.

If you connect **Gmail**, NOCTIS sends short notes you have approved, only to people on your list, and reads each note back to
you before it sends. It does not read your inbox.

NOCTIS's use and transfer of information received from Google APIs will adhere to the Google API Services User Data Policy,
including the Limited Use requirements. [CONFIRM: that offhours commits to this. It is a promise to Google, checked in
Google's verification.]

You can disconnect at any time in the app (**Connections**), and the access is removed at Google too. You can also remove it
in your Google account under Security > Third-party access.

## How long we keep it

| Where | How long |
| --- | --- |
| On your phone | Until you delete your account, clear the data, or uninstall the app |
| Your account at Firebase | Until you delete your account in the app |
| At NOCTIS's service: your name, email address, settings, people and Google connection | Until you turn off sharing or delete your account. They are then deleted, and the Google access is revoked at Google. If the service can't be reached at that moment, it keeps them until you write to us, and we remove them |
| At NOCTIS's service: the last ten notes it sent for you (who to, the subject, when) | The same: deleted when you turn off sharing or delete your account |
| At NOCTIS's service: the next two days from Apple Calendar, if you connected it | Replaced each time the app sends it; ignored after two days without an update; deleted when you disconnect Apple Calendar, turn off sharing or delete your account |
| At the relay | Up to 12 hours, in memory, sealed |
| On NOCTIS | The latest night's readings, until another night starts or it restarts |
| At Open-Meteo | As in their own notice |

## Your choices and rights

- **Take back your agreement:** Profile > Privacy > Turn off sharing. NOCTIS's service deletes what you told it and your Google
  connection, and the phone is unlinked.
- **Disconnect Google:** Connections > Disconnect.
- **Delete everything:** Profile > Delete account and data.
- **Ask us:** to see what we hold about you, correct it, delete it, or give it to you in a form you can move, at
  hello@offhours.tech. We answer within one month.
- **Complain:** to the Office of the Commissioner for Personal Data Protection in Cyprus, or to the data protection authority
  where you live.

[CONFIRM: the legal basis words your adviser wants here. In short: your agreement for what the app sends to NOCTIS's services;
a contract with you for your account.]

## Children

The app is not for children under [CONFIRM: 16, or the age your adviser gives for Cyprus]. If you think a child has made an
account, write to us and we will delete it.

## The website and the waitlist

[KEEP: the part of today's notice about offhours.tech, the waitlist and the services behind it, word for word, unless it has
changed.]

## Changes

If this notice changes, the date above changes. If the change matters to you, the app says so.
