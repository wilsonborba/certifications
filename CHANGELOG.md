# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).


## [2.8.0] - 2026-12-27

### Features

- *(ui)* Upgrade `asodya_ui` to `v0.6.0` and enforce `AS3.CHROME.MATRIX.01` responsive top-bar and drawer rules across public and workspace shells
- *(logos)* Synchronize the locked Certifications L1 Extruded Cube mark across Web, Android, iOS, macOS, Windows, and bundled brand assets

## [2.7.0] - 2026-12-27

### Features

- *(ui)* Upgrade `asodya_ui` to `v0.5.0`, adopt locked L1 Extruded Asodya Cube certifications icons, expose separate `AsodyaLanguageSelector` (`EN` / `PT` / `TH`) and Sun/Moon `AsodyaThemeToggle` controls on desktop bars, and set canonical `288px` responsive drawer controls

### Bug Fixes

- *(auth)* Capture `Uri.base` before `setUrlStrategy` so `/sync?auth_exchange_token=...` is preserved on initial web load (`AS3.SSO.CALLBACK.01`)
- *(config)* Replace hardcoded LAN fallback URLs with `127.0.0.1` and remove internal tracking reference from `REPORTS_PREVIEW.md`

### Refactor

- *(ui)* Apply `AS3.LAWS.v1` restraint across landing cards, catalog, study dashboard, quiz creation, authoring, certificates, and onboarding views while keeping the moving gradient landing background intact

## [2.6.0] - 2026-12-26

### Features

