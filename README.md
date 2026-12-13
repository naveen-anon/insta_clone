# insta_clone — Liquid Glass + Clay UI + Firebase Backend (Free/Spark plan)

## What's in this build

- **Auth**: Email/password signup + login, password reset, email verification
- **Firestore**: users, posts, followers/following, saved posts, comments,
  24-hour ephemeral stories, 1:1 conversations/messages
- **Storage**: avatar, post image, and story image uploads
- **Screens**: Login, Signup, Feed (real-time Firestore stream, real stories
  row, working like/save/comment), Story viewer (full-screen, auto-advancing
  progress bars, tap-to-navigate), Comments (glass bottom sheet), Search
  (username search), Profile (own + others, Follow/Unfollow, Message, stats,
  posts grid, tap a tile for the full post), Messages inbox + 1:1 chat,
  Followers/Following lists, Saved posts, Edit profile (username, bio,
  avatar), Settings (email verification, password reset, logout), Create
  post (image picker + caption), delete your own post from the 3-dot menu
  (removes likes, comments and the Storage image)
- **Security rules**: `firestore.rules` + `storage.rules` are the actual
  backend access-control layer — no custom server needed
- **Hosting headers**: `firebase.json` sets HSTS, CSP, X-Frame-Options, etc.
  — only relevant if you deploy the Flutter **web** build via Firebase Hosting

## Important: Free (Spark) plan limitation

**Phone-based MFA (two-factor auth) is NOT available on the Spark plan.**
Google requires Identity Platform (Blaze/pay-as-you-go) for phone-based second
factors — this is a Google restriction, not something that can be worked
around on free tier. The MFA code still exists in `auth_service.dart` and
`mfa_verify_screen.dart` (harmless, unused) for if/when you upgrade to Blaze
later — just re-add the enrollment UI to `settings_screen.dart` at that point.

Everything else in this app (Auth, Firestore, Storage, Hosting) works fully
on the free Spark plan within its daily quota.

## What this is still NOT (be clear-eyed)

- No group chats or media/voice DMs — 1:1 text messages only. Read receipts
  and "seen" state are not tracked yet.
- No notifications (likes/follows/comments push alerts) — would need Cloud
  Functions + FCM, out of scope for a pure-client Spark-plan app
- No Reels/video — this clone is photo-only
- Counter fields (followersCount, likesCount, etc.) use client-side
  `FieldValue.increment` batches. The rules now require unit deltas and a
  matching follow/like document, which blocks casual tampering, but
  large-scale race-proofing still belongs in Cloud Functions (requires
  Blaze). Usernames are unique via the `usernames/{name}` claim docs, and
  likes are written in a transaction so double-taps cannot double-count.
- Per-post like/save status is a live Firestore listener per visible post
  card — on the Spark plan's free read quota (50K reads/day) this is fine
  for personal/dev use, but would need restructuring (e.g. denormalizing
  "liked by me" onto the post doc, or paginating harder) before any real
  user base
- Search is prefix-match only on `usernameLower` (Firestore has no native
  full-text search) — exact-prefix, not fuzzy/typo-tolerant

## Setup — step by step

### 1. Create a Firebase project (free Spark plan is fine)
https://console.firebase.google.com → Add project. Do **not** upgrade to
Blaze unless you specifically want MFA later.

### 2. Enable services in the Firebase Console
- Authentication → Sign-in method → enable **Email/Password**
- Firestore Database → Create database (start in production mode)
- Storage → Get started

### 3. Install FlutterFire CLI and link this project
```bash
dart pub global activate flutterfire_cli
export PATH="$PATH:$HOME/.pub-cache/bin"
flutterfire configure
```
Pick your Firebase project, select Android (+ web if wanted). This
overwrites `lib/firebase_options.dart` with your real project's keys.

### 4. Install Firebase CLI (for deploying rules + hosting)
```bash
pkg install nodejs -y
npm install -g firebase-tools
firebase login --no-localhost
```

### 5. Get dependencies
```bash
cd ~/insta_clone
flutter pub get
```

### 6. Deploy security rules (this is your "backend")
```bash
firebase deploy --only firestore:rules,firestore:indexes,storage:rules
```

### 7. Run the app
```bash
flutter run -d web-server --web-port 8080
# or, after fixing adb for a physical device:
flutter run
```

### 8. (Optional) Deploy as a web app with security headers
```bash
flutter build web
firebase deploy --only hosting
```

## Project structure
```
lib/
  main.dart                        -> Firebase init + AuthGate (login/feed router)
  firebase_options.dart            -> PLACEHOLDER, regenerate with flutterfire configure
  models/
    post.dart                      -> Post + Story model classes
    user_model.dart                -> AppUser model (includes usernameLower for search)
  services/
    auth_service.dart               -> signup/login/logout/reset (MFA methods unused on free plan)
    firestore_service.dart          -> profile, follow system, posts, likes, saves,
                                       comments, stories, DMs, user search
  screens/
    login_screen.dart / signup_screen.dart
    mfa_verify_screen.dart          -> dormant unless you upgrade to Blaze + re-enable MFA
    feed_screen.dart                -> real-time feed + real stories row + like/save wiring
    story_viewer_screen.dart        -> full-screen story playback with progress bars
    comments_screen.dart            -> glass bottom sheet, live comment stream
    post_detail_screen.dart         -> full post view opened from the profile grid
    inbox_screen.dart / chat_screen.dart -> 1:1 messages list + live chat
    search_screen.dart              -> username search
    profile_screen.dart / followers_following_screen.dart / edit_profile_screen.dart
    settings_screen.dart            -> email verification, password reset, logout
    create_post_screen.dart         -> image picker + upload + caption
  widgets/
    clay_container.dart / glass_container.dart / post_card.dart
firestore.rules / storage.rules     -> your access-control backend
firebase.json                       -> hosting security headers + rules refs
firestore.indexes.json              -> composite indexes for profile posts,
                                       inbox and message queries; deploy with rules
```
