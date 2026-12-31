# NovelReader-R — Recreation Process Log

This document records the chronological clean-room recreation process: public research, architectural decisions, implementation phases, verification checks, visual QA fixes, and comparisons against the documented ArcReader behavior.

---

## Clean-Room Methodology

1. **Public specification only:** Features and UX patterns were catalogued strictly from `https://arcreaders.app/` (and its public guides, `/download`, `/support`, `/press`, `/licenses`, `/privacy`, `/terms`), Google Play (`com.notasimplestudio.arcreaders`), Apple App Store (`id6762717697`) release notes (`v1.0.33`–`v1.2.23`), and user-supplied UI reference screenshots for layout hierarchy comparison.
2. **No binary reverse engineering:** No APK, Windows installer, AppImage, or `.deb` packages were downloaded, decompiled, or disassembled.
3. **Original implementation:** All architecture, Dart/Flutter source code, design tokens, icons, original sample fiction, and tests were authored from scratch.
4. **Iterative verify-and-compare:** Every feature area was verified with automated unit/widget tests and live headless browser screenshots against the documented specification and reference layout hierarchy.

---

## Phase 0–5 — Research, Clean-Room Core MVP & Initial Verification (2026-12-30)

- Created [SPEC.md](SPEC.md), [FEATURE_PARITY.md](FEATURE_PARITY.md), [SKILL.md](../SKILL.md), and [README.md](../README.md).
- Scaffolded multi-platform Flutter (`android`, `ios`, `linux`, `windows`, `web`) with pure-Dart cross-platform packages (`archive`, `xml`, `http`, `shared_preferences`, `file_picker`, `intl`).
- Built all domain models, 11 pure-Dart services, 8 paper palettes, cloth-bound covers, and Core MVP screens.
- Verified `19/19` unit/widget tests, `flutter build web --release`, `flutter build apk --debug`, and two headless browser QA passes on desktop width (`1280×712`), fixing 6 initial visual issues.
- Pushed initial milestones (`7053d2e`, `36e5ec5`, `22b2b48`, `e7a3299`).

---

## Phase 6 — Reference Screenshot UX Alignment & Mobile Portrait QA (2026-12-31)

After reviewing 9 user-provided screenshots of the original app's mobile UI, we identified structural mismatches and redesigned our clean-room screens accordingly (keeping 100% original code, NovelReader-R branding, and zero ads/coins/paywalls):

