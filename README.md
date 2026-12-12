# certifications

Frontend Web Application for Asodya Certifications.

## Overview

`certifications` is a modern, responsive Flutter web application designed for comprehensive study management, AI-assisted exam preparation, quiz taking, interactive score analytics, and certification tracking.

## Key Features

- **Intuitive Study Hub**: Responsive landing page, interactive dashboard, and study progress tracking.
- **Quiz Wizard & Exam Runner**: Interactive question rendering, multiple-choice / scenario evaluations, and dynamic scoring reports.
- **Automatic Client Telemetry**: `ClientTelemetryService` capturing uncaught `FlutterError` and `PlatformDispatcher` exceptions with rate-throttled forwarding to the centralized telemetry gateway.
- **Clean Production Versioning**: Embedded deployment version and timestamp indicator adhering to Bangkok local time (`Asia/Bangkok`).
- **Monochrome & High-Contrast UX**: Premium, accessible UI design with full localization support.

## Architecture & Tech Stack

- **Framework**: Flutter 3.x (Web target with CanvasKit / HTML renderers)
- **State Management & Routing**: Provider / GoRouter
- **Hosting & CDN**: Cloudflare Pages (`certifications.asodya.com`)

## Getting Started

### Prerequisites

- Flutter SDK (stable channel)
- Chrome / Chromium for web testing

### Installation & Run

```bash
git clone git@github.com:wilsonborba/certifications.git
cd certifications

flutter pub get
flutter run -d chrome --web-port 8080
```

### Building for Production

```bash
flutter build web --release --no-tree-shake-icons
```

## Quiz drafts and answer disclosure

The single **Create quiz** entry offers AI, manual and hybrid composition. Saving or reusing questions keeps a draft. **Finish quiz** freezes its questions and answers while preserving its current visibility. Publishing is a separate explicit action; publishing an already Active quiz changes visibility without changing its frozen title, tags or questions.

The UI reads `quiz_lifecycle`, `quiz_version_id`, `can_edit`, `can_finalize`, `can_adopt_draft`, `can_publish` and `answer_knowledge_known` from the owner-authorized Study response. Missing capabilities never enable editing. `Study.status` remains the retention state and does not determine editability.

Composition uses only `GET /studies/{id}/questions?view=preview`. Adding a visual needs question identity/revision, without reading its key. An explicit Edit first warns an account that does not already know the answers, then calls the revisioned `POST /studies/{id}/questions/{question_id}/answer-reveal` with practice-only acknowledgement. The server records that irreversible eligibility change before returning the selected answer-bearing question. Canceling performs no reveal request. Normal completed-attempt review does not use this endpoint.

Opening a route or reloading performs no adoption, finalization or attempt creation. AI assessment completion offers an explicit Finish confirmation followed by the ordinary Start consent screen; authoring and hybrid composition continue the neutral draft. Eligible historical drafts require explicit adoption. Active quizzes offer Take/Resume and keep composition read-only.

Deploy the matching API lifecycle capabilities and migrations before this frontend. The neutral-preview producer must also be present; the client never falls back to an answer-bearing list. Actual Android/Linux and browser feature acceptance belongs to the release receipt, separately from widget and mock-transport tests.

## Attempt reference images

Ongoing/resumed attempts and permitted results render the neutral visual references from their saved question versions. Images are fetched only from the authenticated `/attempts/{attempt_id}/question_versions/{question_version_id}/visuals/{visual_id}` route. The frontend does not use author routes, arbitrary image URLs or the latest author version.

PNG downloads reject redirects, stop above 4 MiB, enforce 4096x4096 dimensions and cancel when their question leaves the screen. One reference loads at a time, with loading/error/retry and keyboard-accessible enlargement. Cached image providers are evicted when the reference changes or its view is disposed. Actual native/browser acceptance remains part of the release receipt.

## Installed applications

Android supports phones and tablets on Android 7.0 or newer. Linux packages target x64 desktops with GTK 3 and libsecret. Sign-in opens the system browser. Compare the four-character match code, approve the sign-in, then select **Finish sign in** in the app. Sessions and unfinished sign-ins use OS secure storage. Linux needs an unlocked Secret Service keyring. The app never stores credentials in draft files.

Build the web release before native delivery. Android release signing requires these private environment settings: `CERTIFICATIONS_RELEASE_KEYSTORE_PATH`, `CERTIFICATIONS_RELEASE_KEYSTORE_PASSWORD`, `CERTIFICATIONS_RELEASE_KEY_ALIAS`, and `CERTIFICATIONS_RELEASE_KEY_PASSWORD`. Keep them in a private signing-catalog `.env` outside the checkout; do not put values in command arguments. The frontend’s tracked `.env` contains only the existing app-context configuration and must never receive signing credentials. Release builds have no debug signing fallback.

```bash
scripts/build_native_app.sh linux
scripts/package_linux_app.sh
scripts/build_native_app.sh android
scripts/package_android_app.sh
```

Packages and `SHA256SUMS` default to ignored `.cache/dist`. Linux archives include `install.sh`; extract the archive and run that script from its folder. The download page at `/downloads/` reads approved release metadata from the API. It offers downloads only after the backend exposes a verified active release.

## Changelog & Releases

Changelogs are managed with [git-cliff](https://git-cliff.org).

```bash
git cliff -o CHANGELOG.md --tag <tag>
```

## License

Proprietary © Asodya. All rights reserved.