- *(v3)* Refactor Certifications dashboard to asodya_ui v3 ([`d3db8e6`](https://github.com/wilsonborba/certifications/commit/d3db8e6e4226f7bc4d19c06ce0ee34605357ed5d))

### Bug Fixes

- *(v3)* Pin asodya_ui v0.1.0, resolve consent collision, and enforce DDD boundaries ([`d4c8dca`](https://github.com/wilsonborba/certifications/commit/d4c8dcaf29ea835fc577fc97dd398fb619f45c6d))

### Other Changes

- Merge pull request #87 from wilsonborba/feature/86-v3-dashboard-refactor

feat(v3): refactor Certifications dashboard to asodya_ui v3, apply locked icon, and wire ecosystem links ([`d0d7317`](https://github.com/wilsonborba/certifications/commit/d0d7317477f503e0cc9198b22e9569185acdc037))

### Miscellaneous Tasks

- *(gitflow)* Synchronize development with v2.5.3 ([`a58e9db`](https://github.com/wilsonborba/certifications/commit/a58e9db480e556377e8f17795e178809102ea7ce))
- *(gitflow)* Synchronize feature line with v2.5.3 ([`5013142`](https://github.com/wilsonborba/certifications/commit/50131423c7a921dc3834005ffbe14d17073e0b6b))
- *(gitflow)* Merge feature/main into development for v2.6.0 ([`ff27c70`](https://github.com/wilsonborba/certifications/commit/ff27c701dae238220292778a127bf6d38bbaf1f1))

## [2.5.3] - 2026-12-24

- Add desktop update checks to the installed Linux and macOS workspace toolbar. Linux uses the verified installer and macOS offers the official development ZIP.

## [2.5.2] - 2026-12-20

### Version metadata and footer

- Emit ISO-8601 `+07:00` `deployed_at` in `build/web/version.json` during production web deploys while preserving Flutter string fields (`app_name`, `version`, `build_number`, `package_name`).
- Pass `BUILD_NUMBER` alongside `BUILD_NAME` and `BUILD_TIMESTAMP` (ICT `+07:00`) to `flutter build web`.
- Remove the `Build ` prefix from `BoardingFooter` so the footer renders `v{version} · YYYY-MM-DD HH:mm:ss ICT` with no label prefix.

## [2.5.1] - 2026-12-20

### Downloads and Apple CI

- Load Mac, iPhone, and iPad release metadata (version, size, SHA-256, and download URL) dynamically from `/apps/certifications/v1/downloads/{platform}` in `web/downloads/index.html`, removing hardcoded `2.4.0` values and deduplicating the `ios` fetch across iPhone and iPad cards.
- Update `.github/workflows/apple-native.yml` to install `jsdom` under `.cache/jsdom` and run `scripts/tests/apple_download_page_test.cjs` instead of the removed `apple_channels_test.cjs`.
- Update `scripts/tests/apple_download_page_test.cjs` to validate all four dynamic platform fetches and assert no hardcoded `2.4.0` metadata remains.

## [2.5.0] - 2026-12-20

### API routes and frontend paths

- Remove `/me/` from operational Certifications API callers (`GET /apps/certifications/v1/certificates`, unified `GET /apps/certifications/v1/quizzes/:quiz_id/statistics`). Keep `GET/PUT /me/identity`.
- Remove `/me/` from Reports API callers (`GET /apps/reports/v1/projects/:project/reports?readable=true`, `DELETE /apps/reports/v1/render_jobs/:job_id?confirmed=true`). Keep `GET /apps/reports/v1/me` viewer identity check.
- Remove unused `CertificationsApiClient.getMyStatistics()` calling `/me/statistics`.
- Move the owned quiz statistics frontend route from `/v1/me/quizzes/:quiz_id/statistics` to `/v1/studies/quizzes/:quiz_id/statistics` to avoid colliding with public quiz statistics.
- Update matching unit and widget tests, including a `DELETE /render_jobs/:id` test.

## [2.4.4] - 2026-12-16

### Downloads

- Present one direct gateway download for macOS, iPhone and iPad in English, Portuguese and Thai, including initial HTML.
- Remove duplicate Apple channel options and status placeholders. Keep installation help secondary and preserve Linux archive/CLI and Android phone/tablet downloads.

## [2.4.3] - Unreleased

### Public platform copy

- Use a platform-neutral Home download action in English, Portuguese and Thai so Apple manual downloads are included.
- Align the downloads introduction, including its initial HTML, with the actual platform and installation-method choices. Remove obsolete overridden availability copy; preserve separate official and manual Apple channels.

## [2.4.2] - Unreleased

### Manual Apple installation

- Offer the reviewed Mac development ZIP and universal device IPA separately from official notarized, App Store and TestFlight channels.
- Use only fixed gateway file routes after verifying public HEAD size and SHA-256, with retry when a file is unavailable.
- Add English, Portuguese and Thai installation help for Mac and user-side AltServer signing on iPhone/iPad, including computer/USB, own Apple ID, device prompts and seven-day free-account renewal.
- Label the Mac build as not notarized and physical IPA installation as not yet exercised. Preserve native build pins.

## [2.4.1] - Unreleased

### Web downloads

- Show separate iPhone (iOS) and iPad (iPadOS) download entries in English, Portuguese and Thai, alongside Android, Linux and Mac.
- Use the same verified universal iOS installation channel for both devices when available, with honest unavailable/error states and browser alternatives otherwise.
- Preserve the existing responsive downloads layout and landing navigation. Native release artifacts remain unchanged.

## [2.4.0] - Unreleased

### Apple native delivery

- Prepare macOS, iPhone and iPad application identity, native sign-in platform values, secure-storage entitlements and prepared-study receivers.
- Add pinned hosted Apple builds, unsigned device QA artifacts, universal binary checks and native startup/OS Keychain smoke checks.
- Use the macOS login Keychain for ordinary desktop builds, preserving readable entitled sessions and preventing old-session restoration after logout.
- Keep unsigned and simulator packages separate from approved public install channels. Signed distribution and universal-link association require verified release configuration.

## [2.3.2] - 2026-12-13

### Visual contrast and layout polish

- Allow two-line wrapping on desktop sidebar navigation labels so Portuguese items such as `Histórico de tentativas` and `Explorar questionários` render without clipping.
- Soften the active collapsed sidebar icon container (`primary` 12% tint with 28% border) so the active icon keeps high contrast in light and dark modes.
- Set explicit `onSecondaryContainer` foreground contrast and bold weight on the selected language pill inside `SidebarAccountPanel`.
- Harmonize the expanded `Questões` mini-stat tile tint (`primary` 8% fill and 24% border) to match the calm visual weight of the neighboring study stat tiles.

## [2.3.1] - 2026-12-13

### Studies management UX

- Parse batched study summary counts (`source_count`, `question_count`, `ai_question_count`, `creator_question_count`, `attempt_count`) and compute effective study status so draft quizzes display as Draft rather than Active.
- Remove the Expired filter chip from the Studies status bar, keeping All statuses, Draft, and Active with semantic blue and emerald highlights.
- Style Studies status badges, card icons, and primary action buttons with semantic blue (Draft and Generating), emerald (Active), and amber (Resume attempt and Practice mode) accents.
- Replace the Quick info popup dialog with a smooth inline expandable card chevron displaying structured mini-stat tiles (Files, Questions with AI/Creator breakdown, Attempts, Certificate eligibility, and Updated date) and remove redundant duplicate actions from the overflow menu.

### Collapsible sidebar and inline account menu

- Persist desktop sidebar collapse state in `AppPreferences` and animate the left sidebar smoothly between 240px and 72px with tooltipped icon rail controls.
- Replace the overflowing sidebar account flyout with an inline expandable `SidebarAccountPanel` strictly constrained inside the sidebar and mobile drawer wall, keeping keyboard Escape, outside-tap, and Android nested Back dismissal intact.
- Keep the Studies sidebar item active on `/v1/studies/:study_id/public-questions` and widen the desktop Public Question Picker language dropdown to 220px so Portuguese labels render without truncation.

## [2.3.0] - 2026-12-13

### Quiz composition and public question reuse

- Separate Compose quiz and Reuse public questions into two full-width screens. Add route `/v1/studies/:study_id/public-questions` with debounced search, language and origin filters, responsive multi-column cards, real pagination, and a persistent selection action bar.
- Show an answer-disclosure warning before Edit, Add manual question, and Import CSV on undisclosed drafts, with a persistent checkbox to stop showing the warning while still sending explicit practice-only confirmation on reveal.
- Hide the Edit button on immutable reused public questions and display a neutral read-only badge instead.

### Model-generated visuals

- Remove the manual Asodya Reports project and dataset picker from Compose quiz.
- Upgrade `reports_view` to `^0.3.0` and render structured `visual_spec` charts, tables, and directed diagrams natively across Compose quiz, Quiz attempt, and Attempt results with full-size enlargement and safe table fallback.

### Attempt and results review layout

- Widen desktop workspace, composition, attempt, and results layouts with balanced semantic colors across light and dark themes.
- Localize the default attempt monitoring notice in English, Portuguese, and Thai, and show visuals alongside choices in a two-column layout on wide desktops.
- Separate the Attempt results score summary and certificate card, space the breakdown metric cards into a horizontal grid with gutters, color-code answer feedback, and frame explanations in spaced callout panels.

## [2.2.2] - 2026-12-13

### Reports authoring preview

- Open the selected authorized dataset in the ordinary Reports application with its current language, theme and filters.
- Offer a compact public preview only after validating the official public embed descriptor. Keep private data in the authenticated Reports application and saved quiz visuals as immutable images.

## [2.2.1] - 2026-12-12

### Web reference rendering

- Display authenticated attempt reference PNGs through the browser image surface after bounded byte validation, fixing blank Firefox/CanvasKit previews and enlarged images.
- Revoke private blob URLs and evict image providers when the reference changes or closes. Keep native reference rendering unchanged.

## [2.2.0] - 2026-12-12

### Quiz creation and lifecycle

- Start from one Create quiz entry with AI, manual and hybrid methods. Saving questions keeps an editable draft; explicitly finishing freezes its content without publishing it.
- Confirm before revealing a draft answer key. The server records practice-only eligibility before returning the selected answer, while blind composition, reuse and visual additions remain answer-neutral.
- Respect authoritative edit, adoption, finish and publication permissions. Active quizzes offer Take/Resume, and obsolete failed generation history no longer hides a finished quiz or saved attempt.
- Preserve assessment intent through explicit Finish-and-take and ordinary Start consent, with no automatic attempt creation or author payload. Explain known-answer certificate denials while retaining existing issued certificates.

### Reports and attempt references

- Allow slower Reports discovery and dataset reads to finish, keep pending search responsive, and ignore stale results and selections.
- Show saved reference snapshots in ongoing/resumed attempts and permitted results using their immutable question versions. Add authenticated bounded PNG reads, loading/error/retry, accessible enlargement and responsive reference navigation.

### Installed applications

- Ship the same draft, reference and continuation behavior on signed Android and packaged Linux applications, preserving native session and prepared-study handoff support.

## [2.1.5] - 2026-12-12

### Question composition and reuse

- Keep saved question previews free of answer keys. Load full editing content only after an explicit Edit action.
- Parse the real public-question catalog response, preserve immutable selections, and prevent stale search responses from replacing newer results.

### Reports visuals

- Search readable reports within a chosen project, with paging, language and data filters.
- Choose a published chart, card or table template and map its fields, including datasets without an existing visual binding.
- Preserve authoritative labels, units, filters and data when saving a fixed question image. Link its authorized dataset to the study before preparation.
- Render complete static tables and reject visual layouts that would silently omit selected data. Keep the same image and job when retrying an uncertain upload.

### Native study handoff

- Open saved study links in Android and Linux at startup or while the app runs. Recheck ownership and retain the requested study through ordinary sign-in.
- Continue existing progress or an assessment without opening answer lists or creating a duplicate generation. Preserve current work when another study arrives.
- Resolve older prepared-study links through the same read-only continuation and preserve Linux update restart validation.

## [2.1.4] - 2026-12-12

### Navigation

- Dismiss the Android avatar flyout before its navigation drawer on system or predictive Back, without leaving the current page.
- Center public desktop navigation and order visitor actions as Language, Theme, Sign up and Log in; signed-in visitors use Language, Theme and their account avatar, with Dashboard inside its menu.
- Keep the authenticated workspace brand aligned to the leading edge across widths and platform themes.

### Study preparation

- Fit the four wizard stages naturally on desktop, with one vertical scroll for longer content and readable stage navigation on narrow screens or enlarged text.
- Open the optional Reports source chooser on request and remove the empty local-file strip from prepared-only studies.
- Explain optional structural source checks, distinguish upload/preparation from inspection, and provide cancellation, timeout, partial-failure and retry states while preserving selections. Generation can start without running a check.

### Generation feedback

- Distinguish unusable output and confirmed provider failure from an unknown generation outcome, and say when no quiz was created.
- Offer a return to the originating study for confirmed failures while preserving authoring intent; do not automatically replay an uncertain generation request.
- Let an explicit Generate action start a fresh request after a confirmed terminal provider failure, with a new idempotency key and the saved source/settings. Preserve existing successful and unknown outcomes across devices without starting on reload.

### Linux

- Check and install verified Linux updates from the account avatar, with actual byte progress and English, Portuguese and Thai status messages.
- Coordinate the command-line installer and in-app updater, reject version/build downgrades, recover interrupted replacements and retain the previous installation if restart fails.
- Preserve the existing user profile and sign-in when restarting the installed application.

## [2.1.3] - 2026-12-12

### 🐛 Bug Fixes

- *(navigation)* Use reference-aligned public and avatar menus (#51) ([`bbafbc0`](https://github.com/wilsonborba/certifications/commit/bbafbc00ecfa8116e51d127149dda23a3b274a2f))
## [2.1.2] - 2026-12-12

### Linux

- Resolve bundled Flutter plugins and PDFium relative to their installed library directory instead of the build machine.
- Check bundled siblings in the installer's local preflight and name genuinely missing system libraries without a traceback.
- Web and Android remain on verified version 2.1.1 build 6.

## [2.1.1] - 2026-12-12

### 🐛 Bug Fixes

- *(web)* Preserve browser forward history across named navigation (#51) ([`be4b226`](https://github.com/wilsonborba/certifications/commit/be4b226d6b7f265b9edeaff159cdca5370e435e9))
- Navigate to published quiz after author confirmation ([`86e1fd5`](https://github.com/wilsonborba/certifications/commit/86e1fd54eb547a955e6e854bf404ff5ad9885edd))
- Keep web navigation delegate in App compilation library ([`0bc05f9`](https://github.com/wilsonborba/certifications/commit/0bc05f99833fda73351956a4cd229b0c2f44929c))
- *(linux)* Accept private group writable install directories (#65) ([`4060faa`](https://github.com/wilsonborba/certifications/commit/4060faa5b77ba2ba73c65b093e2b4f652e30e178))
- *(certificates)* Restore issued records by saved attempt on reload (#59) ([`e468b03`](https://github.com/wilsonborba/certifications/commit/e468b03c437a9ffe90d375894f1e5397807587b6))

### ⚙️ Miscellaneous Tasks

- *(gitflow)* Synchronize v2.1.0 into development ([`0ea1aa7`](https://github.com/wilsonborba/certifications/commit/0ea1aa77b77de665565cb7beff2123e125928be4))
- *(gitflow)* Synchronize v2.1.0 into feature/main ([`41a5247`](https://github.com/wilsonborba/certifications/commit/41a52475e75dd2935fcc4868d1a468cdfa7aef2d))
- *(release)* Set web history correction v2.1.1 build 6 ([`ef7b402`](https://github.com/wilsonborba/certifications/commit/ef7b402bf6afc1980f91e72f49e19948a07780ca))
- *(gitflow)* Integrate verified web history fix ([`231ed70`](https://github.com/wilsonborba/certifications/commit/231ed70b29b2874bf69b135fab0b7a366abb7ba8))
- *(gitflow)* Promote browser history correction ([`8581b3e`](https://github.com/wilsonborba/certifications/commit/8581b3e0742587c6997e03b03e0f9518d996bb28))
- *(release)* Prepare Certifications web v2.1.1 ([`b03e82c`](https://github.com/wilsonborba/certifications/commit/b03e82c042c02616f45dd02b39c420b30d2cf7c0))
- *(gitflow)* Integrate certificate reload, publication and Linux installer corrections ([`d1ca2d3`](https://github.com/wilsonborba/certifications/commit/d1ca2d384541573fc96734def6f6489743302152))
- *(gitflow)* Promote final cross-platform correction ([`ea62db3`](https://github.com/wilsonborba/certifications/commit/ea62db3e6fa6e46b126e56d64a65391147aae126))
- *(release)* Integrate final owner feedback for v2.1.1 ([`741d5a0`](https://github.com/wilsonborba/certifications/commit/741d5a0a2aeff68d98f5fee6a8b0ed85f1e9648b))
## [2.1.0] - 2026-12-12

### 🚀 Features

- *(shell)* Establish authenticated workspace and trusted session identity (#51) ([`c7f2b21`](https://github.com/wilsonborba/certifications/commit/c7f2b215b6fd25608d253862bb43e9fd0d5fedfe))
- *(studies)* Expose durable latest generation and launch intent (#58) ([`757b952`](https://github.com/wilsonborba/certifications/commit/757b952e47e89009bddfa3dbb55c035b18387f71))
- *(install)* Verify active Linux releases and add platform guidance (#65) ([`4721a47`](https://github.com/wilsonborba/certifications/commit/4721a47f0e93f46b36b363d0011029b9bcb0487f))

### 🐛 Bug Fixes

- *(header)* Prevent tablet navigation overflow (#68) ([`cfa5e3a`](https://github.com/wilsonborba/certifications/commit/cfa5e3aae6f77923cb10dd9834f3a190a53d8490))
- *(auth)* Fence session identity and preserve canonical login destinations (#51) ([`85dbe3f`](https://github.com/wilsonborba/certifications/commit/85dbe3faa46a162637f5701789194c957d0815a0))
- *(workflow)* Separate assessment completion from author review (#55) ([`2ac59cd`](https://github.com/wilsonborba/certifications/commit/2ac59cd9b94fb2d363f4c3cdb1643e1343cf92cc))
- *(routes)* Unify workspace and visitor entrypoints (#51) ([`9e1fefc`](https://github.com/wilsonborba/certifications/commit/9e1fefc6fd4b984c76b8d80d89482515a80cb8cd))
- *(i18n)* Complete corrective workspace action labels (#58) ([`ec6d645`](https://github.com/wilsonborba/certifications/commit/ec6d6456f3642eb790aaf287c924868daf394f43))
- *(workspaces)* Separate studies, activity and issued certificates (#58) ([`50f5903`](https://github.com/wilsonborba/certifications/commit/50f5903bbb3dd3cedc4e250436740c407bc374fc))
- *(workspaces)* Defer result and statistics drawers to route shell (#58) ([`e12c108`](https://github.com/wilsonborba/certifications/commit/e12c108304e15c1161b3fb4f8c0605916d8b0797))
- *(i18n)* Clarify certificate requests and workspace introduction (#59) ([`9f1bd10`](https://github.com/wilsonborba/certifications/commit/9f1bd10b4bf0f9d791d287084bec78afdef1af01))
- *(history)* Preserve filters and recover failed workspace reads (#58) ([`dc9fdd2`](https://github.com/wilsonborba/certifications/commit/dc9fdd23fd16eb80cefb129f0f4959eaa8f8dae0))
- *(certificates)* Check eligibility before holder confirmation (#59) ([`aa6e5d9`](https://github.com/wilsonborba/certifications/commit/aa6e5d9c43dd5087571a3729e5a5571949cc26e8))
- *(shell)* Preserve identity, retries and visible route titles (#51) ([`20a09ea`](https://github.com/wilsonborba/certifications/commit/20a09eae00d90de32fc1845194bc5e86577031a8))
- *(landing)* Put the study workflow and supported actions in the first viewport (#53) ([`5804381`](https://github.com/wilsonborba/certifications/commit/5804381f35eb03b0203bb9f3eb1948914817071f))
- *(workspaces)* Preserve continuation states and leaderboard retry (#58) ([`17ada1f`](https://github.com/wilsonborba/certifications/commit/17ada1f33707d4bad8d340d9dac7d2adacbcce14))
- *(nav)* Retain active sections and localized canonical page titles (#51) ([`6f413c3`](https://github.com/wilsonborba/certifications/commit/6f413c3c6bbc7b4fa0fea05c321dd8a77e0232fd))

### 📚 Documentation

- *(changelog)* Record corrective assessment workflow ([`e3fcfa6`](https://github.com/wilsonborba/certifications/commit/e3fcfa6fd2ca0e6bb6a72b4fb3cae4582689d4e5))

### 🎨 Styling

- *(routes)* Format canonical entry adapters (#51) ([`db5dbfe`](https://github.com/wilsonborba/certifications/commit/db5dbfe500a7ae10a1b0c1101e3fd6c59a4d0c68))
- *(auth)* Brace pending return-path guard (#51) ([`0a26259`](https://github.com/wilsonborba/certifications/commit/0a2625922f66eebae954305b46dbdfab03be91d5))

### 🧪 Testing

- *(workflow)* Cover durable assessment, manual entry and author continuation (#24) ([`0f6d896`](https://github.com/wilsonborba/certifications/commit/0f6d8964e9a077262bcac8bafa77f138231a3a67))
- *(certificates)* Expect one shared verification heading (#59) ([`5686eff`](https://github.com/wilsonborba/certifications/commit/5686eff5a44ad8cf6c90b468021acbdfaa8cc2e1))

### ⚙️ Miscellaneous Tasks

- *(gitflow)* Synchronize Certifications v2.0.0 into development ([`576aad4`](https://github.com/wilsonborba/certifications/commit/576aad4426ba52bb758dcdd06363afe39f56ba69))
- *(gitflow)* Synchronize Certifications v2.0.0 into feature/main ([`9a31f59`](https://github.com/wilsonborba/certifications/commit/9a31f596d683e39d85a9e62aeb16f4a923add7f8))
- *(release)* Prepare 2.0.1 header patch notes ([`eb89488`](https://github.com/wilsonborba/certifications/commit/eb89488281c4d3aa38659566bea2b2aaa48a2244))
- *(gitflow)* Integrate responsive tablet headers (#68) ([`ba4636d`](https://github.com/wilsonborba/certifications/commit/ba4636d2dc3ce94e675224b63a3bc95cd1614445))
- *(gitflow)* Promote the responsive header fix to development ([`467b62a`](https://github.com/wilsonborba/certifications/commit/467b62ae8d224137f78aaf87c72d5f3032ac5be2))
- *(review)* Assemble authenticated shell and workflow candidate ([`163f4c2`](https://github.com/wilsonborba/certifications/commit/163f4c2e162b89e76c1ef532ff816f48536a1088))
- *(release)* Set Certifications v2.1.0 build 5 ([`9813810`](https://github.com/wilsonborba/certifications/commit/98138105a7a6fa07a0f9247d7782343bfeeb7bab))
- *(gitflow)* Integrate reviewed v2 workspace and native delivery corrections ([`a360165`](https://github.com/wilsonborba/certifications/commit/a360165454c07259f8de56483704f284e1071399))
- *(gitflow)* Promote Certifications corrective delivery to development ([`5f225d3`](https://github.com/wilsonborba/certifications/commit/5f225d30bb83d39a8c198bc2d52bcbb1e9c41491))
- *(release)* Prepare Certifications v2.1.0 ([`b7b00fe`](https://github.com/wilsonborba/certifications/commit/b7b00febb5168b0ee60492058fa92fce8f773ea0))
- *(gitflow)* Integrate reviewed routing and final regression corrections ([`58c2f38`](https://github.com/wilsonborba/certifications/commit/58c2f38723edc946b50406e69ff9d87ad254a1c8))
- *(gitflow)* Promote final routing and verification corrections ([`f88239b`](https://github.com/wilsonborba/certifications/commit/f88239b2fa551807c40d930cbf4e66cb33005a03))
- *(release)* Synchronize final reviewed v2.1.0 candidate ([`4de1d1e`](https://github.com/wilsonborba/certifications/commit/4de1d1e505c57aa791a3e5e25cad6acca0af88a7))
- *(changelog)* Record final navigation verification ([`4694701`](https://github.com/wilsonborba/certifications/commit/46947013411e8e84aaa7a077fe276f6a79e24898))
- *(release)* Promote Certifications v2.1.0 to main ([`90a8e2e`](https://github.com/wilsonborba/certifications/commit/90a8e2e88a4bf9a7425c9f36603c19954b51fe3e))
## [2.0.0] - 2026-12-12

### 🚀 Features

- *(study)* Use account quota and report upload progress ([`963bf72`](https://github.com/wilsonborba/certifications/commit/963bf729622f1c969d5a1209fc811d2d76790c0b))
- Add selected source preparation flow (#54) ([`cfc1bf6`](https://github.com/wilsonborba/certifications/commit/cfc1bf6a9924986268b1e58d3bee8c540e16f1a0))
- Add Reports dataset sources to study wizard (#54) ([`e7f0d62`](https://github.com/wilsonborba/certifications/commit/e7f0d62a3fb180a819f9e9ad0282000750f43e85))
- Add generation progress screen (#55) ([`40fe5fd`](https://github.com/wilsonborba/certifications/commit/40fe5fd9b736e1fc3e1d50c51eb7702e271e8393))
- Model public question reuse contract (#56) ([`fe7e214`](https://github.com/wilsonborba/certifications/commit/fe7e21449f55ceca61d0d8f96a4f3eca48985584))
- Add Certifications question author review flow (#56) ([`05c3841`](https://github.com/wilsonborba/certifications/commit/05c3841378e2000ada17b7b1761c08611b55ed0f))
- *(quiz)* Add saved attempt flow (#57) ([`11d25d9`](https://github.com/wilsonborba/certifications/commit/11d25d97675557203c048ecd87b0563708850cf5))
- *(58)* Add results history and dashboard views ([`d7fd918`](https://github.com/wilsonborba/certifications/commit/d7fd918b0e9698ed75ad1f35d7ce469975325a5b))
- *(59)* Add holder confirmation and verification UI ([`fab39e9`](https://github.com/wilsonborba/certifications/commit/fab39e94eeddfbffb251a6701693f8bb63f61ba1))
- Connect saved attempt results and issuance ([`0135fd1`](https://github.com/wilsonborba/certifications/commit/0135fd1755bde03dcbf1deb48c36529bb390bd6a))
- Render score chart from Reports template ([`5effb21`](https://github.com/wilsonborba/certifications/commit/5effb211f2e74bc4d9bbd488a95d1eaf115318b7))
- *(58)* Complete reports and saved attempt UI paths ([`1c3f509`](https://github.com/wilsonborba/certifications/commit/1c3f5091ca2799f732d36e0f9125a7b88dd27f9f))
- Make creation history filters compact on phones ([`3df0b2f`](https://github.com/wilsonborba/certifications/commit/3df0b2fadc69c2ee63f582d8fc3f26a79c3046a6))
- *(certifications)* Show optional source inspection metadata ([`a2f70a5`](https://github.com/wilsonborba/certifications/commit/a2f70a59afe774268b87dd0fba9737fb1d16a3e1))
- *(history)* Show repeat attempt score context ([`26ad4d7`](https://github.com/wilsonborba/certifications/commit/26ad4d7f07f1648d465e4fa991ab484f3d3a5ea6))
- *(history)* Filter completed attempts on named route ([`46d40f6`](https://github.com/wilsonborba/certifications/commit/46d40f68f72118d0907e7364bb8c689f5a367202))
- *(selection)* Preserve file ranges across draft refresh ([`80f102f`](https://github.com/wilsonborba/certifications/commit/80f102fb44d6e43510cd4a670ee33951cde606c2))
- *(selection)* Apply and highlight selected text ranges ([`4cdb007`](https://github.com/wilsonborba/certifications/commit/4cdb0075f03494613a53d4e1808fac9fa82f0683))
- *(certifications)* Add legal document links to preferences ([`4d09095`](https://github.com/wilsonborba/certifications/commit/4d09095a8cfdfb7908d87b35a17c09fd12d9814b))
- *(release)* Integrate reviewed v2 frontend candidate ([`c1ae348`](https://github.com/wilsonborba/certifications/commit/c1ae348944f8df3c415cffd927bd22e091af32ec))
- *(certifications)* Render Reports visuals in authoring ([`0245052`](https://github.com/wilsonborba/certifications/commit/02450527bb8d0a10a7132f9776ee54d92ed68674))
- *(ui)* Redesign the Certifications landing, work in progress (#53) ([`41adeaa`](https://github.com/wilsonborba/certifications/commit/41adeaa6a8f31dedbff779edadea316c6f952676))
- *(ui)* White calm sections and a readable hero over the bubbles (#53) ([`4df5a18`](https://github.com/wilsonborba/certifications/commit/4df5a186286bf1134a60a0b9c65dc42f4780af99))
- *(landing)* Integrate responsive v2 landing review ([`7696565`](https://github.com/wilsonborba/certifications/commit/76965652e81dfa5145fc8eb5c84fdb8a6d3c5ea8))
- *(delivery)* Prepare native apps and metadata-backed downloads ([`b6b8c73`](https://github.com/wilsonborba/certifications/commit/b6b8c7380ff1a464c8f1b666d508683c94e68f5b))
- *(auth)* Persist installed sessions in OS secure storage ([`bbce664`](https://github.com/wilsonborba/certifications/commit/bbce6645aa8b05cd2c8981df4021ca5011849870))
- *(platforms)* Integrate native portability into web review candidate ([`256dae7`](https://github.com/wilsonborba/certifications/commit/256dae7f541e11530961f9f05d19b1c3c1143c6b))
- *(native)* Integrate verified Android and Linux delivery updates ([`b59521c`](https://github.com/wilsonborba/certifications/commit/b59521c691295dfe251d4fa9dda2607f8bf6d1c4))
- *(landing)* Expose platform downloads and retain prepared titles ([`756f52c`](https://github.com/wilsonborba/certifications/commit/756f52cfbe5703105e3bf30d08919c9d712e9c39))

### 🐛 Bug Fixes

- *(study)* Keep audio selection on whole source ([`ca1b48b`](https://github.com/wilsonborba/certifications/commit/ca1b48b5158ad857bf8abc1c9212b7acec57fa31))
- Resume generation jobs without duplicate starts (#55) ([`fce45a5`](https://github.com/wilsonborba/certifications/commit/fce45a51e9ad6a68f04ce810faf9efba9482f4f5))
- Reload statistics for the active locale ([`112c8ac`](https://github.com/wilsonborba/certifications/commit/112c8acb4dd8d5ef8372b59b171aa972fa385a8a))
- Render Reports charts and complete certificate UI states ([`698aeb5`](https://github.com/wilsonborba/certifications/commit/698aeb5e04b96f846a464ec0d0c62e40fac00b4d))
- Improve quiz statistics layout ([`c33a3bc`](https://github.com/wilsonborba/certifications/commit/c33a3bce7448f48885191226bb84ce24586009f5))
- Preserve responsive statistics navigation ([`bc1d3cd`](https://github.com/wilsonborba/certifications/commit/bc1d3cdc0dec6fb66e6f8fe32d425a1629fc367d))
- Bound expanded phone history filters ([`af9bc8c`](https://github.com/wilsonborba/certifications/commit/af9bc8ca637267173c044cd29f0ac7decc504f72))
- *(certifications)* Preserve history filters across keyboard resize ([`9bb7d8b`](https://github.com/wilsonborba/certifications/commit/9bb7d8b0dd70258958c237d805e3cf64accf6e4c))
- *(certificates)* Accept public QR verification route ([`7930d19`](https://github.com/wilsonborba/certifications/commit/7930d19ccc308d3caa1c3e90d4f804b88c252925))
- *(certificates)* Include year and time in verification dates ([`d8dd951`](https://github.com/wilsonborba/certifications/commit/d8dd951b3b096e031d56c4af5cc4e49c6208684c))
- *(certificates)* Localize verification activity details ([`e304ac7`](https://github.com/wilsonborba/certifications/commit/e304ac722c6744d8653ea28e12269de722c75a49))
- *(certificates)* Localize verification dates ([`2a991ff`](https://github.com/wilsonborba/certifications/commit/2a991ff510199046ced0b60d95991ea386773c3e))
- Keep missing result counts unavailable ([`23c1825`](https://github.com/wilsonborba/certifications/commit/23c1825bec6c183b0c370573ca9e729de3809447))
- *(certifications)* Guard generation refresh lifecycle ([`52d7cec`](https://github.com/wilsonborba/certifications/commit/52d7cecba795a1a269c00c6001d5d1c2ea5c7ec2))
- *(certifications)* Guard stale generation actions ([`c3d657d`](https://github.com/wilsonborba/certifications/commit/c3d657d015ae26922dc4e88a31a1d2a98568eee2))
- *(certifications)* Preserve question authoring data ([`2f76f38`](https://github.com/wilsonborba/certifications/commit/2f76f389c7575f44b5ee2edbe361392daed16b2f))
- *(certifications)* Guard attempt lifecycle and answers ([`24273ef`](https://github.com/wilsonborba/certifications/commit/24273efbd2fbd7c7d6e0a95d3682a317f75c224c))
- *(certifications)* Reuse pending study draft on start ([`6959abd`](https://github.com/wilsonborba/certifications/commit/6959abda35663c6d675f00798bf15ef2b203e4ef))
- *(certifications)* Match source selection canonicalization ([`205bca7`](https://github.com/wilsonborba/certifications/commit/205bca75c95e8abfc390ff533fdbd61014877769))
- *(certifications)* Reject invalid touching audio ranges ([`8664bdb`](https://github.com/wilsonborba/certifications/commit/8664bdbf676775424c4475c92d5fc6b6f5094495))
- *(certifications)* Localize attempt activity summary ([`68ff4c9`](https://github.com/wilsonborba/certifications/commit/68ff4c9f6a3c620923b9b1195aa9a5b8a931f95c))
- *(certifications)* Retain created draft after detail read failure ([`beb3fdd`](https://github.com/wilsonborba/certifications/commit/beb3fdd92476eba99ce63d18a469cc96fafdf157))
- *(dashboard)* Preserve history when legacy quiz list fails ([`3207727`](https://github.com/wilsonborba/certifications/commit/3207727994b5a3e70fd7a675a38910e9178321ff))
- *(dashboard)* Preserve attempt history with no studies ([`0bdd3cd`](https://github.com/wilsonborba/certifications/commit/0bdd3cd28e23c5425fd55cc7064d48cfb8560f79))
- *(layout)* Prevent localized certification overflow ([`f285c56`](https://github.com/wilsonborba/certifications/commit/f285c564e0fb4932a0f5d4e3abaee0d5df79548c))
- *(layout)* Wrap desktop navigation labels when needed ([`3501166`](https://github.com/wilsonborba/certifications/commit/3501166fcea7eabc9eedcbc3880e4606a34ca565))
- *(selection)* Retain metadata until source rebind ([`a60de12`](https://github.com/wilsonborba/certifications/commit/a60de124ecf6cf81e0ab8df9b638e852e1648c15))
- *(selection)* Replace transient text range on drag ([`5d2d2ad`](https://github.com/wilsonborba/certifications/commit/5d2d2ad546497cdb8125412553af01e2b18eeef4))
- *(selection)* Commit selected passages explicitly ([`603ed01`](https://github.com/wilsonborba/certifications/commit/603ed01c58c2a803858569158a88a0bc64c9388c))
- *(selection)* Describe explicit passage commit ([`74a65f4`](https://github.com/wilsonborba/certifications/commit/74a65f44d9381ac4c8623ffa28a6db1afaf99cff))
- *(certifications)* Expose legal links from desktop app bars ([`6edf512`](https://github.com/wilsonborba/certifications/commit/6edf512672206b6152e52541efbe7b276b81e870))
- *(certifications)* Add bundled emoji font fallback ([`9dbebf1`](https://github.com/wilsonborba/certifications/commit/9dbebf12086c7b342e0c97cd377fe7f715fdd2ff))
- *(certifications)* Use ASCII emoji font asset path ([`444ff8a`](https://github.com/wilsonborba/certifications/commit/444ff8ad2578806f7d1a067a6aa7431a2a9b5ee2))
- *(certifications)* Retry visual uploads with retained job and PNG ([`cd09e99`](https://github.com/wilsonborba/certifications/commit/cd09e99febabfa51cb3b8904268c67946cc043c1))
- *(certifications)* Credential default API transport ([`4a2b555`](https://github.com/wilsonborba/certifications/commit/4a2b5556db412d102a67d2b7ca2775ec0cd14a42))
- *(api)* Integrate credentialed typed transport and visual retries ([`e8782b0`](https://github.com/wilsonborba/certifications/commit/e8782b0f6465c814230c55d23840dcd9055dadd3))
- *(auth)* Resume prepared studies after sign in and refresh ([`8466850`](https://github.com/wilsonborba/certifications/commit/8466850312f7f4d23b1a22a825f7ac2db6a32e5a))
- *(routes)* Restore question review from persisted study URL ([`6e7ba12`](https://github.com/wilsonborba/certifications/commit/6e7ba12376c3b28ec00c648b7b2e6d08371a34ef))
- *(web)* Preserve review URLs and select supported test platforms ([`b5cb2b0`](https://github.com/wilsonborba/certifications/commit/b5cb2b08893180ca2274d70d5e7996d164492460))
- *(annotations)* Accept redeemed prepared study target URL ([`86105ec`](https://github.com/wilsonborba/certifications/commit/86105ec16c89c0cce7f7d1cd28f9d70770ad00cf))
- *(ui)* Landing facts from the release, app name, build label, topic pages (#53) ([`2fb134e`](https://github.com/wilsonborba/certifications/commit/2fb134eca32036ef9b45711fe18155cf2c5c528f))
- Remove cookie consent from landing branch ([`9b211e6`](https://github.com/wilsonborba/certifications/commit/9b211e679c0d46c4f4f8ab5b51238e6bb121840f))
- *(landing)* Retain approved cookie-free experience ([`42622b7`](https://github.com/wilsonborba/certifications/commit/42622b7f9e1e904e34405caf2afc8f7af0f94dec))
- *(auth)* Resume prepared studies after sign in and refresh ([`6ff5d57`](https://github.com/wilsonborba/certifications/commit/6ff5d5726ac2e4585b8c1657fae895855186ce85))
- *(routes)* Restore question review from persisted study URL ([`7a5f1bf`](https://github.com/wilsonborba/certifications/commit/7a5f1bf159da6902ca2a04bb02594e90751d9bfa))
- *(web)* Preserve review URLs and select supported test platforms ([`225dfdb`](https://github.com/wilsonborba/certifications/commit/225dfdbda52a9deb281bb04e44e4f63e02b9c0f5))
- *(native)* Preserve draft writes and finish localized sign in ([`1f2a6db`](https://github.com/wilsonborba/certifications/commit/1f2a6dba573ce1b54e21e7d0db17afe339ada004))
- *(branding)* Retain Ubuntu navigation and v2 web identity ([`a598842`](https://github.com/wilsonborba/certifications/commit/a5988422cd8107ef6455aa73412ddd7edd2853c9))
- *(downloads)* Match the approved product theme and clear platform copy ([`35b0a71`](https://github.com/wilsonborba/certifications/commit/35b0a71a3e203e0569472d1c686dd7592ff65b43))
- *(downloads)* Align platform chooser with Certifications design ([`3e8b7e4`](https://github.com/wilsonborba/certifications/commit/3e8b7e49a50ac65c9116984b25ba794f947304b3))
- *(build)* Label native releases with the version and Bangkok build time ([`d4884e9`](https://github.com/wilsonborba/certifications/commit/d4884e9d7bce1770b515a97739ded5ffaccbe60a))
- *(deploy)* Guard preview targets and record release identity ([`91f305c`](https://github.com/wilsonborba/certifications/commit/91f305c271741b217f945026fce86ef4eb8d6024))
- *(build)* Accept the Flutter executable in bounded build units ([`eb45953`](https://github.com/wilsonborba/certifications/commit/eb459539ccd67f7e193e5855a7f8b5fdd6b1f24e))
- *(auth)* Serialize secure session changes across logout and sign in ([`8c31fe6`](https://github.com/wilsonborba/certifications/commit/8c31fe616a3ee817ca382927ec2a1582db60613f))
- *(auth)* Integrate serialized native session cleanup ([`1b1f9de`](https://github.com/wilsonborba/certifications/commit/1b1f9de348824379228182bb9e3e903da4f207ad))
- *(android)* Align the toolchain and require native plugin registration ([`7c51f0b`](https://github.com/wilsonborba/certifications/commit/7c51f0b3fc2f21e7f237b5b4506f02149650b3c6))
- *(android)* Replace the obsolete native PDF viewer plugin ([`246e9b9`](https://github.com/wilsonborba/certifications/commit/246e9b900e0907c5a3720eb52bd6db070aad6009))
- *(authoring)* Request authorized Reports sources and render server rows ([`0fc1c2a`](https://github.com/wilsonborba/certifications/commit/0fc1c2ae03e0f813f00922eec10b8273638c67c3))
- *(authoring)* Render authoritative Reports field metadata ([`dcd2b39`](https://github.com/wilsonborba/certifications/commit/dcd2b395362ca54160e0b0b61690a9de0c8bc05d))
- *(web)* Render the shared logo in a sized browser image ([`2c96699`](https://github.com/wilsonborba/certifications/commit/2c96699abf7f2f565dff0a8491fc96a570df6b7f))

### 💼 Other Changes

- Implement Certifications study source flow ([`dbc13c2`](https://github.com/wilsonborba/certifications/commit/dbc13c28869171e47a8df7213cd53fa9a43e95b3))
- Merge remote-tracking branch 'origin/feature/54-study-source-flow' into integration/54-59-saved-attempt-stack ([`b295036`](https://github.com/wilsonborba/certifications/commit/b295036b2e0978aaad2b0c63fd88cc124cf56851))
- Preserve study and generation routes (#55) ([`d2db17b`](https://github.com/wilsonborba/certifications/commit/d2db17bebd028fee69fb7ec071d1e283cc277823))
- Add public question reuse API hooks ([`ad5b77a`](https://github.com/wilsonborba/certifications/commit/ad5b77acb6f115e7e6710a76342580e571490fa2))
- Preserve durable generation flow (#56) ([`b5a1c98`](https://github.com/wilsonborba/certifications/commit/b5a1c98338770f379396c57625717ecf8691a375))
- Add durable attempt API hooks ([`1e9d48f`](https://github.com/wilsonborba/certifications/commit/1e9d48f1cf14b42a7c20c11148b9a6b8c8b654d6))
- Preserve attempt and generation routes (#57) ([`f4d0f7b`](https://github.com/wilsonborba/certifications/commit/f4d0f7b72b37b6912c534aade0236c7275cea441))
- Add public quiz statistics API hook ([`4414201`](https://github.com/wilsonborba/certifications/commit/441420117667dbca88f9e97f76fe6ac12259d6a3))
- Combine attempt results and generation routes (#58) ([`73eb4a0`](https://github.com/wilsonborba/certifications/commit/73eb4a0309d3a0977717a17b3b3639ba88463505))
- Add certificate verification API hooks ([`932b700`](https://github.com/wilsonborba/certifications/commit/932b700c3da673d6aa79050e1e45c8a780cc2581))
- Preserve certificate verification route (#59) ([`7676f16`](https://github.com/wilsonborba/certifications/commit/7676f16494c95449b68680dd9a94a03a4e9b836f))
- Add private quiz stats and created study history ([`5d9b0e2`](https://github.com/wilsonborba/certifications/commit/5d9b0e25eccef70e0b385ccb29c66a193a84488d))
- Use plain separators in created history range ([`d34c641`](https://github.com/wilsonborba/certifications/commit/d34c64162a064690fbd27051463986c907d798ef))
- Merge accepted cookie bar removal into certifications UI

# Conflicts:
#	CHANGELOG.md ([`e9405c4`](https://github.com/wilsonborba/certifications/commit/e9405c47a41736c5366ca4eca164445b87ed54b9))
- Align expanded certificate activity facts ([`febb78f`](https://github.com/wilsonborba/certifications/commit/febb78f73019c7169fae07aa62934347a9541762))
- Localize attempt review statistics values ([`6bb7b64`](https://github.com/wilsonborba/certifications/commit/6bb7b644bf4a980ca5fe27287236925c2049c059))
- Merge branch 'fix/57-attempt-lifecycle-activity' into review/54-59-coherent-candidate ([`f5539e8`](https://github.com/wilsonborba/certifications/commit/f5539e8ec856e48016ddebb26621a2ab34bf08c3))
- Merge branch 'fix/54-analysis-consumer' into review/54-59-coherent-candidate ([`93cd498`](https://github.com/wilsonborba/certifications/commit/93cd498530f27548ff802a0d09d64c33fa24941e))
- Merge branch 'fix/54-study-selection-contract' into feature/54-59-coherent-integration ([`4d4c3c1`](https://github.com/wilsonborba/certifications/commit/4d4c3c19d29fbbcc7e6463f74759d79708108928))
- Merge branch 'fix/54-study-selection-contract' into feature/54-59-coherent-integration ([`41eb66d`](https://github.com/wilsonborba/certifications/commit/41eb66d568f15fed50d8467375cafbad2b3ccb46))
- Merge branch 'fix/59-attempt-activity-localization' into feature/54-59-coherent-integration ([`98db2cd`](https://github.com/wilsonborba/certifications/commit/98db2cd449db1057ee54eaf5e205482774afd4ea))
- Merge branch 'fix/54-create-detail-retry' into feature/54-59-coherent-integration ([`344a4d3`](https://github.com/wilsonborba/certifications/commit/344a4d3e2bede22cbf62c4e764dfc18fe6a10922))
- Merge dashboard history recovery into coherent review candidate ([`e810334`](https://github.com/wilsonborba/certifications/commit/e8103349e40d2d2394147ca36aa5b155a43a6db0))
- Merge zero-study attempt history into coherent review candidate ([`aaa0942`](https://github.com/wilsonborba/certifications/commit/aaa09421a565ddb3fcc92f56890ada42d28c599d))
- Merge dashboard history follow-up into attempt metadata topic ([`1da5051`](https://github.com/wilsonborba/certifications/commit/1da50512bc4a356ee642dec4c0a6d62b5426cb41))
- Merge repeat-attempt metadata into coherent review candidate ([`8abb8bb`](https://github.com/wilsonborba/certifications/commit/8abb8bbdde88efa93185b5c93d36f47b1b40a99c))
- Merge repeat metadata fixture correction ([`9b99867`](https://github.com/wilsonborba/certifications/commit/9b99867971fa70740d3f0f7811c193796633d76d))
- Merge responsive app layout into V2 history work ([`6f70dfb`](https://github.com/wilsonborba/certifications/commit/6f70dfb97f859d3deff893577c8a3dcfe837902d))
- Merge completed-attempt filter into coherent V2 review ([`5fe67f4`](https://github.com/wilsonborba/certifications/commit/5fe67f4824caabfbd2ef6336a7951e6b453d963b))
- Merge commit '6edf512672206b6152e52541efbe7b276b81e870' into feature/54-59-coherent-final-review ([`ca102ea`](https://github.com/wilsonborba/certifications/commit/ca102ea1c3b9555fff3acc996680acae541517e3))
- Merge commit '122f5857fa52e3ade3c595e6ea1b3cf6449274b6' into feature/54-59-coherent-final-review ([`8fadb89`](https://github.com/wilsonborba/certifications/commit/8fadb897e5b90ad3ad59b4140e002cfe962f5df6))
- Merge commit 'e8782b0' into feature/65-native-delivery ([`68b661b`](https://github.com/wilsonborba/certifications/commit/68b661b4d306dcbc35e950127f89978da80a1cd4))

### 🚜 Refactor

- *(platform)* Isolate browser navigation and local storage ([`e050c7c`](https://github.com/wilsonborba/certifications/commit/e050c7c69ce5b49d59a37f249832f07b7f710b88))

### 📚 Documentation

- *(changelog)* Note saved attempt flow (#57) ([`dedab56`](https://github.com/wilsonborba/certifications/commit/dedab56762b5d0375284de0b1de090c70ede293f))
- *(changelog)* Regenerate unreleased entries ([`f87ea6a`](https://github.com/wilsonborba/certifications/commit/f87ea6a5a5f8fdfe06a9a45000ee23b14216e920))
- *(changelog)* Add #59 unreleased entry ([`1453f62`](https://github.com/wilsonborba/certifications/commit/1453f62698dec4bfea6ca37d036bc7ba06ef3ca5))
- *(changelog)* Add CertUI follow-up entry ([`c8457a9`](https://github.com/wilsonborba/certifications/commit/c8457a96c6b6677a847293eb4c4150d32f61ae29))
- Add issue 53 runtime review evidence ([`5ec1aa6`](https://github.com/wilsonborba/certifications/commit/5ec1aa694f862750a3424204eb6b055e9a492840))
- *(native)* Keep signing credentials outside the frontend checkout ([`7bfe73b`](https://github.com/wilsonborba/certifications/commit/7bfe73b0e9923ffd377c81adc0c9db8d05029955))
- *(native)* Keep private signing configuration outside the frontend ([`329b1ae`](https://github.com/wilsonborba/certifications/commit/329b1ae0bb091060bb13a9b257401bf229051048))
- *(native)* State the Flutter SDK Android minimum accurately ([`50fc9de`](https://github.com/wilsonborba/certifications/commit/50fc9de7d9815ba8645b20017cf7ffaa816a39db))

### 🎨 Styling

- Format certificate client and trim test import ([`6edbe16`](https://github.com/wilsonborba/certifications/commit/6edbe163141d9bffedbe0ab2f4cca1c045945ead))

### 🧪 Testing

- Verify public question reuse service (#56) ([`7e00ed8`](https://github.com/wilsonborba/certifications/commit/7e00ed8f050747441c97385c017127eeaaa738e8))
- Target certificate issue dialog actions ([`c77c7cb`](https://github.com/wilsonborba/certifications/commit/c77c7cb2be0d43e61bbe83fba4a43439ab66d55f))
- Set the phone history viewport ([`a630f49`](https://github.com/wilsonborba/certifications/commit/a630f495fd99d2f7f7cffda19c0fd52781af4c36))
- *(certificates)* Initialize locale data in app harnesses ([`802a221`](https://github.com/wilsonborba/certifications/commit/802a22107cf9102408dcd4adc143535fa3963fa6))
- Verify expanded history actions are reachable ([`b4bdad0`](https://github.com/wilsonborba/certifications/commit/b4bdad02c4fa2622e63a5bed30d3ccb96331f1de))
- *(history)* Use consistent repeat score fixtures ([`1685309`](https://github.com/wilsonborba/certifications/commit/1685309eefba32b6e544e1895d29808c2ba23928))
- *(certifications)* Update emoji font asset references ([`122f585`](https://github.com/wilsonborba/certifications/commit/122f5857fa52e3ade3c595e6ea1b3cf6449274b6))
- *(landing)* Run filesystem font checks on the VM ([`59feb5c`](https://github.com/wilsonborba/certifications/commit/59feb5c1e8a7f976a4511f2ddaaf086bd3afb23d))

### ⚙️ Miscellaneous Tasks

- *(gitflow)* Back-merge v1.0.1 into development ([`4b2ff59`](https://github.com/wilsonborba/certifications/commit/4b2ff59f31e8cf0fdcca293fdbd61cd499daae64))
- *(gitflow)* Sync v1.0.1 into feature/main ([`96146cc`](https://github.com/wilsonborba/certifications/commit/96146ccf12fa03ebf18db19c5b407ca089e8a285))
- Remove temporary review preview entrypoints ([`6f6f4af`](https://github.com/wilsonborba/certifications/commit/6f6f4afee73632e2c312ee38dc73a70adf4a37f7))
- *(web)* Resolve Flutter analysis deprecations ([`bf66ffc`](https://github.com/wilsonborba/certifications/commit/bf66ffc18632cb24530af188175c409ad1316378))
- *(changelog)* Record v2 frontend readiness changes ([`09b6a4f`](https://github.com/wilsonborba/certifications/commit/09b6a4fe35a37bb2edd113a523bdf89672470e5f))
- *(review)* Remove generated screenshots from project ([`6b30af1`](https://github.com/wilsonborba/certifications/commit/6b30af1dd3177de40e713a1ba89a603e36ef2a82))
- *(web)* Resolve Flutter analysis deprecations ([`a745bf5`](https://github.com/wilsonborba/certifications/commit/a745bf5f86bb38401114607416f887af49c69499))
- *(changelog)* Include landing and native delivery updates ([`bb57af3`](https://github.com/wilsonborba/certifications/commit/bb57af32f5bd5d86515684fd33e69e44f32306d1))
- *(native)* Retain versioned installed release build helper ([`35161ac`](https://github.com/wilsonborba/certifications/commit/35161acd659a5777a708248ae28c71969953eb97))
- *(changelog)* Record preview deployment checks ([`a05d31f`](https://github.com/wilsonborba/certifications/commit/a05d31f87e4d86d4f7b83982897be060b4683a4a))
- *(gitflow)* Integrate reviewed Certifications v2 web candidate (#60) ([`d228295`](https://github.com/wilsonborba/certifications/commit/d22829569a15e85b136de49f0b81cacdb448fb8e))
- *(changelog)* Include session cleanup safeguards ([`eb3a320`](https://github.com/wilsonborba/certifications/commit/eb3a320926ea6dba251468a27d1feb97a8ad03a6))
- *(gitflow)* Integrate verified native session correction (#60) ([`825b88f`](https://github.com/wilsonborba/certifications/commit/825b88f11ec16ce422483fb3ffa3a4757231f035))
- *(gitflow)* Integrate reviewed v2 features into development ([`03be495`](https://github.com/wilsonborba/certifications/commit/03be4955584babff023152ff8c8d4bc5e9655f96))
- *(gitflow)* Integrate reviewed Android toolchain and plugin checks (#65) ([`cff8bdf`](https://github.com/wilsonborba/certifications/commit/cff8bdfc0920113a474d398d27914ab0120dd339))
- *(gitflow)* Integrate Android packaging safeguards into development ([`ce97bc8`](https://github.com/wilsonborba/certifications/commit/ce97bc86825e3d42d172a0aa1a1bbc1744044b6b))
- *(gitflow)* Integrate verified Android PDF plugin compatibility (#65) ([`66467b7`](https://github.com/wilsonborba/certifications/commit/66467b753c59cb3fe96d9bd7ffaa6c7b36898f0d))
- *(gitflow)* Integrate user-authorized chart content (#67) ([`c8bafb0`](https://github.com/wilsonborba/certifications/commit/c8bafb052a610fdae3914a36ca302fec04260be2))
- *(gitflow)* Integrate source-based charts and native PDF compatibility ([`fdd023f`](https://github.com/wilsonborba/certifications/commit/fdd023f4685631044bb7d5d7b8d71b82cf6ac68f))
- *(gitflow)* Integrate authoritative chart fields (#67) ([`5248845`](https://github.com/wilsonborba/certifications/commit/52488452f9d0fd8925eb1ed9d860b73ac926d2f0))
- *(gitflow)* Integrate browser-verified brand logo (#66) ([`0d40f30`](https://github.com/wilsonborba/certifications/commit/0d40f307cf00010645a5cd6e51ba618cb710aff3))
- *(gitflow)* Promote verified chart and browser fixes ([`46011c5`](https://github.com/wilsonborba/certifications/commit/46011c5cf67ff6492ec13185554e620297082fd0))
- *(release)* Prepare Certifications v2.0.0 ([`2ea345f`](https://github.com/wilsonborba/certifications/commit/2ea345f62d384c61ef4a944e3d897d774221942a))
- *(release)* Promote Certifications v2.0.0 to main ([`beb931d`](https://github.com/wilsonborba/certifications/commit/beb931d5eb58742cdae72b4d386e8ee5cac08664))
## [1.0.1] - 2026-12-09

### 🚀 Features

- *(scripts)* Add automated app_prod_deploy.sh with Bangkok timestamp calculation ([`1aee089`](https://github.com/wilsonborba/certifications/commit/1aee08976cad856d94b60369e504d9e2d929b1eb))
- *(settings)* Standardize app_dev_run.sh and resolve dynamic app URL for development ([`db5c9c9`](https://github.com/wilsonborba/certifications/commit/db5c9c9409e08a676e0918189ab5bbdb04ed2832))
- *(core)* Add Area 10 routes, Area 11 API client, and screen_trail telemetry (#51) ([`a656d1d`](https://github.com/wilsonborba/certifications/commit/a656d1dd79c989fdf36e5eed0f48204c2bb299d5))
- *(ui)* Design system on Visa Nova tokens with Ubuntu Sans and optimized bubbles (#52) ([`2d7f07b`](https://github.com/wilsonborba/certifications/commit/2d7f07b61bcee5a60db832ab9c24832a551802a2))

### 🐛 Bug Fixes

- *(wizard)* Fix docx selection payload and detect docx page count ([`8c0b6db`](https://github.com/wilsonborba/certifications/commit/8c0b6dbd7a2bb70aad84b8233ec044bd26438c7f))
- *(deploy)* Handle eventual consistency 404 in deployment status polling ([`82127c8`](https://github.com/wilsonborba/certifications/commit/82127c82d2cac5e30404725604f399bf2fad41c4))
- Remove unlimited (Max) question count option ([`3561247`](https://github.com/wilsonborba/certifications/commit/35612475bc29aa93f35555252c46fe83cb1ad281))
- *(build)* Keep image below 4.11.0 for the web build (#61) ([`b0daad0`](https://github.com/wilsonborba/certifications/commit/b0daad08da8f39b417bc5b5579715e0ec0e1ab06))
- *(core)* Fix Area 12 privacy, ScreenTrailObserver, Area 11 routes, and pubspec.lock (#51) ([`4e3c23f`](https://github.com/wilsonborba/certifications/commit/4e3c23f57b248f5999147647c0aba8af9999098d))
- Remove cookie consent snackbar ([`64ba6e2`](https://github.com/wilsonborba/certifications/commit/64ba6e211c0d516c47e9fddafa97763004c0720f))
- *(ui)* Merge removal of acceptance bars (#62) ([`e4284b1`](https://github.com/wilsonborba/certifications/commit/e4284b1925499f69d547a1f5cfeaf212f7bbd10f))
- *(auth)* Send the application as app_id in the session exchange (#64) ([`d1aabc2`](https://github.com/wilsonborba/certifications/commit/d1aabc25d3812452a7d9275472dcca8bda0b36f0))
- *(build)* Keep image below 4.11.0 for the web build (#61) ([`984f4c3`](https://github.com/wilsonborba/certifications/commit/984f4c3ca73cc5f6276bb3d641b99cb898dee268))

### 💼 Other Changes

- Merge branch 'fix/docx-selection-payload' into feature/main ([`96002a4`](https://github.com/wilsonborba/certifications/commit/96002a44edcefc1487190ca3e4eb6afcac9f312d))
- Merge branch 'fix/remove-max-question-count' into feature/main ([`5e7920e`](https://github.com/wilsonborba/certifications/commit/5e7920ec5bf78447b853a4cfa8fe8b2c6de86e30))
- Keep image below 4.11.0 for the web build (#61) ([`3c40dcc`](https://github.com/wilsonborba/certifications/commit/3c40dcc12a26dd65ceffea292a7a2c22ecffcdb7))
- *(ui)* Optimized moving bubbles (#52) ([`956b96c`](https://github.com/wilsonborba/certifications/commit/956b96c24d2171b422473c3381cb8f4bbf2dea65))
- Merge feature/51-core into feature/main (#51) ([`f3c5292`](https://github.com/wilsonborba/certifications/commit/f3c5292cbd824558053ef7bf024712e21ab05bf0))
- Merge fix/51-sendback into feature/main (#51) ([`57b7fd1`](https://github.com/wilsonborba/certifications/commit/57b7fd18e594d70a9ccff739862fea30f43520ce))
- Merge remote-tracking branch 'origin/feature/main' into feature/52-design-system ([`3c31934`](https://github.com/wilsonborba/certifications/commit/3c319346f79438fdc876668510f1668c53ceacb5))
- Design system on Visa Nova tokens with Ubuntu Sans and optimized bubbles (#52) ([`14abd1f`](https://github.com/wilsonborba/certifications/commit/14abd1f4e605ec1a2b3811cf4bbc5a5ecc36046a))
- Merge branch 'feature/main' into development ([`2070b10`](https://github.com/wilsonborba/certifications/commit/2070b10a74e205b55f3fc52bd78110a0ad85667a))
- Merge branch 'feature/main' into development ([`97a767e`](https://github.com/wilsonborba/certifications/commit/97a767e89bbf95210fa5c3752df7070b5d2b2fa2))
- Merge branch 'feature/main' into development ([`594fab3`](https://github.com/wilsonborba/certifications/commit/594fab3eac3a8453e654c3a565e2d1582ed656aa))
- Merge branch 'feature/main' into development ([`c88f840`](https://github.com/wilsonborba/certifications/commit/c88f840651c07b104bef5a4ed7aef2aa8760bbd5))
- Merge branch 'feature/main' into development ([`bb5ebdf`](https://github.com/wilsonborba/certifications/commit/bb5ebdfc6b40287f75f0f942c35e2f3cfef90974))
- Merge branch 'feature/main' into development ([`26f45f1`](https://github.com/wilsonborba/certifications/commit/26f45f1aad12bba1c773384b9a804ecd01775c4d))
- Hotfix v1.0.1 into main ([`2078dcd`](https://github.com/wilsonborba/certifications/commit/2078dcd2fd1877be838e316e656ba51ed8ddbaa2))

### 🚜 Refactor

- *(telemetry)* Update client error reporting to /apps/api/v1/client-error ([`357cf02`](https://github.com/wilsonborba/certifications/commit/357cf02692e352355c39549421d98e927f353263))

### 📚 Documentation

- *(changelog)* Record acceptance bar removal (#62) ([`e4e0b14`](https://github.com/wilsonborba/certifications/commit/e4e0b14d119bf4d5ae6b71747b6d2f0af7745281))

### ⚙️ Miscellaneous Tasks

- *(release)* Sync release/v1.0.0 back to feature/main ([`689130b`](https://github.com/wilsonborba/certifications/commit/689130b27a11b02f5455f18ff6af556a7a619843))
- *(settings)* Dynamically resolve build timestamp from environment ([`02ad3f1`](https://github.com/wilsonborba/certifications/commit/02ad3f102d65a59649ea8fd654f5dfaac4ce560d))
- Remove deprecated legacy tokenized query parameter ([`d8e9cbc`](https://github.com/wilsonborba/certifications/commit/d8e9cbcbc1da3372c439699a3c5817f08ac3a567))
- *(release)* Sync release/v1.0.0 back to development ([`e514c97`](https://github.com/wilsonborba/certifications/commit/e514c976afc6952c1c0462c101ab1b17641e0f3d))
- *(release)* Merge release/v1.0.0 into main ([`63aa28e`](https://github.com/wilsonborba/certifications/commit/63aa28e566a5112bf190ee4b3526794dbbd1069b))
- *(release)* Sync release/v1.0.0 back to release/main ([`667924f`](https://github.com/wilsonborba/certifications/commit/667924f509ea0f6936c3343a66adc6eec0b45216))
- *(release)* Sync latest build timestamp and docx fixes ([`dc3a4d3`](https://github.com/wilsonborba/certifications/commit/dc3a4d343172be1e18c9a9a2c964efd23f3c94c9))
- *(release)* Merge release/main into main ([`7c240ad`](https://github.com/wilsonborba/certifications/commit/7c240add5614718ad63c819d2f6aa948954db10c))
- *(release)* V1.0.1 ([`31f64e6`](https://github.com/wilsonborba/certifications/commit/31f64e607e4862675b6baa2f20a019ee1477da2e))
## [1.0.0] - 2026-09-08

### 🚀 Features

- *(landing)* First and initial screen created for the app ([`c8e66bb`](https://github.com/wilsonborba/certifications/commit/c8e66bb59e939436c8bf3cdcaca1190218f7ff06))
- *(app)* Changed the purpose of the app ([`3a708fa`](https://github.com/wilsonborba/certifications/commit/3a708fa8ed014dd01634cc40f5cac7277f8b48be))
- *(landing)* First and initial screen full implemented ([`fd0506c`](https://github.com/wilsonborba/certifications/commit/fd0506c59ba1c221d095819a0735c1e694e0ac72))
- *(landing)* Implemented scroll on boarding ([`3f816f0`](https://github.com/wilsonborba/certifications/commit/3f816f07132be5fa22c71e0b1bc83f3e6ba272e7))
- *(landing)* Fully implemented the second screen on boarding ([`42a9eb3`](https://github.com/wilsonborba/certifications/commit/42a9eb35b53b9c097910f498f403d013dd0188e4))
- *(landing)* Fully implemented the second screen on mobile ([`e6fef19`](https://github.com/wilsonborba/certifications/commit/e6fef19349605a3038d2110bf262ab4d46c0c1e0))
- *(attachment)* Set the push function to go to attachment page ([`ac70d59`](https://github.com/wilsonborba/certifications/commit/ac70d59a634d1d124be76f5c29479ddc2471bc20))
- *(attachment)* Created the initial pdf picker card ([`a4b4e62`](https://github.com/wilsonborba/certifications/commit/a4b4e62321f62fbf26f7fcf66a83a326a12e9f0a))
- *(attachment)* Added a pdf loader on picker card ([`e59d240`](https://github.com/wilsonborba/certifications/commit/e59d240df2ef25f966a470e2b670f26ac9ea102a))
- *(attachment)* Pdf loader without drag and drop ([`8538483`](https://github.com/wilsonborba/certifications/commit/8538483a008393ba6c294d15f668e4c38f3ce30b))
- *(attachment)* Added a prescan malware for pdf picker ([`a097030`](https://github.com/wilsonborba/certifications/commit/a09703069a1d3546ad6ac2db502649b0967e70dd))
- *(explorer_card)* Created the card switcher for explorer sources ([`462e286`](https://github.com/wilsonborba/certifications/commit/462e2864941bb0f9624e2ec4bb634487fac535a7))
- *(explorer_card)* Created the card values to return a example of view ([`8418d95`](https://github.com/wilsonborba/certifications/commit/8418d95853275e758ce531fe990feb854105c196))
- *(explorer_card)* Created the better card values img to return a example of view ([`f0fa664`](https://github.com/wilsonborba/certifications/commit/f0fa6645b61c89c68f40d2d089b563a0053f25ed))
- *(attachment)* Improved a minimal design on cards ([`68355cf`](https://github.com/wilsonborba/certifications/commit/68355cf3a554ebe559e9c1605908e00ed1351743))
- *(items)* Load items from localhost api ([`8d66458`](https://github.com/wilsonborba/certifications/commit/8d664584e176dfbf9288fa479ff9d2bfa86553ac))
- *(items)* Load error report email if fails to load cards ([`583574a`](https://github.com/wilsonborba/certifications/commit/583574ae3dc9a02530cd25df3792776e3a33e7cb))
- *(items)* Added mobile screen for load items card ([`5de7532`](https://github.com/wilsonborba/certifications/commit/5de7532a711709e713f3980da173729826228752))
- *(items)* Added mobile screen for attach pdf ([`dd0a3a6`](https://github.com/wilsonborba/certifications/commit/dd0a3a6eee0cb1566313ddb6778ccc301650bc27))
- *(cards)* Saved locally on browser encrypted ([`99d44bb`](https://github.com/wilsonborba/certifications/commit/99d44bb235f363c6018b51f25e4fe14779547220))
- *(cards)* Fixed the load from cache and class refactor redundance ([`49c09be`](https://github.com/wilsonborba/certifications/commit/49c09be3333eb95d8ef8e5c698fc0b6c487be4e3))
- *(cards)* Created the card topics pagination ([`51f831b`](https://github.com/wilsonborba/certifications/commit/51f831b5fc49e4ddfa29746ac0d89cb2904fdf2b))
- *(cards)* Created the card topics pagination for both mobile and desktop ([`ccf6429`](https://github.com/wilsonborba/certifications/commit/ccf6429cba9fc5a69608553c9f7925064ca5866f))
- *(pdf)* Created a button to go next step after load pdf ([`01c282b`](https://github.com/wilsonborba/certifications/commit/01c282b468b9d912fbb645146b9d3d7c391abd7e))
- *(pdf)* Improved the process of loading pdf ([`dafe1d3`](https://github.com/wilsonborba/certifications/commit/dafe1d3b5547419bc2d1a24d550401099164e12d))
- *(cards)* Created a search method for all cards ([`e4da67e`](https://github.com/wilsonborba/certifications/commit/e4da67e515eae2e6ef5a6d0843436f131e4d4120))
- *(cards)* Improved usage to base class for card topics ([`d345627`](https://github.com/wilsonborba/certifications/commit/d34562700fb59d945cc72c6a2afddfb10006cf59))
- *(pdf)* Catch the document id and redirect to page ([`5c92121`](https://github.com/wilsonborba/certifications/commit/5c92121756dc35c234d4385ffa5d395ca7c6a600))
- *(pdf)* Added a counter and limiter ([`37e6ff6`](https://github.com/wilsonborba/certifications/commit/37e6ff6ac85ca8350b4da3e0be64ddb957d0d092))
- *(pdf)* Adjusted screen for ai injection error ([`869f503`](https://github.com/wilsonborba/certifications/commit/869f503c0775de514bc03efaf370dabb005a7ece))
- *(ui)* Modified the main color to purple to be more similar ([`ac0c4e5`](https://github.com/wilsonborba/certifications/commit/ac0c4e56f5b2ca833c8a30d02ebe58404e40efdb))
- *(sync)* Created initial widgets for auth apps ([`a01c065`](https://github.com/wilsonborba/certifications/commit/a01c06558f87f1302bb66cc650d90ea08574e3be))
- *(sync)* Initial communication with righ api routes ([`935dfeb`](https://github.com/wilsonborba/certifications/commit/935dfeb85678b71af1544996f0ae1b75fa7a94c4))
- *(sync)* Redirecting to auth initially implemented ([`8b89dbd`](https://github.com/wilsonborba/certifications/commit/8b89dbd15e770b61fc85501ecc501ac94df9859c))
- *(sync)* Removed the /sync segment for urlbar afte complete sync process ([`7abc7e7`](https://github.com/wilsonborba/certifications/commit/7abc7e7d9253776c19c0d1a3e49340e2f87c375c))
- *(session)* Implemented sessions sync verifiers ([`21c4108`](https://github.com/wilsonborba/certifications/commit/21c410859d6705b010f88929a93e00c39a001b4e))
- *(ui)* Added a app bar for main screen ([`7b4341d`](https://github.com/wilsonborba/certifications/commit/7b4341da6f752e0d007d6d7af22f1803701872a0))
- *(ui)* Updated img ([`df912d1`](https://github.com/wilsonborba/certifications/commit/df912d13643354dc6d31ccf533a2de2be8a0d6f0))
- *(sync)* Added some sync process with api ([`688e475`](https://github.com/wilsonborba/certifications/commit/688e47591d4c99f4482286a779578ba7a6171219))
- *(sync)* Added some sync process with api for pdf ([`6d8d317`](https://github.com/wilsonborba/certifications/commit/6d8d317974dc4d6542b4a76f2a443e89f154c91d))
- *(unkown)* I forgot but is good to save ([`183f30a`](https://github.com/wilsonborba/certifications/commit/183f30afe8747cfb5694597b1676ed314cdf4e9a))
- *(ui)* Improved cards design at boarding screen ([`9bf4139`](https://github.com/wilsonborba/certifications/commit/9bf413945db859becc376058cda73baef7c78680))
- *(cards)* Added a request btn for user request new cards ([`0732579`](https://github.com/wilsonborba/certifications/commit/0732579bd2b5262c7ab3969b0b1045e6acd93c38))
- *(cards)* Added a success msg after new app solicitation ([`e0688ab`](https://github.com/wilsonborba/certifications/commit/e0688ab7b09951a62936df7c650a6dbf0eaa3fee))
- *(app)* Added desktop configuration screen ([`79274ac`](https://github.com/wilsonborba/certifications/commit/79274ac15015f787c6240e7d59fdaf96004b50ba))
- *(topics)* Added redirection and loading data from context for topic ([`6f34666`](https://github.com/wilsonborba/certifications/commit/6f3466637ef2ac1722cd4b4f49dfa80f5260b7d7))
- *(quiz)* Created a initial widget for the quiz questions ([`6b4d667`](https://github.com/wilsonborba/certifications/commit/6b4d6677410dd96ef83024c8c40a7e39967b3e98))
- *(quiz)* First quiz widget implemented for adjustements ([`8f25f7c`](https://github.com/wilsonborba/certifications/commit/8f25f7c6b1218713d42dc2dcc1cddfeba29e61b7))
- *(quiz)* Add the id to request to back end verification of exam test ([`e4a9552`](https://github.com/wilsonborba/certifications/commit/e4a9552b342a9fa991d3596d448151d9869ee215))
- *(topics)* Improved the design a lil bit ([`03a32a1`](https://github.com/wilsonborba/certifications/commit/03a32a1d6431a1025c9af7fb8d093fa1b5101bab))
- *(topics)* Improved the adjustment grind size ([`cf150fd`](https://github.com/wilsonborba/certifications/commit/cf150fddc4c263527b04cc0780c14380bcc5e58e))
- *(user)* Patch some info about the user ([`0959e4e`](https://github.com/wilsonborba/certifications/commit/0959e4edd86af827780e536daaac4c0b85fee073))
- *(ui)* Small ui improvements on boarding ([`cfbec69`](https://github.com/wilsonborba/certifications/commit/cfbec69fe3273fbf57ec8ee062402847ad2ae632))
- *(ui)* Improved some dialogs design ([`238fd1d`](https://github.com/wilsonborba/certifications/commit/238fd1de7c4b42713148080061cfee0ce3595203))
- *(topics)* Added a new solicitation adjustment ([`038d2e4`](https://github.com/wilsonborba/certifications/commit/038d2e43287d2a2558bac4b76a6b7200d09b23fd))
- *(loading)* Adjust loading design for others ([`04c7191`](https://github.com/wilsonborba/certifications/commit/04c7191bca1a40186a743b8b975b6b3df2d53974))
- *(topics)* Added the custom loading for topics cards too ([`d81449f`](https://github.com/wilsonborba/certifications/commit/d81449f1a7ea079ddbeb6205b43efe8c85cb71be))
- *(pdf)* Added the custom loading for pdf too ([`6ea2125`](https://github.com/wilsonborba/certifications/commit/6ea2125ebe7571b2129c4eca7803d57e1ad52956))
- *(quiz)* Adjusted headers for quiz submit ([`80f2ac3`](https://github.com/wilsonborba/certifications/commit/80f2ac3a8662301d56b396d4c9018c671b50ced2))
- *(quiz)* Added initial change for pdf quiz saving ([`304cb32`](https://github.com/wilsonborba/certifications/commit/304cb3290ea57a0cb63d72755da5e633fa2c8a12))
- *(cert)* Fixed communication after finish the test ([`51b2a23`](https://github.com/wilsonborba/certifications/commit/51b2a23877f7b2a17f62161eab0eda322aa21976))
- *(cert)* Implemented the pdf cert generation ([`3f0e652`](https://github.com/wilsonborba/certifications/commit/3f0e65203c2afa69cbf4e0696e271d2f126462f3))
- *(tokens)* Create token route implemented ([`88352a8`](https://github.com/wilsonborba/certifications/commit/88352a81e0452d3f75bea99485890ab38ccb6d96))
- *(tokens)* Create/delete tokens implemented ([`bc7c287`](https://github.com/wilsonborba/certifications/commit/bc7c287363d2c0cd28ce823a90254c31af6440bf))
- *(tokens)* Basic tokens operation implemented ([`3257cd3`](https://github.com/wilsonborba/certifications/commit/3257cd3cf9c8e5eb839189b381a2c510fc0bfb8f))
- *(token)* Navigation allowed after token set as default ([`bcf6456`](https://github.com/wilsonborba/certifications/commit/bcf645620d18fe04ef986d9a8edb2bc3bd843d31))
- *(token)* User go to main screen only if has token set already ([`46e8069`](https://github.com/wilsonborba/certifications/commit/46e80693be32b115cbddd353e9d2a4eec159b18f))
- *(release)* Add last feats ([`839e451`](https://github.com/wilsonborba/certifications/commit/839e4516c819108d6322b38c5ae2070a3906aa05))
- *(release)* Add last feats ([`274362b`](https://github.com/wilsonborba/certifications/commit/274362b85ae76a684ff08ca7b0a084ff1a5b0314))
- *(link)* Adjusted the name of the link ([`306f814`](https://github.com/wilsonborba/certifications/commit/306f81431407d58759131d24b69fab588feda79b))
- *(ui)* Add bootstrap loading and environment-aware error views\n\nRefs #10\nRefs #11 ([`92b91fb`](https://github.com/wilsonborba/certifications/commit/92b91fbf783a95052dec6b075fbdd98c3c28a91f))
- Consolidate Accredit workspace updates ([`41cd6e8`](https://github.com/wilsonborba/certifications/commit/41cd6e8568e1051ae4835dcb82455772067eac77))
- Establish monochrome localized app shell ([`4b41d69`](https://github.com/wilsonborba/certifications/commit/4b41d690c1d972312e96eca64ec02506494a2e8d))
- Merge monochrome localized app shell (#20) ([`47555cd`](https://github.com/wilsonborba/certifications/commit/47555cd79cdf865d8c6a917e734f69959b4b42ec))
- Add persistent study workspace ([`a843890`](https://github.com/wilsonborba/certifications/commit/a8438903069955e58c7c511ec697853d4869155e))
- Merge persistent study workspace (#22) ([`fca9666`](https://github.com/wilsonborba/certifications/commit/fca966628bb1f1b66f925b264ee4ced904827269))
- Render study questions and visuals ([`7388b8c`](https://github.com/wilsonborba/certifications/commit/7388b8c43ef4973ea3a294c37e5fd9f5a9ca30f9))
- Merge study question rendering (#23) ([`91735bd`](https://github.com/wilsonborba/certifications/commit/91735bd0b2c64fa13846e8da5e356ea266b8fea8))
- *(waitlist)* Add responsive public plan enrollment UI ([`7e2440b`](https://github.com/wilsonborba/certifications/commit/7e2440bb73812aec072f4dbdf41d90f6ca745f8b))
- *(i18n)* Translate landing content and remove token copy ([`790381c`](https://github.com/wilsonborba/certifications/commit/790381c3fb12b4575b564879d1f035faf5147583))
- *(i18n)* Localize remaining navigation and auth labels ([`4a02230`](https://github.com/wilsonborba/certifications/commit/4a02230f4265e8bc427f1a17907d789e8c7fa625))
- *(i18n)* Translate cookie and study range controls ([`8fd2d41`](https://github.com/wilsonborba/certifications/commit/8fd2d4137c39edf48dc33757d768b1e40e257e81))
- *(i18n)* Localize app bar labels and theme loading ([`ebb610c`](https://github.com/wilsonborba/certifications/commit/ebb610cf59a2c8bc46d14956b91650442094de05))
- *(i18n)* Localize certificate metadata labels ([`a72785c`](https://github.com/wilsonborba/certifications/commit/a72785cb3a0b33aa34addd77af3af76f85060f0a))
- *(i18n)* Localize certificate and error interface text ([`d3a5217`](https://github.com/wilsonborba/certifications/commit/d3a521714cae8e8a660c7c74b321fa490f857f37))
- *(i18n)* Localize shared dialog confirmation ([`3bf79e5`](https://github.com/wilsonborba/certifications/commit/3bf79e5f6e93ab4e3d8ba06ab4eb481097ae4653))
- *(plans)* Add plans view, localization, waitlist integration and session-aware navigation ([`208d2a5`](https://github.com/wilsonborba/certifications/commit/208d2a5fa4e82183de119d525696c598f2eae3d9))
- *(quiz-wizard)* Implement 4-step Apple-style Quiz Creation Wizard with interactive top timeline (#30) ([`757c61c`](https://github.com/wilsonborba/certifications/commit/757c61c8010f9b22d144ff4ef8a6ab50e99ee550))
- *(ui)* Implement multimodal file picker and granular range selector (#31) ([`be5fcac`](https://github.com/wilsonborba/certifications/commit/be5fcac35f8dd747d5098de71406d124a7285c49))
- *(dashboard)* Redesign Study Dashboard into Completed Metrics & Standby Cards with inline CRUD (#32) ([`26f8dae`](https://github.com/wilsonborba/certifications/commit/26f8daebf9550b19f4b93cd87f67cf02237c8b2a))
- *(ui)* Implement Public/Private Quiz management, Expirable Share Link Modal, and Leaderboard view (#33) ([`7938df3`](https://github.com/wilsonborba/certifications/commit/7938df307e6548f027d0e099927ad6485bccb292))
- *(landing-page)* Add non-destructive Value Proposition section before Footer (#34) ([`8141012`](https://github.com/wilsonborba/certifications/commit/8141012e58fd414ddbf822302b6d4b34f0f903f2))
- *(quiz-wizard)* Multi-file attachments, drop dead sources, premium receipt review ([`4fadd29`](https://github.com/wilsonborba/certifications/commit/4fadd29ad7e727c2a9ddaf380039d50cdf16ba83))
- *(dashboard)* Premium redesign, real stats, two-action cards, bulk delete, search ([`2f10d11`](https://github.com/wilsonborba/certifications/commit/2f10d11f23427d5b706c7aae5d6be78ec7daa58a))
- *(dashboard)* Per-certificate stats mini-list with expandable dashboard ([`13f536f`](https://github.com/wilsonborba/certifications/commit/13f536f422a1c45e06d80c2655f023fbcc9e75bb))
- *(ui)* Swap quiz_id=study_id workaround for the real completed-quizzes endpoint ([`c12b3f8`](https://github.com/wilsonborba/certifications/commit/c12b3f8f4ba2807c5b28f6d8d487fb47a166b04f))
- *(certificates)* Rebuild Certificates tab on the real completed-quizzes contract ([`0ec68c1`](https://github.com/wilsonborba/certifications/commit/0ec68c1291597b046223ee4d0c790d29097ffc5a))
- *(auth)* Redirect anonymous visitors through login/signup before taking a quiz ([`371944c`](https://github.com/wilsonborba/certifications/commit/371944ca4b6740b26f1f195ad82e7e10d71dadd5))
- *(quiz-taking)* Implement scored answer submission and result flow ([`e2e1f91`](https://github.com/wilsonborba/certifications/commit/e2e1f9195611ff1d3e5cbef37c6359172a90e20f))
- *(support)* Build the per-user support ticket screen ([`a009355`](https://github.com/wilsonborba/certifications/commit/a0093552b413911e0ae037c524b3d34dd8bde778))
- *(dashboard)* Replace the donut chart with a cartesian activity chart ([`48808cd`](https://github.com/wilsonborba/certifications/commit/48808cd993b729598d5e81a3839452f2f10acb50))
- *(quiz)* Wire wizard generate to create/upload/ingest/session flow ([`582b131`](https://github.com/wilsonborba/certifications/commit/582b1317fa4b6269f6c896025ef5c9993801fe02))
- *(studies)* Bound certificate list height, fix storage metrics and responsive wizard layout ([`1267a15`](https://github.com/wilsonborba/certifications/commit/1267a15bf3ca3ad27f749e9618ba554052f831b8))
- *(config)* Support DEVELOPMENT_MODE build environment override ([`f531c1e`](https://github.com/wilsonborba/certifications/commit/f531c1e9c3036a472f422db34cc6aabcdb8419ae))
- *(loading)* Add localized MVP Ollama local disclaimer banner ([`8510cfc`](https://github.com/wilsonborba/certifications/commit/8510cfc473854e0ebd49eb13aea3e6e5db794513))
- *(telemetry)* Centralized client-side error reporter and telemetry service (#47) ([`381125c`](https://github.com/wilsonborba/certifications/commit/381125cd93f31889da76dc41a376d7922b318700))
- *(ui)* Display build deployment version in landing footer and study dashboard ([`69057c8`](https://github.com/wilsonborba/certifications/commit/69057c8e0f4744df7df9e80b8bfa6d608b2387f5))
- *(ui)* Add prominent version tag in top app bar and headers ([`8a852d0`](https://github.com/wilsonborba/certifications/commit/8a852d02ca80ff784893e59a40e57cc8b30fe233))
- *(telemetry)* Propagate requestId and report wizard errors to telemetry ([`c2d39dc`](https://github.com/wilsonborba/certifications/commit/c2d39dc271b1900700cc1c1d0872a80c86d09d34))

### 🐛 Bug Fixes

- *(cards)* Adjusted the layout break on desktop ([`4adeee7`](https://github.com/wilsonborba/certifications/commit/4adeee7e6e15c691e4862c5431cd701f6009974f))
- *(quiz)* Catching the right keys dict questions ([`dbff741`](https://github.com/wilsonborba/certifications/commit/dbff7415abc2ec866c3b0c1c12d8946f3acb5911))
- *(quiz)* Added a controller to keep state after adjust size screen ([`d6b96bb`](https://github.com/wilsonborba/certifications/commit/d6b96bb3d45101e050b86a58ef5f21b50c6bf5ff))
- *(quiz)* Fixed a name of item that had a wrong char together ([`3a5d1ed`](https://github.com/wilsonborba/certifications/commit/3a5d1ed6cc9bd2c26bd28873d3466f39fb52ab32))
- *(quiz)* Fixed query request params for quiz ([`34796a8`](https://github.com/wilsonborba/certifications/commit/34796a87623809bb777f458eefe7ce6d4cd5e8a0))
- *(adapter)* Topics is missing requests on api adapter ([`5dc19fe`](https://github.com/wilsonborba/certifications/commit/5dc19fe187c816ac73af589c0c902fc3595b1ea5))
- *(adapter)* Fixed the topics that was  missing in requests on api adapter ([`1841cec`](https://github.com/wilsonborba/certifications/commit/1841cec1465824909cb5422ab0f682c617353ecf))
- *(runtime)* Use Cloudflare Pages production URL ([`3957e97`](https://github.com/wilsonborba/certifications/commit/3957e9766d715bb28858bbdef5f322c29d2540ef))
- *(runtime)* Merge Cloudflare Pages URL correction ([`1ac4152`](https://github.com/wilsonborba/certifications/commit/1ac4152ff2949720fc18794a85cae800943a1abf))
- *(ux)* Make web bootstrap monochrome ([`c4d3d0a`](https://github.com/wilsonborba/certifications/commit/c4d3d0a615507a24a0850bcd33470bd9873fb9b6))
- *(ux)* Prioritize Accredit bootstrap identity ([`b53ca55`](https://github.com/wilsonborba/certifications/commit/b53ca55fb8daa832bb2d81e6048f4389e295406c))
- Serve Certifications web engine locally ([`b8d88d6`](https://github.com/wilsonborba/certifications/commit/b8d88d609390ecdfb5b8178c47a42c1a71f2b169))
- Run Certifications web server in release mode ([`652e571`](https://github.com/wilsonborba/certifications/commit/652e57102df76eb6ad5a149c10b0c4692a3f13ae))
- Clear legacy Flutter web caches before bootstrap ([`6097757`](https://github.com/wilsonborba/certifications/commit/60977576bb2c49e03d14a9ec8f49c8b685cee3cf))
- Wait for legacy web cache cleanup before bootstrap ([`75e95ba`](https://github.com/wilsonborba/certifications/commit/75e95ba9cbf4a5031880a63762a7cde8dda2551a))
- Preserve local routes in release web runner ([`f972e0b`](https://github.com/wilsonborba/certifications/commit/f972e0b898eabe140022888366ca9e1cf5908cef))
- Keep frontend configuration in settings ([`811700a`](https://github.com/wilsonborba/certifications/commit/811700ae3c5a259b00858687ed4c426bfc0a20e4))
- *(ui)* Restore preserved app structure and monochrome flow ([`9edbd93`](https://github.com/wilsonborba/certifications/commit/9edbd93ffc50795c66998cdcbd137d1783664720))
- *(ui)* Restore responsive navigation and preferences controls (#25) ([`9693c68`](https://github.com/wilsonborba/certifications/commit/9693c68af9cd2dfb4e779c0ab479660314d7f0df))
- *(ui)* Guard app bar preferences scope ([`2c36853`](https://github.com/wilsonborba/certifications/commit/2c36853f264aa24cdb6c195a553c78ec26c76e3c))
- *(ui)* Remove unsafe app bar drawer fallback ([`dc395a1`](https://github.com/wilsonborba/certifications/commit/dc395a1a0a06c3c2cf26d90733843ab2c67d6b9f))
- *(i18n)* Remove provider key copy and localize landing trust ([`fdbcd67`](https://github.com/wilsonborba/certifications/commit/fdbcd67e3b8f8dd49f4264a4ac647e7ac0dedf3e))
- *(landing)* Remove remaining provider key wording ([`7551ae7`](https://github.com/wilsonborba/certifications/commit/7551ae7ea5f0f9792d98a097b8ee65ad7a073fc6))
- *(i18n)* Allow localized session loading label ([`efd59e4`](https://github.com/wilsonborba/certifications/commit/efd59e4906ebd38add108ba16d71e3196a7cfef7))
- *(i18n)* Import translation extension for certificates ([`4653161`](https://github.com/wilsonborba/certifications/commit/465316127405a9ac3b41aae29dbdf0df2b62fdc8))
- *(i18n)* Remove const restrictions from localized steps ([`0ee0ef0`](https://github.com/wilsonborba/certifications/commit/0ee0ef080c7f0cba1b2bd8c9c9002adce5a9be5f))
- *(landing)* Guard animation elapsed duration on first frame ([`41599c3`](https://github.com/wilsonborba/certifications/commit/41599c345592539c39936c99a85d965559c05008))
- *(ui)* Prevent plan chip overflow on narrow screens ([`b27a65d`](https://github.com/wilsonborba/certifications/commit/b27a65d7781e27611198d9a8aae7e47e0225059e))
- *(web)* Bootstrap Flutter without waiting for cache cleanup ([`e73b7ba`](https://github.com/wilsonborba/certifications/commit/e73b7ba6c7c20091d7891f92761d7281b0cda9b2))
- *(quiz-wizard,dashboard,quizzes,landing)* Complete work left unfinished from yesterday's closed issues ([`893e47a`](https://github.com/wilsonborba/certifications/commit/893e47a90995be0c23b52ea3dc102ae4435667cd))
- *(nav)* Unify app bar styling across tabs and rename Your Studies to My Studies ([`4255eaf`](https://github.com/wilsonborba/certifications/commit/4255eafc39a590a942c3eb360d3c3a7d50056336))
- *(quiz-wizard)* Stop the step timeline overflowing near Reset ([`853e1c7`](https://github.com/wilsonborba/certifications/commit/853e1c718338457ffd8adf0f9c3380e810443615))
- *(dashboard)* Stop the draft-resume hero card crashing the dashboard ([`c7b5d58`](https://github.com/wilsonborba/certifications/commit/c7b5d587a2de96a49c39e9eca9b3be9802d4009d))
- *(ui)* Refine donut chart, relabel rename action, add ticket attachment ([`b0761b2`](https://github.com/wilsonborba/certifications/commit/b0761b22d2b059afc8c9cb791df11507b1c388e0))
- *(wizard)* Stop recreating TextEditingControllers on every keystroke ([`2209eac`](https://github.com/wilsonborba/certifications/commit/2209eac9bcbb919424f72ee9f6cff2b7603db3cc))
- *(dashboard)* Include completed quizzes in activity bar chart and improve mobile responsiveness ([`47857e4`](https://github.com/wilsonborba/certifications/commit/47857e48a07146151e0385f3f4deee06fc01bcfa))
- *(web)* Add Icon-192/512 custom branding assets matching apple-touch-icon and pwa standard names ([`9b3471c`](https://github.com/wilsonborba/certifications/commit/9b3471c1aea6a18ea54b1d8dbc0e02795c7f428e))
- *(settings)* Remove local ports from production API and Auth URLs ([`0fbc695`](https://github.com/wilsonborba/certifications/commit/0fbc6957e7501faf76d2e335661d446df9370cb9))
- *(auth)* Invoke backend logout endpoint and redirect cleanly ([`449f277`](https://github.com/wilsonborba/certifications/commit/449f277fc0f279a9bdf52ba49925efb9b3b26230))
- *(wizard)* Resolve step 2 card clipping and scrolling behavior on desktop and mobile ([`053a44a`](https://github.com/wilsonborba/certifications/commit/053a44a5bc3a51c19ef3f059f2eee7023c811137))
- *(wizard)* Isolate upload box and attached files layout to prevent card overflow ([`a9ea695`](https://github.com/wilsonborba/certifications/commit/a9ea695629cb6b1b1c28caab51ad4b6939bc3ffb))
- *(wizard)* Recover pre-generated questions on gateway timeout ([`8f7bdcc`](https://github.com/wilsonborba/certifications/commit/8f7bdcc29129e9b32048c5c47099965ee4ac7cce))
- *(wizard)* Poll for completion on timeout to survive proxy drops ([`1b8d70f`](https://github.com/wilsonborba/certifications/commit/1b8d70f2ed98211ad9e4543cad54c02f084c3c8a))

### 💼 Other Changes

- Initial commit ([`370668a`](https://github.com/wilsonborba/certifications/commit/370668aad68f966cf3d718dcb535f71c26528576))
- Fix token usage total token folding ([`07550d7`](https://github.com/wilsonborba/certifications/commit/07550d7d404b6f27a677b5834565d262a3bc98c0))
- Add token usage dashboard filters ([`04565c6`](https://github.com/wilsonborba/certifications/commit/04565c680ff3bd2904bddf1e54a2f58a0a66502c))
- Add boarding details section ([`a21f21a`](https://github.com/wilsonborba/certifications/commit/a21f21a299f5a1aac3e65241c72ecfd4a68fb2c4))
- Add reusable plans UI ([`4212e08`](https://github.com/wilsonborba/certifications/commit/4212e08d2f5a64cf0aadd7bcb383042274c36b37))
- Add certifications list screen ([`2a63cfb`](https://github.com/wilsonborba/certifications/commit/2a63cfbe575d75c978739e5f6b613308ee85cba5))
- Merge pull request #1 from wilsonborba/codex/add-certification-screen-with-sharing-options

Add certifications list screen with share/view and API support ([`20e0f0a`](https://github.com/wilsonborba/certifications/commit/20e0f0a92e5b32146f83f814de6c9cbc75ba9b0b))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-ef3hwx ([`c024f4b`](https://github.com/wilsonborba/certifications/commit/c024f4b2669c67ca0cd336fb8708bdae8ca095bd))
- Merge pull request #2 from wilsonborba/codex/add-certification-screen-with-sharing-options-ef3hwx

Add reusable Plans screen, expose Plans in Attachment navigation, and add Certifications view ([`49b9999`](https://github.com/wilsonborba/certifications/commit/49b99997bac9ce45f7313faf487ad4a14f86ba80))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-9wdu35 ([`ed21fb6`](https://github.com/wilsonborba/certifications/commit/ed21fb6e366581664af059c9fc2a7b06a0b622b1))
- Expand boarding marketing copy ([`7663902`](https://github.com/wilsonborba/certifications/commit/7663902b4a94a6ac95764a8d8c946799a419d09e))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-4y7wmw ([`325a47c`](https://github.com/wilsonborba/certifications/commit/325a47c1f67b46c5054a3c45de940db1cba459dc))
- Merge pull request #4 from wilsonborba/codex/add-certification-screen-with-sharing-options-4y7wmw

Add onboarding marketing section, Plans UI, Certifications view, and navigation wiring ([`caad862`](https://github.com/wilsonborba/certifications/commit/caad862a65dbeb2e1d25ccf16d0a957b3d1f8856))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-9wdu35 ([`ecb8d82`](https://github.com/wilsonborba/certifications/commit/ecb8d82c21d76ca882b4c7ddbad8845dce7394ad))
- Merge pull request #3 from wilsonborba/codex/add-certification-screen-with-sharing-options-9wdu35

Add boarding details card, Plans UI, Certifications view, and navigation wiring ([`de73ae0`](https://github.com/wilsonborba/certifications/commit/de73ae0a5fa35066f2c35c7b8deaae7749230c64))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-0u866i ([`4693bc5`](https://github.com/wilsonborba/certifications/commit/4693bc562910ceb5ab434b7f20856a3d7a508973))
- Merge pull request #5 from wilsonborba/codex/add-certification-screen-with-sharing-options-0u866i

Token usage dashboard: backend integration, filters, and Plans/Certifications UIs ([`4bf0c94`](https://github.com/wilsonborba/certifications/commit/4bf0c94ef78834df49ed6df29bb60ada6ac56235))
- Merge branch 'feature/main' into codex/add-certification-screen-with-sharing-options-o64l7b ([`9894464`](https://github.com/wilsonborba/certifications/commit/9894464e7eb538aad27eb49c4b87cc308b96b852))
- Merge pull request #6 from wilsonborba/codex/add-certification-screen-with-sharing-options-o64l7b

Fix nullable int folding in token usage aggregation ([`af37859`](https://github.com/wilsonborba/certifications/commit/af37859d98c143d73b1a734a593110dd405c5a85))
- Add public certification route ([`c84b323`](https://github.com/wilsonborba/certifications/commit/c84b323a979d0c329f81aa93e49e9c7c7714267d))
- Merge pull request #7 from wilsonborba/codex/add-certification-screen-with-sharing-options-iubmsz

Add public certification route, usage dashboard, and plans/marketing UI ([`cf3e683`](https://github.com/wilsonborba/certifications/commit/cf3e68309a7966a1741aa2894bb5d54708629ea8))
- Add SPA redirect for Cloudflare Pages ([`fa72d90`](https://github.com/wilsonborba/certifications/commit/fa72d90f5a690baed3303cf301adfc49bbf56508))
- Merge pull request #8 from wilsonborba/codex/add-certification-screen-with-sharing-options-7ivqla

Add Cloudflare SPA redirect, deep-link routing, certifications/plans UI and usage dashboard ([`26db559`](https://github.com/wilsonborba/certifications/commit/26db5599daacdcfe97635bc8b53b5f63638e0f76))
- Refine topics card actions ([`816340f`](https://github.com/wilsonborba/certifications/commit/816340f46861d2f4934dcd5a0f3413029cc77bac))
- Merge pull request #9 from wilsonborba/codex/add-certification-screen-with-sharing-options

Fix TopicsCard layout; add SPA redirect, certifications/plans UI and usage dashboard ([`b9b9aaf`](https://github.com/wilsonborba/certifications/commit/b9b9aaf15b6002ef2bbe775621a306ae4877cb95))
- Consolidate Accredit workspace updates ([`e1983a7`](https://github.com/wilsonborba/certifications/commit/e1983a7445bb446d9a3f78a9b88d9c4ce26949cb))
- Make web bootstrap monochrome ([`418c350`](https://github.com/wilsonborba/certifications/commit/418c35053e916d4e90adc51f96529de1cc5f4c21))
- Prioritize Accredit bootstrap identity ([`65617c7`](https://github.com/wilsonborba/certifications/commit/65617c7d0f4f91021f9b2666a0dcc24156d6ea57))
- Rename Certifications application identity ([`ee0ba8f`](https://github.com/wilsonborba/certifications/commit/ee0ba8ff99b4a678ef722dea3d68891e45cb0b1f))
- Serve Certifications web engine locally ([`9e44a48`](https://github.com/wilsonborba/certifications/commit/9e44a48b9ad3bfcd45b3b5984ceaa04b1f8dd7c9))
- Run Certifications web server in release mode ([`9dfccf1`](https://github.com/wilsonborba/certifications/commit/9dfccf1aad4187c2e6bcfe66f41261a2d6a8849b))
- Clear legacy Flutter web caches ([`bfecba9`](https://github.com/wilsonborba/certifications/commit/bfecba90201fbf6e37357bac9e1d21df1a91a13b))
- Wait for web cache cleanup before bootstrap ([`80171f1`](https://github.com/wilsonborba/certifications/commit/80171f1263ee3e42d5d20fe1edb8d39b0e79485a))
- Preserve local routes in release web runner ([`de3ea0b`](https://github.com/wilsonborba/certifications/commit/de3ea0b87b5e7b231d6e3d38d1885dee7d031fb7))
- Keep frontend configuration in settings ([`25a7acf`](https://github.com/wilsonborba/certifications/commit/25a7acff028df83d485fd25662ba9340086d076a))
- Keep certifications document-only ([`c047985`](https://github.com/wilsonborba/certifications/commit/c0479857e815d6d7f286cf719727ae48a59385cb))
- Protect local operational docs ([`4e908bf`](https://github.com/wilsonborba/certifications/commit/4e908bf08364e8e6a7bb07cdc9bd48359c97c472))
- Restore Certifications interface and study controls ([`57bfb97`](https://github.com/wilsonborba/certifications/commit/57bfb97cf83040ecb2104aa26bd4006c48fd6455))
- Restore responsive navigation and preferences controls ([`adb3fe0`](https://github.com/wilsonborba/certifications/commit/adb3fe031d0c92e6eb1c7fc9e9078476bf7cb68e))
- Add public waitlist UI (#28) ([`4f01326`](https://github.com/wilsonborba/certifications/commit/4f0132638bc0c834e35117b147c91e4c9b6970f2))
- Merge branch 'feature/premium-ux-overhaul' into feature/main

Implements issues #30, #31, #32, #33, #36, #37, #38, #39, #40: shared
premium hover card component, unified app bar and My Studies rename,
quiz wizard multi-file attachments and premium receipt review, dashboard
premium redesign with real stats and bulk actions, per-certificate
mini-list, the real completed-quizzes endpoint, the rebuilt Certificates
tab, and the anonymous-visitor auth redirect flow.

Issue #35 (cross-app system support) is explicitly out of scope for this
merge and was not touched. ([`4ef4b40`](https://github.com/wilsonborba/certifications/commit/4ef4b405ab076a87de5bfd110e6dda5695aa64a2))
- Merge feature/quiz-taking-and-scoring into feature/main ([`1f6661b`](https://github.com/wilsonborba/certifications/commit/1f6661be70f96cc669025a67003af025e4517cd8))
- Merge chore/13-send-app-on-exchange into feature/main ([`ac28e4f`](https://github.com/wilsonborba/certifications/commit/ac28e4fae7c3bec07691ffb5b344503cf8ebc2a1))
- Merge fix/quiz-wizard-timeline-overflow into feature/main ([`1f6d574`](https://github.com/wilsonborba/certifications/commit/1f6d574d8cc7ba5f732d40bd6d16626c0004b240))
- Merge feat/35-support-ticket-screen into feature/main ([`3b54880`](https://github.com/wilsonborba/certifications/commit/3b548802dc43a9c586ee4748a45d39c26e998c88))
- Merge fix/dashboard-draft-resume-crash into feature/main ([`b7f0574`](https://github.com/wilsonborba/certifications/commit/b7f05749967a34dadab388d30f85757e4dab2e5a))
- Merge fix/dashboard-polish-and-ticket-attachment into feature/main ([`00f2810`](https://github.com/wilsonborba/certifications/commit/00f2810bb4f288ad02a5f2b86c59293d74db8526))
- Merge feat/cartesian-activity-chart into feature/main ([`a9216b7`](https://github.com/wilsonborba/certifications/commit/a9216b718c3659c5aa44b107353c5f5661009448))
- Merge fix/wizard-controller-leaks-and-scroll into feature/main ([`6b41da0`](https://github.com/wilsonborba/certifications/commit/6b41da08a721f0d60e99b65399766d7aca0ffed0))
- Merge feature/quiz-wizard-generate into feature/main ([`39f65bf`](https://github.com/wilsonborba/certifications/commit/39f65bff413d8b456207c047df6f91ef50f7b8f7))
- Merge branch 'chore/remove-custom-loading-shell' into feature/main ([`43aca6b`](https://github.com/wilsonborba/certifications/commit/43aca6b532b8407f79331e9057100506467af9d1))
- Merge branch 'feature/main' into development ([`2d8db16`](https://github.com/wilsonborba/certifications/commit/2d8db16e9be620d2db50fd9a34c37d4dee363916))
- Merge branch 'fix/web-apple-touch-icon-and-standard-icons' into feature/main ([`0b1a26e`](https://github.com/wilsonborba/certifications/commit/0b1a26e94de983702f0d4876c7e1e07a7f28ceea))
- Merge branch 'feature/main' into development ([`61f42cb`](https://github.com/wilsonborba/certifications/commit/61f42cb66bb9531c0338cc340c906b62d311a8b4))
- Merge branch 'fix/production-api-auth-urls' into feature/main ([`5d24b73`](https://github.com/wilsonborba/certifications/commit/5d24b73b92ebb5493b0a6cc3e6f7624b4f088614))
- Merge branch 'feature/main' into development ([`fb1d7ad`](https://github.com/wilsonborba/certifications/commit/fb1d7ad0a7f438bf3bd6bd24e2e5b1bfe349d7bd))
- Merge branch 'development' into release/main ([`167cc9a`](https://github.com/wilsonborba/certifications/commit/167cc9ad3138362cc0bb4c5527c44a61633b4932))
- Merge branch 'feature/logout-fix' into development ([`7041aa8`](https://github.com/wilsonborba/certifications/commit/7041aa8294711e0ab657e29aeebfc1de81e83140))
- Merge branch 'development' into release/main ([`2f8437e`](https://github.com/wilsonborba/certifications/commit/2f8437ea2a617b4fbff98709a7b12b1be98351bc))

### 🚜 Refactor

- *(auth)* Distinguish app context from exchange token ([`0ba93d3`](https://github.com/wilsonborba/certifications/commit/0ba93d3d55a2665e08158b710142c6e0c706320c))
- Rename Accredit application to Certifications ([`f098458`](https://github.com/wilsonborba/certifications/commit/f098458a78428949461bf29e9e91339ed78065d0))
- Remove website source flows ([`2fdfcb0`](https://github.com/wilsonborba/certifications/commit/2fdfcb056f9ea3950fe6e786e9e3920dd1e536fc))
- Remove user token UI remnants ([`cd2f593`](https://github.com/wilsonborba/certifications/commit/cd2f59339bb60e043c7288427a5b4b2f54a38d7f))
- Merge token UI removal (#21) ([`f8dd8e7`](https://github.com/wilsonborba/certifications/commit/f8dd8e7b645312031a1f2267707096bd88f97775))
- *(design-system)* Extract shared premium hover card component ([`c774241`](https://github.com/wilsonborba/certifications/commit/c7742413332dd52a7940caeedacef94bea984f93))
- *(dashboard)* Remove average score metric tile ([`0a6bbf2`](https://github.com/wilsonborba/certifications/commit/0a6bbf262191794db6c25176edfe3b9a829c51a6))
- *(visual)* Remove d2 diagram display completely ([`f3e6445`](https://github.com/wilsonborba/certifications/commit/f3e6445ab40f0375a7407e205ccdf31ebd25f69b))

### 🎨 Styling

- *(ui)* Clean up version display text formatting ([`04d6f2c`](https://github.com/wilsonborba/certifications/commit/04d6f2c736fc653ec84ad7615a9e5140732ccaad))

### 🧪 Testing

- Verify study contract states ([`dcfcadf`](https://github.com/wilsonborba/certifications/commit/dcfcadf34be080a587d35d316440a98dcc951a0c))
- Merge study integration verification (#24) ([`858046a`](https://github.com/wilsonborba/certifications/commit/858046a420dcdd7d8c67b36f7038bf6644efb3c7))

### ⚙️ Miscellaneous Tasks

- *(env)* Initial structure of app created ([`431314a`](https://github.com/wilsonborba/certifications/commit/431314a1ed7d16ddaa980cb6cc4305c8210a5305))
- *(runtime)* Configure accredit endpoints ([`aa4557f`](https://github.com/wilsonborba/certifications/commit/aa4557f1e6717e2dc702d66f5a7c5b2a98f76f73))
- *(runtime)* Merge accredit endpoint configuration ([`9c8f337`](https://github.com/wilsonborba/certifications/commit/9c8f337f05580576b2a29ecd60dff252bcc898e8))
- Ignore local operational docs ([`d494eee`](https://github.com/wilsonborba/certifications/commit/d494eeed3058b557d96ff3fcb34410df5f864c34))
- *(auth)* Send app when redeeming auth exchange ([`d4a9f3f`](https://github.com/wilsonborba/certifications/commit/d4a9f3f17f47a44e282a9b099a9fcaa87593cf49))
- *(web)* Remove custom loading shell from index.html ([`ea5ea01`](https://github.com/wilsonborba/certifications/commit/ea5ea0116518dc9f31607e0867956653b7c5eab2))
- Update build timestamp to Bangkok time (+07) ([`0b6f16e`](https://github.com/wilsonborba/certifications/commit/0b6f16ef748192dd27d781d0eee8ad033b9e17c5))
- *(release)* Prepare v1.0.0 release documentation and changelog ([`7925f0a`](https://github.com/wilsonborba/certifications/commit/7925f0add8787d9bf6413d5070a81cec7b8a73db))

### ◀️ Revert

- *(ui)* Remove version badge from top app bar ([`2eb5bb9`](https://github.com/wilsonborba/certifications/commit/2eb5bb9f0b94087c8415a605abb5c8f0d7438b1f))
<!-- generated by git-cliff -->
