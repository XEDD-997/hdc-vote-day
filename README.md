# Club HDC Vote

Web app for the Club HDC Election 2026. Everyone on the team opens the same
private link on any phone (Android or iPhone) and adds it to the Home Screen.
All phones see the same list and every tap reaches the others within about a
second.

Each person on the list moves through these steps:

| Step         | Who marks it                       | What is recorded               |
|--------------|------------------------------------|--------------------------------|
| **Pledged / Undecided / Opposed** | Anyone on the team, before the day | Who marked it and when |
| **Arrived**  | Volunteers at the entrance         | Arrival time and who marked it |
| **Voted**    | Your representative inside         | Vote time and who marked it    |

- **Calls:** tap the round phone button on a person to dial. Back in the app
  it asks how the call went (Reached, No answer, Wrong number, or I didn't
  call), so a cancelled dial is never counted. Hold the button, or tap
  **Log**, to record a call made from another phone.
- **Overview tab:** voted / arrived / pledged totals, rings for support and
  calls, what needs attention, each box, arrivals and votes by hour, latest
  activity. Every number opens the matching list.
- **People tab:** search, filters with live counts, box picker, remarks and
  special requests.
- **Admin tab:** approve people, add or remove team members, lock the list,
  clear practice marks and calls.

Runs on free plans: Firebase (data, sign-in and the link) and GitHub (builds
the app and publishes it to Firebase). The repository holds no voter data.

---

## 1. Create the Firebase project

Use the new Gmail made for this team.

1. <https://console.firebase.google.com> → **Create a project** → name it,
   for example `hdc-vote-day` (the name becomes the link:
   `https://hdc-vote-day.web.app`) → Google Analytics **off** → **Create**.
2. **Security → Authentication → Get started → Email/Password** → switch on
   the first toggle only → **Save**.
3. **Databases and storage → Realtime Database → Create database** →
   **Singapore** → **Start in locked mode** → **Enable**. Copy the database
   address at the top of the Data tab.
4. **Rules** tab → replace everything with `firebase/database.rules.json` →
   **Publish**.
5. **Make yourself admin:** Data tab → **⋮ → Import JSON** with a small file
   containing (email with every `.` changed to `,`):

   ```json
   {"allowed": {"teamadmin@gmail,com": "admin"}}
   ```

   Only do this import while the database is empty: it replaces everything.
6. **Hosting and serverless → Hosting → Get started** → **Next** through the
   steps → **Continue to console**.
7. ⚙️ **Project settings → General → Your apps → Add app → Web (`</>`)** →
   nickname `Club HDC Vote` → leave "Firebase Hosting" unticked → **Register
   app**. Keep the `firebaseConfig` values it shows.

## 2. Create the deploy key

1. <https://console.cloud.google.com/iam-admin/serviceaccounts?project=PROJECT_ID>
   (put your project ID in the link).
2. **Create service account** → name `github-deploy` → **Create and continue**.
3. Roles: **Firebase Hosting Admin**, **API Keys Viewer** and **Service Usage
   Consumer** → **Continue** → **Done**.
4. Open the account → **Keys → Add key → Create new key → JSON**. A file
   downloads. Delete it once it is in GitHub (step 3).

## 3. Put the code on GitHub and publish

1. With the team's GitHub account (made with the same Gmail) create a
   **private** repository and upload everything in this folder. The web
   uploader skips `.github`: create
   `.github/workflows/publish-web.yml` with **Add file → Create new file** and
   paste its contents.
2. Put the project's web settings (`apiKey`, `appId`, `messagingSenderId`,
   `projectId`, `databaseURL`) in the `env:` block at the top of
   `.github/workflows/publish-web.yml`. They are not private: they are part
   of the published web app, and the database rules protect the data. Then
   add one secret, **Settings → Secrets and variables → Actions → New
   repository secret**: `FIREBASE_SERVICE_ACCOUNT` = the whole downloaded
   JSON file. (Secrets with the names below override the `env:` values.)

   | Secret                     | Value |
   |----------------------------|-------|
   | `FB_API_KEY`               | `apiKey` |
   | `FB_PROJECT_ID`            | `projectId` |
   | `FB_SENDER_ID`             | `messagingSenderId` |
   | `FB_DB_URL`                | `databaseURL` (`https://…firebasedatabase.app`) |
   | `FB_WEB_APP_ID`            | `appId` (contains `:web:`) |
   | `FIREBASE_SERVICE_ACCOUNT` | the whole downloaded JSON file |

3. **Actions → Publish Club HDC Vote web app → Run workflow** (about 6–8
   minutes). The run's summary shows the link. Every later change to the
   repository publishes again by itself.

## 4. Open it on phones

- **iPhone:** open the link in **Safari** → **Share → Add to Home Screen**.
- **Android:** open the link in **Chrome** → **⋮ → Add to Home screen**.
- First person: **Create an account** with the admin email from step 1.5.
  You go straight in, with the Admin tab.

## 5. Add the team

- People open the link → **Create an account** → they wait for approval →
  you tap **Approve** in **Admin → Waiting for approval**.
- Or add their email first in **Admin → Add someone by email**; they go
  straight in after creating the account.
- **Remove access** in Admin → Team works instantly.
- Once everyone is in, turn sign-ups off: Firebase → **Authentication →
  Settings → User actions** → untick **Enable create (sign-up)**.

## 6. Upload the member list

From a PC with Python, in the `tools` folder:

1. Create `fb_config.json`:
   `{"apiKey": "<FB_API_KEY>", "databaseURL": "<FB_DB_URL>"}`
2. Run:

   ```
   pip install pymupdf
   python list_manager.py extract "C:\path\to\member_list.pdf"
   python list_manager.py upload voters.json
   ```

   Sign in with the admin account, check the summary, type `YES`.

The script reads PDFs with a header row containing **Photo, Name, National
ID, Phone, Address** and **Box** (House and Island are optional). A list in
another format needs the script adjusted first. Re-running with a newer list
keeps everyone's marks (matched by National ID); people no longer on the list
are hidden, not deleted. Never put the PDF, `voters.json` or `fb_config.json`
in the repository.

## 7. Before voting day

1. Let everyone practise.
2. **Admin → Clear practice arrivals and votes** and **Clear practice calls**.
3. **Admin → Go live (lock the list)**.

## 8. Handover

- **Gmail:** the team changes the password, sets their own recovery phone and
  email, turns on 2-step verification and signs out other devices.
- **GitHub:** change the password, turn on 2-step authentication, revoke
  other sessions.
- **Deploy key:** Google Cloud → Service accounts → github-deploy → Keys →
  delete the old key, create a new one and paste it into the
  `FIREBASE_SERVICE_ACCOUNT` secret.
- **App:** check Authentication → Users and Admin → Team list only the team.

## Limits (free plan)

100 phones connected at once, 1 GB stored, 10 GB downloaded a month, about
360 MB a day of app downloads (each new phone loads about 3 MB once).

The web app needs a connection to open. If the signal drops while it is
open, taps are kept and sent when it returns.

Font: Plus Jakarta Sans (SIL Open Font License, `assets/fonts`).
