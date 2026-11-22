# Osmi Lab email queue (Google Apps Script)

The tablets and the dashboard no longer send email themselves. They write a
request onto the participant's session in Firestore. A small script, running
inside the studio Gmail account, picks those requests up once a minute and sends
the formula email from `osmilabworkshop@gmail.com`.

```
Tablet / master  --writes-->  sessions/{id}:  emailRequested = true, requestId, participantEmail
                                                   |
                    every 1 minute                 v
Apps Script  <--reads Firestore (service account)--+
     |  sends with GmailApp to the participantEmail on that session
     v
sessions/{id}:  emailStatus = "sent", emailSent = true, emailSentAt   (or "error" + emailError)
```

Safety properties

- The recipient is **always** the `participantEmail` stored on the session.
- The script has **no `doGet` / `doPost`** and is **never deployed as a web app**,
  so nobody can call it from outside or choose a recipient or content.
- A script lock means two overlapping runs can never send the same email twice.
- Each request has a `requestId` and is processed once. Sessions with
  `emailAttempts >= 5` are skipped.
- The Firestore key lives only in Script Properties, never in this repo.

## Files

| File | What it is |
|---|---|
| `Code.gs` | The trigger entry point `processEmailQueue()`, Firestore access, token creation (`getFirestoreToken()`), and two setup helpers. |
| `EmailLogic.js` | Pure logic: percentages, validation, the email template, decisions. Copied into Apps Script too. |
| `appsscript.json` | Project settings (V8, time zone, permissions). No web app section, on purpose. |
| `test/` | Node tests, including a comparison against the numbers the Dart app produces. |

## Running the tests (on your computer)

```bash
cd apps-script
node --test
```

Whenever `app/lib/utils/email_template.dart` or the dilution rules in
`app/lib/models/session_data.dart` change on purpose, refresh the Dart reference
file and re-run the Node tests:

```bash
(cd app && UPDATE_GOLDEN=1 flutter test test/email_parity_test.dart)
cd apps-script && node --test
```

## One-time setup (no Apps Script experience needed)

You need: the studio Gmail login (`osmilabworkshop@gmail.com`) and access to the
Firebase project `osmi-lab`. Do this in a normal browser window.

### 1. Create a NEW Apps Script project

Do not use or edit your existing Apps Script project (the old email web app). Make a new one.

1. Sign in to Google as **osmilabworkshop@gmail.com**.
2. Open <https://script.google.com> and click **New project**.
3. Click the title ("Untitled project") at the top and rename it **Osmi Email Queue**.

### 2. Add the code

1. In the left sidebar, click the **gear icon (Project Settings)** and tick
   **Show "appsscript.json" manifest file in editor**. Go back to the **Editor** (the `< >` icon).
2. You now see a file called `Code.gs` (it has a sample `myFunction`). Click it,
   select everything, delete it, and paste the full contents of `apps-script/Code.gs` from this repo.
3. Next to **Files**, click the **+** and choose **Script**. Name it `EmailLogic`
   (Apps Script adds the ending itself). Paste the full contents of `apps-script/EmailLogic.js`.
4. Click `appsscript.json` in the file list, select everything, and paste the contents of `apps-script/appsscript.json`.
5. Click the **Save** (floppy disk) icon.

### 3. Create a service account (the key Firestore needs)

The script reads Firestore with its own robot account, called a service account.

1. Open <https://console.cloud.google.com/iam-admin/serviceaccounts> and make sure
   the project shown at the top is **osmi-lab**. Click the project name to switch if not.
2. Click **+ Create service account**.
   - Name: `osmi-email-queue`. Click **Create and continue**.
   - Under "Grant this service account access to the project", choose the role
     **Cloud Datastore User** and click **Continue**, then **Done**.
3. Click the new `osmi-email-queue` account, open the **Keys** tab, click
   **Add key -> Create new key**, choose **JSON**, and click **Create**.
   A `.json` file downloads. This file is a password: do not email it, do not put it in the repo.

### 4. Put the key in Script Properties

1. Back in Apps Script, click the **gear icon (Project Settings)**.
2. Scroll to **Script Properties** and click **Add script property**.
3. Property: `FIRESTORE_SA_KEY` (exactly, capital letters).
4. Value: open the downloaded `.json` file in a text editor, copy **everything** in it
   (from the first `{` to the last `}`) and paste it as the value.
