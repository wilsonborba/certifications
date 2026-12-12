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
