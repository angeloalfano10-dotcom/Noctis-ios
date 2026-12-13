# Privacy notice: the NOCTIS app and offhours.tech

> **Draft for offhours to publish at https://offhours.tech/privacy.** The notice that is live today covers only the website
> and the waitlist. Apple turns an app away if its privacy notice doesn't cover the app (guideline 5.1.1(i)), and Google
> asks for the same before it approves the Calendar and Gmail connection.
>
> Every `[CONFIRM: …]` is a fact only offhours can know. Check each one, correct it, delete the marker, and keep the rest
> true to how NOCTIS really works. Keep the website part of today's notice where it says `[KEEP: …]`.
> This is written for people, not as legal advice: have a parent, teacher or adviser read it before it goes live.

**Last updated:** [CONFIRM: the day it is published]

## Who is responsible

offhours, a Junior Achievement student company in Limassol, Cyprus. [CONFIRM: the company's registered name, address and the
person or school who answers for it.]
Write to us at **hello@offhours.tech**.

## The short version

- The app uses your phone's microphone only while you track a night, and only on the phone: nothing is recorded, kept or sent.
- It never uses your camera, location, contacts or notifications.
- It has no analytics, no ads and no tracking.
- It sends what you set up to NOCTIS's online services only after you agree, and you can take that back any time in
  **Profile > Sharing with NOCTIS**.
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

Sleep tracking is something you start, each night, with **Start sleep**. Only then does the app use the microphone, and it
stops when you tap **I'm up** (or after 16 hours if you forget). The phone shows that the microphone is on while it is.

While it listens, the app measures how loud the room is ten times a second, and Apple's sound classifier, which runs on the
phone, says when it hears snoring, talking or a cough. The sound itself is let go straight away: **it is never recorded,
saved or sent anywhere**, not to us and not to NOCTIS.

What is kept is the night's summary: for each 30 seconds, how loud it was, how many short rustles there were and which of
those three sounds were heard, and from that the estimated phases (awake, light, deep and dream sleep). Up to 90 nights are
kept, in the app's private storage on this phone only, out of backups. You can delete one night, or all of them in
**Profile > Erase sleep history**, and they are deleted with your account.

If an alarm on NOCTIS has a wake window, the app tells your NOCTIS "now is a light moment" once in the window. That message
carries only which alarm it is; nothing about your night goes with it.

The phases are estimates from sound, not measurements. NOCTIS is not a medical device and doesn't diagnose or treat any
sleep condition.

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
- the alarms you set for NOCTIS (time, days and wake window), and the "light moment" message described above.

All of it is sealed on your phone with a key that only your NOCTIS shares, so the relay it travels through cannot read it.
The relay is ntfy.sh. It can see that messages are sent, when, and the network address they come from, but not what is in them.
[CONFIRM: how long ntfy.sh keeps messages. Its public service keeps them for a short time.]

## Who receives it

| Who | What it receives | Why |
| --- | --- | --- |
| NOCTIS's online service, run by offhours [CONFIRM: where it runs, and who hosts it] | Everything in the list above | It is NOCTIS: it holds your settings, talks to the device and carries out what you ask |
| xiaozhi.me [CONFIRM: the company behind it, and that this is the service in use] | The parts of your settings NOCTIS needs to answer as you asked [CONFIRM: exactly which parts] | The online voice and chat service NOCTIS talks through. Its answers are written by an AI service run by another company |
| Composio | Your Google connection, if you make one | Holds NOCTIS's access to Google Calendar and Gmail. [CONFIRM: that Composio is the service in use] |
| Google | Your sign-in, if you use Google; your calendar and the notes NOCTIS sends, if you connect them | Sign-in and the connection you chose. Google asks you before it shares anything |
| Open-Meteo (open-meteo.com) | The coordinates of the place you chose for the forecast, and the network address of your phone | The forecast for tomorrow morning. No account is involved |
| Apple | Your sign-in, if you use Sign in with Apple | Sign-in |

None of them is given anything to advertise to you, and none of it is sold.

[CONFIRM: what the NOCTIS device does with sound. The website says audio is processed on the device and conversations are not
stored. If the voice service processes audio in the cloud, or keeps transcripts, say so here and on the website, in these words
or better ones: what is recorded, where it goes, who can hear it, how long it is kept, and how to delete it.]

## What NOCTIS does with Google data

If you connect **Google Calendar**, NOCTIS reads the titles and times of your next events to tell you what is first in the
morning, and adds or moves plans when you ask.

If you connect **Gmail**, NOCTIS sends short notes you have approved, only to people on your list, and reads each note back to
you before it sends. It does not read your inbox.

NOCTIS's use and transfer of information received from Google APIs will adhere to the Google API Services User Data Policy,
including the Limited Use requirements. [CONFIRM: that this is true of how NOCTIS and Composio handle the data.]

You can disconnect at any time in the app (**Connections**), and the access is removed at Google too. You can also remove it
in your Google account under Security > Third-party access.

## How long we keep it

| Where | How long |
| --- | --- |
| On your phone | Until you delete your account, clear the data, or uninstall the app |
| Your account at Firebase | Until you delete your account in the app |
| At NOCTIS's service: your name, email address, settings and people | Until you turn off sharing or delete your account. NOCTIS is then asked to forget them. If it can't be reached at that moment, it keeps them until you write to us, and we remove them |
| At NOCTIS's service: the short list of notes it sent for you (who to, the subject, when) | [CONFIRM: until you ask us to delete it, or until the service clears it when you turn off sharing] |
| At the relay | A short time [CONFIRM] |
| At Open-Meteo | As in their own notice |

## Your choices and rights

- **Take back your agreement:** Profile > Sharing with NOCTIS > Turn off sharing. NOCTIS forgets what you told it and the phone
  is unlinked.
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