5. Click **Save script properties**.
6. Delete the downloaded `.json` file from your computer (and your Downloads and recycle bin).

### 5. Authorize and check the setup (this sends nothing)

1. Open the **Editor**. In the function drop-down at the top (next to **Run**), choose **checkSetup**, then click **Run**.
2. Google asks for permission ("Authorization required"). Click **Review permissions**,
   pick **osmilabworkshop@gmail.com**, click **Advanced**, then **Go to Osmi Email Queue (unsafe)**
   (that warning appears because it is your own unverified script), then **Allow**.
3. Run **checkSetup** again if the first run stopped at the permission step.
4. Click **Execution log** at the bottom. You should see
   `Service account key OK, Firestore token obtained.` and a count of sessions waiting for email (probably 0).
   - If it says `FIRESTORE_SA_KEY is not set` go back to step 4.
   - If it says `Token request failed` the key is wrong or was pasted partly: repeat step 4 with a fresh key.
   - If it says `Firestore request failed (HTTP 403)` the service account is missing the **Cloud Datastore User** role: redo step 3.2.

### 6. Create the 1-minute trigger

1. In the function drop-down choose **installTrigger** and click **Run**. The log says `Trigger installed`.
2. Check it: click the **clock icon (Triggers)** in the left sidebar. You should see one trigger:
   function `processEmailQueue`, event source **Time-driven**, **Minutes timer**, **Every minute**.

(If you prefer to do it by hand: Triggers -> **Add Trigger** -> function `processEmailQueue`,
event source **Time-driven**, type **Minutes timer**, **Every minute** -> Save.)

Do **not** click Deploy. This project must never be deployed as a web app.

### 7. Test one email end to end

You can test before the new tablet app is installed, using the Firebase console.

1. Open <https://console.firebase.google.com> -> project **osmi-lab** -> **Firestore Database** -> collection **sessions**.
2. Open a test session (one with a formula: it has `formulaGrams` or `masterFormula`).
3. Add or edit these fields on that session (use **Add field** for any that are missing):

   | Field | Type | Value |
   |---|---|---|
   | `participantEmail` | string | your own email address |
   | `emailRequested` | boolean | `true` |
   | `requestId` | string | `test-1` (use a new value like `test-2` for every later test) |
   | `emailStatus` | string | `queued` |
   | `emailAttempts` | number | `0` |

4. Wait up to two minutes and refresh the Firestore page. The session should now show
   `emailStatus = sent`, `emailSent = true`, `emailSentAt`, `emailRequested = false`.
5. Check your inbox (and spam). The email should come from "Osmi Lab".
6. In Apps Script, click **Executions** (left sidebar) to see each run and its log if anything looks wrong.

To test an error: set `participantEmail` to `not-an-email`, use a new `requestId`, set
`emailRequested = true` again, wait a minute: you get `emailStatus = error` and `emailError = Invalid email address`.

## Everyday use

- **Participant on the tablet:** "Send My Formula" writes the request; the screen shows "Sending..." until the status becomes `sent`.
- **Master tablet resend:** sets `emailRequested = true` with a new `requestId`; it is sent within a minute.
- **A session shows `emailStatus = error`:** read `emailError`. Fix the address on the session and request again with a new `requestId`.
- **Nothing is sending:** open Apps Script -> **Executions**. The usual causes are a deleted trigger or an expired permission (run `checkSetup` again).

## Limits to know about

- A normal `@gmail.com` account can send about **100 emails per day** through Apps Script
  (about 1,500 on Google Workspace). A workshop of 4 is far below that.
- A run handles at most 10 sessions, once a minute. A few emails arrive 1-2 minutes after the request.
- If a run is cut off after it claims a session but before it records the result, the session is
  marked `error` ("Interrupted while sending. Please resend.") instead of being sent again automatically,
  so a person decides. The email may have gone out; check the inbox of the participant before resending.
- The service account key does not expire, but you can revoke it any time in Google Cloud ->
  IAM -> Service accounts -> Keys. To rotate: create a new key, replace `FIRESTORE_SA_KEY`, delete the old key.
