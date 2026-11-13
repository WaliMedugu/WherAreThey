<p align="center">
  <img src="assets/banner.png" alt="WherAreThey" width="720">
</p>

<h1 align="center">WherAreThey</h1>

<p align="center">
  <strong>A missing persons platform for Nigeria. Families post, the public searches, finders report sightings.</strong>
</p>

<p align="center">
  <a href="https://wheraretheyng.vercel.app"><strong>Live demo: wheraretheyng.vercel.app</strong></a>
</p>

---

## The problem

WherAreThey is a Nigerian missing persons platform where families post missing loved ones and the public helps find them. Finders report sightings instantly, and families are connected in real time.

It brings missing person cases into one searchable, moderated place, built around Nigerian states and LGAs. Anyone who spots a missing person has a direct way to reach the family.

## Features

### Search and discovery
- **Public case search:** anyone can browse active cases without an account. The home page shows the 10 most recent active cases.
- **Detailed filters:** search by name, nickname/alias, distinguishing marks, medical conditions, gender, eye colour, skin tone, build, height, date of birth, and the **state and LGA** where the person was last seen. Every Nigerian state plus the FCT and their LGAs are built in.
- **Shareable case pages:** each case has a readable URL (`/case_<name-slug>`) as well as an ID-based route (`/case/:id`). Page titles and meta descriptions update per case so shared links preview properly.

### Reporting a missing person
- **6-step guided form:** Identity, Physical Description, Disappearance Details, Photos, Contact Details, then Review and confirm.
- **Unidentified persons:** a reporter who has *found* someone who can't speak can mark them as unconscious/inaudible and leave the name or date of birth as unknown.
- **Draft saving:** the form saves progress to the database (`case_drafts`) so a reporter can come back and finish later.
- **Photo optimisation:** uploads are resized and re-compressed on the device until they are under 1 MB, then stored in Supabase Storage.

### Sightings and contacting families
- **"I have seen this person":** a signed-in user submits where and when they saw the person, extra details, and whether they are with them right now, after confirming the report is genuine.
- **Instant alert to the family:** the sighting is delivered to the case owner as a notification, and the family can open a sighting details view showing the report and the finder's profile.
- **Contact unlock:** after reporting a sighting, the finder sees the family's contact details ("Contact Family").
- **Live notifications:** the notification bell and unread badge are driven by a Supabase Realtime stream, so new alerts appear without a refresh.

### Trust and moderation
- **Every case is reviewed:** new cases start as `pending` and only become public once a moderator approves them. Moderators can deny a case with a reason, and the reporter is notified either way.
- **Community flagging:** anyone signed in can report a case (inappropriate content, incorrect information, person found, spam/fake, duplicate). Flagged cases go back into the moderation queue.
- **Moderator history:** every approve/deny/dismiss action is logged, and moderators can review their own history.
- **Role-based access:** three roles (`user`, `moderator`, `admin`), enforced by route guards in the app and by Postgres Row Level Security in the database. Admins manage user roles from an admin dashboard.

### For families
- **My cases:** see every case you reported with its status (pending, active, denied, found). Edit or delete it.
- **Mark as found:** close a case once the person is home. A database function (`delete_old_found_cases`) can remove found cases and their photos after 365 days. It runs only once a `pg_cron` job is scheduled in Supabase.
- **Watermarked posters:** download a case photo stamped with the person's name, last-seen date, time and location, a contact number and the WherAreThey logo, ready to share offline. On mobile it opens the share sheet.
- **Account deletion:** users can permanently delete their account and the cases they reported.

## Tech stack

| Layer | Technology |
|---|---|
| Frontend | Flutter (Dart SDK ^3.8), Material 3, Google Fonts (Outfit) |
| Routing | `go_router` with auth and role-based redirects |
| Backend | Supabase: Postgres, Auth (email/password), Storage, Realtime |
| Security | Postgres Row Level Security policies and `SECURITY DEFINER` functions |
| Image processing | `image` package (resize/compress, watermarking) |
| Hosting | Vercel (Flutter web build with SPA rewrites) |
| Other | `flutter_dotenv`, `share_plus`, `image_picker`, `search_choices`, `intl` |

## Architecture

```
Flutter web app (lib/)
 ├── main.dart              App setup, router, auth/role guards, home + search
 ├── screens/               Report wizard, case details, search results, profile,
 │                          notifications, sighting details, moderation, admin
 ├── services/              NotificationService (Realtime stream), StorageService
 ├── utils/                 Image watermarking, SEO meta + URL slugs
 └── data/                  Nigerian states/LGAs, notification model
        │
        ▼  supabase_flutter
Supabase
 ├── Auth                   Email/password sign-up and sign-in
 ├── Postgres + RLS         profiles, cases, case_reports, notifications,
 │                          moderation_history, site_stats, case_drafts
 ├── Storage                case_photos bucket (public read, authenticated upload)
 └── Realtime               Live notification stream per user
```

Case lifecycle: `pending` → (moderator) → `active` or `denied` → (family) → `found`.

The SQL used to set up the database is in the repo root (`supabase_setup.sql`, `migration_v2.sql`, `notifications_setup.sql`, `moderation_history.sql`, `migration_reports.sql`, `found_case_setup.sql`, `storage_fix.sql`, `site_stats_setup.sql`, and others).

## Getting started

### Prerequisites
- Flutter SDK with Dart ^3.8
- A Supabase project

### 1. Clone and install
```bash
git clone https://github.com/WaliMedugu/WherAreThey.git
cd WherAreThey
flutter pub get
```

### 2. Configure environment
Create a `.env` file in the project root (it is listed as an asset in `pubspec.yaml`, so it must exist):
```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key
```

### 3. Set up the database
In the Supabase SQL editor, run the scripts from the repo root. `migration_v2.sql` is the consolidated base schema. Then run the notifications, moderation, reports, found-case, storage and site-stats scripts. Notes:
- `found_case_setup.sql` has two parts that must be run separately (see the comments in the file).
- The sign-up trigger gives the `admin` role to one hard-coded email address. Change it to your own before running.
- The app also uses a `case_drafts` table for saving the report form, which is not included in the SQL scripts.

### 4. Run
```bash
flutter run -d chrome
```

### Deploying
```bash
flutter build web --release
```
`vercel.json` serves `build/web` and rewrites every route to `index.html` so deep links such as `/case_<slug>` work.

## Author

**Medugu Wali**, Blue Particle Studios

- GitHub: [github.com/WaliMedugu](https://github.com/WaliMedugu)
- LinkedIn: [linkedin.com/in/meduguwali](https://www.linkedin.com/in/meduguwali)
