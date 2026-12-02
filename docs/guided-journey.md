# My time with God — v0.2.0 pilot

Open **Home → My time with God** or the journal entry in **Saved**. Start with
the current Bible chapter, or optionally choose Anxiety, Stress, Grief,
Loneliness, or Joy. A check-in is never required to read the Bible.

## Guided sessions (phase 8)

Move through Pause, Read, Reflect, Pray, and Act in any order. Every step is
skippable. Open passage in the Bible uses the regular reader with the full
chapter and current translation available. Continue reflection returns to the
saved session. The latest saved entry is reloaded before resuming; deleted
entries are not recreated. Completing a session does not mark a chapter read.

Reflection, prayer, and response fields autosave. Back/Save & close waits for
the write and reports a failure rather than silently discarding changes.
Unfinished sessions are drafts. A completed session may be reopened and edited.
The optional action checkbox is the reader's own record, not a spiritual score.
Focus Mode still counts only eligible time in the regular Bible reader;
reflection/prayer forms do not silently earn reading-time credit.

### Carry the Word into your day

The journey page offers a shortcut to your most recently edited draft. Actions
written in the Act step appear under **Carry the Word into your day**, with up
to three unfinished responses shown first. Earlier responses are available to
revisit; all sessions remain in the journal below.

Choose **Reflect on this response** to reopen its Act step. Add a dated
**My follow-up** and choose **Save follow-up** to record what happened or what
you would like to try next. You can mark **I took this step** here or on the
journey page, and uncheck it later. Existing reflection and prayer text stays
with the session. Follow-up drafts autosave and are included in backups.

## Walk with God — weekly reflection

Open **My time with God → Walk with God**. Review the current Monday–Sunday
week, or use the week arrows to revisit an earlier one. The current week is
labeled **so far** and future weeks are unavailable.

Revisit recently opened chapters, practiced verses, and reflections you choose.
Review practical actions and ongoing prayers, then write a weekly reflection,
prayer, and one next step. Last week's saved next step carries forward for
review. Chapters open in the currently selected translation, which is named
before opening; practice entries keep their original translation label.

The prompts are original, static editorial guidance. No AI, account, or internet
is used. Writing autosaves; **Save weekly reflection** records completion and
allows later edits. These records also appear in the journal and are included
in export/restore. Closing or navigating to a passage waits for saving.

Reading history stores each chapter's latest opening, and memorization stores
each verse's latest review. Older weeks therefore do not reconstruct every past
visit or practice session. Prayer statuses and unfinished actions use the latest
saved state; ongoing items created before the end of a week may carry over.
The review is an aid to reflection, with no spiritual score or streak.

## Contextual theme guides (phase 9)

Catalog version 1 contains three passages for each of the five themes. Each
guide has a passage reference, contextual introduction, reflection question,
prayer starting point, and practical invitation. Scripture comes from the
selected licensed Bible. Editorial guidance is labeled separately.

The English introductions and prompts are original SELAH app content developed
for this pilot, not copied devotionals or additional Bible text. Reference
coverage and surrounding narrative/context were checked during development;
no pastoral or independent theological review is claimed. Feedback and review
by trusted readers/pastoral contacts are encouraged before wider distribution.
The catalog is maintained in `lib/features/growth/growth_catalog.dart`.

Selected theme labels are not stored as a separate mood diary. Content IDs and
their most recent use are retained locally for least-recently-used rotation;
saved session references/titles may still reveal the subject a reader chose.
This is reflective guidance, not a diagnosis or a promise of emotional relief.

## Prayer journal and reminders (phase 10)

Write a prayer using the + button. Add a title, a category (Request, Gratitude,
Lament, Waiting), and your words. Personal statuses are Still praying, Answered,
or Archived; SELAH never decides which applies. Add dated updates as time passes.
An unfinished update is saved as a draft. Delete entries only after confirmation.

The optional Android morning and bedtime reminders each have a switch and time picker,
defaulting to 8:00 AM and 9:00 PM in device local time. Existing daily reminders
retain their chosen time as the morning reminder; bedtime starts disabled.
Enabling a reminder asks for a time, then notification permission
on Android 13+. It uses inexact alarms, not an exact-alarm or foreground-service
permission. Android may delay delivery. Morning says "Begin your day with God";
bedtime says "A quiet moment before sleep". Tapping either opens the Bible. It does
not expose prayers, moods, or journal text. Boot, clock/timezone changes, app
updates, and reopening the app reschedule an enabled reminder. Turning it off
cancels its alarm and posted notification. Force-stopping the app or vendor
battery restrictions may prevent delivery until the app is opened again.

Reminder settings and OS permissions stay on that Android installation and
are not enabled by importing a journal backup. Reminders are not offered on
web/iOS in this release.

## Chosen sharing (phase 12)

Use Preview sharing in a session/prayer or Share passage in reader verse actions.
Choose which fields to include and inspect the full preview. Private reflection,
prayer, and response fields are unchecked by default. Prayer updates, drafts,
statuses, and theme-history records are never automatically included. Scripture
sharing retains the selected edition's attribution/license information.

Share opens the platform chooser through share_plus; SELAH does not choose a
recipient or post automatically. Copy is available where platform sharing is
unavailable. Leaving the chooser does not send anything. No groups, accounts,
prayer feed, or server-side journal are added.

## Storage and backups

Drift schema v4 adds separate growth_entries and growth_seen tables. Existing
Bible annotations, downloads, and reading progress remain separate. Backup
format v2 contains guided sessions and prayers, including update drafts, and
continues to read v1 annotation backups. Merge keeps local conflicts by entry
ID; Replace removes entries absent from the backup, including all journals if
the chosen old backup contains none. The restore preview and confirmation
describe these effects. The passage-rotation cache is not exported.

Local storage and backup files are not described as encrypted. Someone with
access to an unlocked device or an exported backup may read its contents. No
AI API, analytics service, or cloud account receives the private writing.

## Verification

63 Flutter tests cover the original app and new catalog reference coverage,
theme rotation, SQLite close/reopen with journal drafts and updates, backup
round trips, merge/replace, v1 compatibility, invalid journal records, autosave,
Home → guided session → Bible → reflection, preservation of newer saved edits,
deleted-session handling, and opt-in private share preview content.

Android debug/release builds pass. A native instrumentation smoke test verifies
reminder enable/schedule, asynchronous notification delivery with generic text,
a launch intent, and disable. Emulator UI checks cover theme selection and
opening the Bible with Continue reflection. The platform chooser check stops
before selecting a recipient. Web release/offline packaging compiles; iOS and
broader physical-device behavior remain unverified.

Run the native smoke test only on a test emulator using the debug app and
`app-debug-androidTest.apk`, then
`adb shell am instrument -w com.example.selah.test/com.example.selah.JourneySmokeInstrumentation`.
On Android 13+ a test emulator needs notification permission before this native
smoke test; normal users grant it through the in-app opt-in flow.