1. **Discover tab (previously missing):** Added [source_item.dart](../lib/models/source_item.dart), `SampleData.sources()`, `AppBackup.sources`, `AppController` source CRUD (`toggleSourceFavorite`, `addCustomSource`, `deleteCustomSource`), and [discover_screen.dart](../lib/ui/screens/discover_screen.dart) (`N SOURCES`, `Edit`, search bar, `Top picks` count badge, colored rounded-square source cards, globe domain, `CUSTOM` badge, star toggles).
2. **HomeShell floating dock & mini-player:** Replaced static 4-column bar with the reference-style **expanded-pill active tab dock** (`Library`, `Discover`, `Stats`, `Settings`), adjacent circular amber **`+` FAB** on Library & Discover (backed by shared [import_sheet.dart](../lib/ui/widgets/import_sheet.dart)), and **circular-cover mini-player bar** floating directly above the dock with a bottom fade scrim so scrolled items never peek sharply through the gap.
3. **Library redesign:** Added top-right circular utility buttons (`Lamp`, `Search`, `Notifications` with update count badge), `Library · N titles` + History/Sort row, serif/italic **`Continue reading`** header, scope switcher dropdown (`All`/`Web Novels`/`Books`/etc.) + category pills with warm dot & count, hero **`PICKING UP WHERE YOU LEFT OFF`** card (`CH X / Y`, progress bar + `%`, dark-on-amber `Resume reading` button), **`YOUR SHELF`** toolbar (`Pick for me`, `Arrange`, `Multi-select`, `Find series`) + 3-way **`Grid | List | Compact`** switcher, and non-overlapping top-right grid badges.
4. **Stats upgrade + dedicated Reading Progress screen:** Added `hourlySeconds` (24-hour rhythm) and `novelSeconds` (per-novel time) tracking with a 14-day baseline for period comparisons; added **`Custom`** date range picker, **`All novels`** filter, glowing gold-medal Rank card, **`YOUR 2026 IN READING`** banner, narrative comparison sentence, 2×2 metric grid, 3-way **`Chapters | Minutes | Words`** Activity bar chart, **`YOUR RHYTHM`** 24-hour histogram + `Peak hours` / `Busiest day` / `Reading pace (WPM)`, **`GENRES`** breakdown bars, and **`BOOKS IN THIS PERIOD`** list. Moved the 9×9 Rank ladder & all 55 badges into [achievements_screen.dart](../lib/ui/screens/achievements_screen.dart) opened via the Rank card `>` chevron and Settings.
5. **Settings grouped list:** Refactored [settings_screen.dart](../lib/ui/screens/settings_screen.dart) from an inline control wall into crisp icon/title/subtitle/chevron groups (`READING`, `YOUR READING`, `DATA`, `APP`, `COMMUNITY & EXTENSIONS`, `SUPPORT`), adding local reader profile row, clean-room `Offline & Ad-Free` banner, `Resume where I left off` switch toggle, focused modal sheets, and centered `NovelReader-R / Version 1.0.0 · Clean-Room Edition` footer.
6. **Mobile portrait (`412×915` / `412×880`) fixes:**
   - Test suite caught tight `Row` overflows in `LibraryScreen` (`YOUR SHELF` icons), `NovelDetailScreen` (`Contents`), `ReaderScreen` (footer & bottom bar), `StatsScreen` (rank footer, narrative header, `ACTIVITY` toggle), `HomeShell` dock pill, and `AchievementsScreen` rank footer → fixed with `Expanded`, `Flexible`, `shrinkWrap`, and `Wrap`.
   - Browser QA at `412×880` caught 7 visual polish issues (`Continue` serif fallback, overlapping `2`/`2 VOL` and `Full`/`EPUB` grid badges, hero cover bottom border margin, mini thumbnail clipping on List/Books rows, white-on-amber contrast threshold `0.45 → 0.35`, bottom gap peek-through scrim, and `"1 chapters"` / `"planToRead"` labels) → all fixed in `book_cover.dart`, `app_theme.dart`, `home_shell.dart`, `library_screen.dart`, `stats_screen.dart`, and `novel_detail_screen.dart`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`19/19` passing at `412×915`), `flutter build web --release` (WASM dry-run OK), and `flutter build apk --debug` (`21.6s`).

---

## Phase 7 — Multi-Platform Installer Packaging & GitHub Actions Releases (2026-12-31)

1. **Platform metadata & clean-room icons:**
   - Generated original warm espresso & amber cloth-book launcher icons across Android (`mipmap-*`), iOS (`AppIcon.appiconset`, RGB no alpha), Windows (`app_icon.ico` multi-size), Web (`favicon.png` & manifest icons), and Linux (`packaging/assets/novel-reader-r.png`) via [generate_icons.py](../packaging/assets/generate_icons.py).
   - Added `android.permission.INTERNET` to [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml), optional env-driven release keystore signing in [build.gradle.kts](../android/app/build.gradle.kts) (with debug fallback), and aligned display names/window titles to `NovelReader-R` across Android, iOS, Linux, Windows (`Runner.rc` ASCII-safe), and Web (`manifest.json` / `index.html`).
2. **Installer packagers:**
   - Windows: [installer.iss](../packaging/windows/installer.iss) (Inno Setup 6, per-user by default, optional desktop icon, uninstaller).
   - Linux: [build-deb.sh](../packaging/linux/build-deb.sh) (`.deb` installing under `/opt/novel-reader-r` with desktop entry and icon) and [build-appimage.sh](../packaging/linux/build-appimage.sh) (`AppImage` via `appimagetool` with `APPIMAGE_EXTRACT_AND_RUN=1`).
3. **GitHub Actions CI/CD:**
   - Added [build-installers.yml](../.github/workflows/build-installers.yml) pinned to Flutter `3.50.0` / JDK `21` (`verify` → parallel `build-android`, `build-linux`, `build-windows`, `build-ios`, `build-web` → `release` with `SHA256SUMS.txt` on `v*` tags or `workflow_dispatch`).
   - Pre-flight check caught nonexistent `libstdc++-dev` on Ubuntu 24.04 runners → replaced with `build-essential`.
   - First tag run (`52876542614`) failed in `actions/checkout@v4` with `couldn't find remote ref` because `SlimeofEnd/NovelReader-R` uses Git **SHA-256** object format (`mismatched algorithms: client sha1; server sha256`). Upgraded workflow actions to `actions/checkout@v7`, `actions/setup-java@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, and `softprops/action-gh-release@v3` (SHA-256 & Node 24 native).

