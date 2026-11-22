# Osmi Lab web tools

Two single-file web pages the host uses during and after a workshop. Each is one HTML file with its own styles and JavaScript. There is no build step.

| File | What it does |
|---|---|
| `osmi_master.html` | **Master.** The host's live view of one guest at a time: their material preferences, accord answers, colour choices and their own formula attempt. The host builds the final formula here and sends the guest on to the finish. Includes an overview mode and a data check. |
| `osmi_dashboard.html` | **Dashboard.** A list of all sessions, with edit, copy and save of formulas and removal of test sessions. A statistics panel shows materials used in formulas, the average formula composition, most loved materials, colour associations and accord results. It also contains the HTML layout of the formula email. |
| `osmi_color_family.js` | The colour grouping logic (hue and brightness to a colour family such as pink, red or brown), shared with the master page. The master page carries an identical copy and a test makes sure they stay the same. |
| `tests/` | Node tests for the colour logic. |

## Running

Open either HTML file in a browser. Both read live data from Cloud Firestore, so they only show something if the Firebase configuration inside the file points to a project you can read. To use your own, replace the values passed to `initializeApp` near the top of the script and set matching Firestore security rules.

## Tests

```bash
cd tests
node --test
```

The tests for the master page logic are in [`../apps-script/test/`](../apps-script/test), because they share data with the email code.

## Known loose ends

- Duplicated logic: the colour grouping code exists in `osmi_color_family.js` and as a copy inside `osmi_master.html`. This is deliberate (single-file pages) and enforced by a test.
- The pages contain no login. Access control relies entirely on the Firestore security rules.
