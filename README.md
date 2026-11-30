# Osmi Lab

Software behind **Osmi Lab**, a hands-on perfumery workshop in Groningen. Guests smell 20 raw materials, learn how accords work and leave with a 10 ml perfume they formulated themselves. This repository holds every piece of software that runs the experience, from the tablet each guest uses to the page that sends their formula by email.

> **How this was built.** I run the workshop; I am not a software engineer. All code here was written by Claude Code (an AI coding agent) from my specifications. I decide what to build, how the experience should flow and what counts as working, and I tested it in real workshops.

## What it does

- Each guest works on a tablet: smells and rates about 20 materials, does an accord quiz and a colour association, then builds and names their own formula.
- The host runs the session from a browser, sees every guest live and can edit a guest's formula. The guest's tablet updates in real time.
- A dashboard shows sessions and statistics: materials used and preferred, average compositions, results.
- When the session ends, an automated email sends each guest their formula, with checks against double sends.
- A public website carries photos, video and booking links.

## Why it is useful

It lets one host run a hands-on experience for up to 4 guests at a time, with the data capture and the follow-up handled by software.

| Guest tablet: choose a colour for each material | Guest tablet: the finished formula |
|---|---|
| ![Colour association screen](website/screenshots/1.jpg) | ![Formula screen](website/screenshots/5.jpg) |

## How the pieces fit together

```
 Guest tablet (Flutter app)                 Host browser (web/osmi_master.html)
 name, materials, accords, colours  ----->  sees every guest live, edits their formula
            |                                        |
            +----------->  Cloud Firestore  <--------+
                                |        |
      web/osmi_dashboard.html <-+        +-> apps-script (sends the formula email
      sessions + statistics                     from the studio Gmail account)

 website/  public landing page and booking links (separate, static)
```

All devices talk to each other only through Firestore. There is no custom server.

## What is in each folder

| Folder | What it is | Tech |
|---|---|---|
| [`app/`](app) | The guest tablet app. Roughly a dozen screens from welcome to formula summary. Used by guests in the workshop. | Flutter, Firebase |
| [`web/`](web) | The host's two single-file web tools: the **master** page (run a session, edit a guest's formula) and the **dashboard** (all sessions and statistics). | HTML, JavaScript, Firebase |
| [`apps-script/`](apps-script) | A small script that sends each guest their formula email once a minute and records the result. | Google Apps Script |
| [`website/`](website) | The public one-page site with photos, video and booking links. | HTML, CSS, JavaScript |

Each folder has its own README.

## Tests

- `apps-script/` and `web/tests/` hold Node tests (103 and 35 tests) that check the email numbers and layout, the colour grouping and the page logic. Run them with `node --test` inside each folder.
- `app/test/` holds Dart tests, including a check that the app and the email script calculate the same percentages.

## Things you should know before running it

- **Nothing here runs against my live data without my Firebase project.** The web pages contain a Firebase client configuration. Those values identify the project and are not passwords; access is controlled by the Firestore security rules. To run your own copy, create a Firebase project and replace the configuration.
- The Android app needs its own `google-services.json` (not included, ignored by Git). See [`app/README.md`](app/README.md).
- Guest names and email addresses are stored in Firestore while a session runs. Nothing from real sessions is in this repository.
- The perfume formulas shown in screenshots are test data.

## Built with

Flutter and Firebase (guest app), single-file HTML and JavaScript (host tools), Google Apps Script (email), Cloud Firestore.

## Status

In active use in workshops. Known loose ends are listed in each folder's README.
