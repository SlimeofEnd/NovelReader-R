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
   - Release run `52917730295` succeeded **7/7** jobs and published **13** verified assets for `v1.0.0` (Android APKs/AAB, Windows Setup `.exe` & portable `.zip`, Linux `AppImage`/`.deb`/`.tar.gz`, iOS unsigned `.ipa`, Web `.zip`, `SHA256SUMS.txt`).

---

## Phase 8 — Reference Sub-Screens & Pill-Header Polish (2026-12-31)

After inspecting 10 additional reference screenshots from the original app (`Listening settings`, `AI features`, `Download settings`, `Storage`, `History`, `Appearance`, `Tab bar`, `Notifications`), we replaced inline modal sheets with **8 dedicated full sub-screens** sharing a floating pill header (`PillAppBar` circular `<` + pill serif title + optional trailing pill/circle):

1. **Listening settings** ([settings_subscreens.dart](../lib/ui/screens/settings_subscreens.dart)): Added `Auto-advance chapters`, `Play alongside other apps' audio`, `Open player on Listen`, `Tap to jump`, `Dim other paragraphs`, `Highlight the spoken word`, `Read chapter titles`, and `Same voice for everyone`; wired behaviors directly into `AppController` and `ReaderScreen` (inline listening snackbar when `Open player on Listen` is off, `AnimatedOpacity` dim, tap-to-jump, chapter-title reading prefix).
2. **AI features**: Added provider dropdown, obscure/show + paste API key field, model dropdown + `Enter manually` toggle, `Reasoning effort` dropdown, `Save` / `Test key` / `Remove key` actions, copyable key portal link, and local-only privacy notice (`translationApiKey` remains excluded from backups).
3. **Download settings**: Added `Download on Wi-Fi only`, `Download ahead` (`Off/5/10/20/30`), `Remove read chapters` (`Off/5/10/20`, always protecting highlighted/bookmarked chapters), `Auto-download new chapters`, and `Open book after importing` (wired into `ImportSheet`).
4. **Storage**: Added total MB summary card with stacked amber/green bar (`Novels` vs `Images`), `Image cache` row with `CACHE` badge + `Clear`, per-novel rows with covers + chapter count/size + `Clear`, and trailing `Clear all` pill.
5. **History** ([history_screen.dart](../lib/ui/screens/history_screen.dart)): Shared by both `LibraryScreen` and `SettingsScreen`; added search bar, `All | Removed` pills, chronological grouping (`THIS WEEK`, `THIS MONTH`, `EARLIER`), cover/monogram thumbnails, `Restore` buttons, and `...` menu (`Restore all removed`, `Clear history timestamps` via new `Novel.copyWith(clearLastReadAt: true)`).
6. **Appearance**: Added `Light | Dark | Auto` cards, 7 editorial swatches (`Gold`, `Terracotta`, `Rose`, `Lavender`, `Sky`, `Teal`, `Sage`) with checkmark ring + rainbow `+` custom hex dialog, `App icon` variant selector, `AMOLED black`, `E-ink high contrast` (wired into `ReaderThemePalette.resolve`), `Visual effects`, `Seasonal decorations`, plus extra paper palettes (`Sage`, `Sepia`, `Custom`).
7. **Tab bar**: Locked `Library`/`Settings`, add/swap/remove middle tabs with `Undo` snackbar toast, `Floating | Classic` radio cards, `Swipe between tabs`, and `Pull down to search`. `HomeShell` now also folds the floating dock into a compact circular active-tab pill on downward scroll.
8. **Notifications**: Clean-room `CHANNELS` only (`Download complete`, `Reading reminders`, `New chapters`) — coin reminders, subscription alerts, and community reply channels intentionally excluded.
- **Verification & QA fixes:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`20/20` passing at `412×915`), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` passed with **0 console errors** across all 8 sub-screens plus dock scroll-fold/re-expand; fixed `PillAppBar` tight pill width, `SliderThemeData` inactive track contrast, single-row 7-swatch + rainbow `+` layout on `Appearance`, and `FittedBox` monogram framing for Arabic `م` descenders on mini `BookCover` thumbnails (all 3 screens re-verified visually).

---

## Phase 9 — Floating Add Popup, FAQ, Vocabulary Toggle, Language Sheet & Tab Bar Preview (2026-12-31)

After inspecting 10 more reference screenshots (`What are you adding?`, `Add Novel`, `Book or file`, `FAQ`, `Vocabulary`, `Flashcards`, `Tab bar` `5`/`6` tabs, `Language`, `AI features` top banner):

1. **Floating 3-step Add popup ([import_sheet.dart](../lib/ui/widgets/import_sheet.dart) + [home_shell.dart](../lib/ui/home_shell.dart)):** Replaced the plain bottom sheet with a floating rounded card hovering above the dock (`+` FAB morphs to `×` while open). Step 1 (`What are you adding?`) provides inline URL `Paste`, `Web novel` / `Book or file` cards, and `FREE TO READ` pills (`Classics`, `Audiobooks`, `Comics`); Step 2 (`Add Novel`) adds `Pick a Source`, `Search novels`, and `Open in-app browser`; Step 3 (`Book or file`) organizes `EPUB / TXT` file import, `Quick paste TXT`, free public-domain catalog adapters, local Wi-Fi drop, and self-hosted `OPDS`/Calibre/Komga/Kavita info.
2. **FAQ screen ([faq_screen.dart](../lib/ui/screens/faq_screen.dart)):** Dedicated pill-header screen with expandable Q&A items (clean-room ad/coin-free answer) and a replayable 4-tip welcome guide dialog (`Show tutorial again`).
3. **Vocabulary & Flashcards ([vocabulary_screen.dart](../lib/ui/screens/vocabulary_screen.dart)):** Dedicated pill-header screen with a trailing segmented pill toggle (`TT` words list ↔ `Flashcards`), clean empty and caught-up (`Nothing due right now` + `Done`) states, tap-to-flip review, and `Again`/`Good`/`Easy` ratings.
4. **Tab bar live preview & overflow ([settings_subscreens.dart](../lib/ui/screens/settings_subscreens.dart) + [home_shell.dart](../lib/ui/home_shell.dart)):** Added live preview pill dock, `4 | 5 | 6` segmented selector, narrow-screen `More` overflow folding (`•••` button opening overflow tabs sheet + `More` badges in Settings), and `Reset to default`.
5. **Language sheet & Local Offline AI banner:** Added polished 13-language code picker bottom sheet in [settings_screen.dart](../lib/ui/screens/settings_screen.dart) (`System default` highlighted) and clean-room `Local Offline Mode` banner card (`Use Offline` button — replacing any proprietary hosted AI quota server) at the top of `AiFeaturesScreen`.
- **Verification & bug fixes:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings; resolved `prefer_final_fields` in `vocabulary_screen.dart` by advancing `_cardIndex` on `Again`), `flutter test` (`21/21` passing incl. active-tab relocation unit test), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` passed with **0 console errors** across all 6 flows; caught and fixed `PillAppBar` `Flexible`+`Spacer` truncation (`Vocabu...`/`Flashc...` → `Expanded`+`Align(centerLeft)`) and `AppController.updateSettings` active-tab index jump when resizing `visibleTabs` `4 ↔ 6`. Both fixes re-verified visually.

---

## Phase 10 — Reader Preferences Screen, Update Status, Rank Style Picker, Add a Book Hero & Vocabulary Text Size (2026-12-31)

After inspecting 10 additional reference screenshots (`Tab bar`, `Add a book`, `Channels`, `Vocabulary` `Text size` sheet, `Your reading so far`, `Update status`, and 4× `Reader` preferences):

1. **Reader preferences ([reader_settings_screen.dart](../lib/ui/screens/reader_settings_screen.dart) + [reader_screen.dart](../lib/ui/screens/reader_screen.dart)):** Replaced the modal bottom sheet with a full pill-header `Reader` screen featuring a live preview card, `SIZE` slider, horizontal `FONT` & `THEME` strips, `READING MODE`, `CLOCK` position (`Off`/`Bottom`/`Top`) + `Battery percentage`, `TEXT STYLE` (`Italic dialogue`, `Drop cap`, `Paragraph indent`, `Bilingual view`), `Gestures guide`, swipe/pinch/two-finger tap & swipe, `VOLUME KEYS`, `TAP TO SHOW THE BARS` (`1 tap`/`2 taps`), and `HOLD SELECTED TEXT` action grid (clean-room: omitted `"Ask Arc"` and server `"Chapter-end comments"`). Wired `paragraphIndent` and `tapBarsCount` into `ReaderScreen` and wrapped `_card` in transparent `Material` so `SwitchListTile` / `InkWell` ripples work without a `DecoratedBox` ancestor warning.
2. **Update status ([update_status_screen.dart](../lib/ui/screens/update_status_screen.dart)):** Dedicated pill-header screen splitting tracked web novels into `NEEDS MANUAL CHECKING` and `CHECKED AUTOMATICALLY` with a pinned bottom `Check N novels` button; fixed nullable `sourceName` handling and `_statusLabel` mapping.
3. **Rank theme style ([rank_style_screen.dart](../lib/ui/screens/rank_style_screen.dart) + [gamification_service.dart](../lib/services/gamification_service.dart)):** Added `RankDisplayStyle { journey, cultivation, off }` and 9 Xianxia cultivation realms/emblems (`cultivationName`, `cultivationEmblem`). Accessible from `Reading progress` (`Icons.tune_rounded`); updates `StatsScreen`, `AchievementsScreen` (including `realm`/`stage` footer terminology), and `SettingsScreen` subtitle.
4. **Add a book hero card ([import_sheet.dart](../lib/ui/widgets/import_sheet.dart)):** Updated step 3 title to `Add a book` with an `On this device` amber hero `Pick a file` card and `Import a folder` row; fixed missing closing brace on `_buildBookOrFileStep` and raised card `maxHeight` (`0.72` → `0.78`) with extra bottom scroll padding.
5. **Vocabulary Text size sheet ([vocabulary_screen.dart](../lib/ui/screens/vocabulary_screen.dart)):** Added `Icons.format_size_rounded` button opening a `Text size` slider bottom sheet (`80%–140%`) with live italic quote preview; applied `vocabTextScale` across both word list rows and flashcards / empty states.
6. **Clean-room exclusion:** `Channels` community forum excluded (requires central hosted server/moderation); offline local `.txt` Term Replacement remains built in.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`22/22` passing incl. Phase 10 settings round-trip + cultivation ladder unit test and extended `412×915` widget test), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` verified all 5 flows with **0 console errors**; fixed `AchievementsScreen` footer wording (`XP to next stage` / `9 realms × 9 stages`) in Cultivation mode and increased `import_sheet.dart` `maxHeight`.

---

## Phase 11 — Selection Toolbar Customizer, Listening Source/Pauses, Background Sound Screen, Library Sort/Filter & Empty State (2026-12-31)

After inspecting 10 more reference screenshots (`BUTTONS ON THE SELECTION TOOLBAR`, 3× `Listening settings`, `Bring your own books` empty state, `Wallet`, 2× `Library` Sort & Filter sheet, `Background sound`, and `Add a book to / your shelf`):

1. **Selection toolbar customizer ([reader_settings_screen.dart](../lib/ui/screens/reader_settings_screen.dart)):** Appended `BUTTONS ON THE SELECTION TOOLBAR` (`Highlight colours` toggle, `ON THE TOOLBAR`, `UNDER ...`, `HIDDEN` buckets with tap-to-move modal picker preserving user order; clean-room: omitted `"Ask Arc"`).
2. **Listening settings expansion ([settings_subscreens.dart](../lib/ui/screens/settings_subscreens.dart)):** Added `VOICE SOURCE` (`EXPERIMENTAL` pill, `On device`/`Online` toggle with `System voices`/`Natural voices` radios, `Speech engine`, `System voice` picker, and clean-room offline fallback preview card), `SPEED` presets (`0.75×–3×`, raising `ttsRate` max clamp to `3.0`), `PAUSES` (`After a sentence` and `After a paragraph`, `Voice's own` vs `Custom` ms sliders), `Character voices` toggle, `FOLLOW POSITION` (`Center`/`Top`), and `Pronunciation` rules sheet. Fixed `VoiceProfile.tone` → `VoiceProfile.style`.
3. **Background sound screen ([background_sound_screen.dart](../lib/ui/screens/background_sound_screen.dart) + [settings_screen.dart](../lib/ui/screens/settings_screen.dart)):** Replaced the bottom sheet with a full pill-header screen featuring `Ambient sounds` & `Background music` toggles with expandable Rain/Fireplace/Soft Piano sliders, `Start with the reader`, `Shuffle music`, `Lower under narration`, and a clean-room `Audio license` dialog.
4. **Library Sort & Filter sheet, cover ribbons & empty state ([library_screen.dart](../lib/ui/screens/library_screen.dart) + [book_cover.dart](../lib/ui/widgets/book_cover.dart) + [novel.dart](../lib/models/novel.dart)):** Added `ReadingStatus.marinating` and `ReadingStatus.dropped`, optional top-left colored status ribbons on `BookCover`, expanded `ShelfSort` (6 modes), built the rich Sort & Filter bottom sheet (`SHELF`, `SORT LIBRARY`, `Merge duplicate novels`, `Downloaded only`, `Hide finished`, `SHOW READING STATUS` ribbon chips, `Ribbons on covers`, `Keep current read in the grid`, `Stack series`, `Find series...`, pinned `Show N titles` CTA), and replaced the empty shelf text with the `Bring your / own books` 3-spine + amber `+` illustration (`Add a book` + `Browse free libraries`).
5. **Add a book editorial header ([import_sheet.dart](../lib/ui/widgets/import_sheet.dart)):** Added `startInBookStep` parameter and upgraded step 3 to the two-line serif + italic amber `Add a book to / your shelf` header.
6. **Clean-room exclusion:** `Wallet` (`coins`, `Daily streak` payouts, `Watch an ad`, `Read to earn`) excluded completely — `NovelReader-R` remains ad-free and monetization-free.
- **Verification & polish:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`23/23` passing), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` verified all 5 flows with **0 console errors**; fixed empty-shelf hero card hiding (`entries.isNotEmpty`) so `Bring your own books` CTAs appear cleanly above the fold and fixed singular/plural copy for `Downloaded only` / `Hide finished`.

---

## Phase 12 — Shelf Switcher Pill, Dynamic Source Filter, Public-Domain Libraries Sheet & Expanded Reader Controls (2026-12-31)

After inspecting 9 more reference screenshots (`SOURCE` filter sheet, `Reader` typography/layout, `Add a book` lower section, `Public-domain libraries`, `Account`, `Reader` page labels/chapter length/auto-turn, `Update status`, `Library` 3-icon switcher pill, and `Reader` scroll/tap zones):

1. **Library 3-icon switcher pill & dynamic `SOURCE` filter ([library_screen.dart](../lib/ui/screens/library_screen.dart)):** Replaced the shelf type dropdown with the inline 3-icon segmented pill (`All` | `Web novels` | `Books`), and added `Filter by source` inside `Sort & Filter` opening a dynamic `SOURCE` multi-select bottom sheet (`All sources` + live per-source counts + checkboxes + pinned `Show N titles` CTA; zero hardcoded scraper sites).
2. **Public-domain libraries sheet ([public_domain_sheet.dart](../lib/ui/widgets/public_domain_sheet.dart) + [import_sheet.dart](../lib/ui/widgets/import_sheet.dart)):** Added the `FREE TO DOWNLOAD / Public-domain libraries` modal bottom sheet with 6 monogram cards (Project Gutenberg, Standard Ebooks, Internet Archive, ManyBooks, Global Grey, Public Domain Library) copying official HTTPS URLs for offline EPUB import; wired from both `Add a book` (`Public domain libraries`) and empty shelf (`Browse free libraries`).
3. **Expanded Reader preferences ([reader_settings_screen.dart](../lib/ui/screens/reader_settings_screen.dart) + [settings.dart](../lib/models/settings.dart)):** Added `Match device`, `ALIGN` (`Left`/`Justify`), `PARAGRAPH SPACING`, `LINE SPACING`, `MARGIN`, `TOP & BOTTOM`, `CHAPTER-END NOTE` (local only), `PAGE LABELS` (`Chapter line`, `Page number`), `CHAPTER LENGTH` (`Off`/`Words`/`Time`), `AUTO-TURN`, `SCREEN READER TOOLBAR`, `INFINITE SCROLL`, `TAP SCROLL` (slider raised to `100%` + `Short`/`Half page`/`Full page`), and `TAP ZONES` (`Bottom only`/`Top + bottom`/`Off`).
4. **Update status & Add a book lower section:** Confirmed existing Phase 10/11 implementations already match both reference screenshots.
5. **Clean-room exclusion:** Cloud `Account` screen (`email`, `Library synced`, `Name effect`, `Wardrobe`) excluded completely — `NovelReader-R` stays strictly local-only with zero accounts or cosmetic monetization.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`24/24` passing incl. Phase 12 settings round-trip + `tapScrollFraction` `1.0` bound), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` verified all 4 flows with **0 console errors** (`Bring your own books` CTAs confirmed cleanly above the fold, 6 monogram cards on `Public-domain libraries`, `SOURCE` filter sheet, and all new `Reader` sections).

---

## Phase 13 — Discover Language/Hidden Sections, Cross-Platform In-App Browser & Add Novel Sheet (2026-12-31)

After inspecting 10 more reference screenshots showing the `Discover` source directory layout, in-app browser chrome, and `Add Novel` bottom sheet:

1. **Discover directory upgrades ([discover_screen.dart](../lib/ui/screens/discover_screen.dart) + [source_item.dart](../lib/models/source_item.dart) + [sample_data.dart](../lib/services/sample_data.dart)):** Added `isHidden` persistence, collapsible language sections (`English`/`EN`, `Japanese`/`JA`), `Top picks` count badge, `Custom` section, collapsible `Hidden N` section (with eye hide/unhide icons and delete controls in `Edit` mode), additional clean-room public-domain/open-fiction sources (`Standard Ebooks`, `Internet Archive`, `ManyBooks`, `Global Grey`, `Public Domain Library`, `Wikisource`, `LibriVox`), and bottom 3 action cards (`Add a custom source`, `Open web browser`, `Request a source`).
2. **Cross-platform `InAppBrowserScreen` ([in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart) + [app_controller.dart](../lib/state/app_controller.dart)):** Built a pure-Flutter in-app browser with zero extra native WebView dependencies (safe across Android, iOS, Windows, Linux, and Web CI), featuring circular `×` close (clearing active snackbars before popping), editable pill URL bar with lock, ellipsized display, shield tooltip, and reload, `<`/`>` history stack, amber `Add to favorite source` / `Add to Library` toggle, interactive offline `demo://` catalog storefront (4 original sample titles), and live public HTTP HTML reader (8s timeout, zero login/paywall bypass).
3. **`Add Novel` bottom sheet ([in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart) + [import_sheet.dart](../lib/ui/widgets/import_sheet.dart)):** Added URL input + clipboard paste + amber `Go` button, `BookCover` preview card, source/chapter count summary, pinned amber `Add to Library` CTA with `Open` action into `ReaderScreen`, and wired `Open in-app browser` from `import_sheet.dart`.
4. **Clean-room exclusion:** Commercial aggregator, ad-walled, and pirate/profanity scraper sites observed in reference screenshots were strictly excluded.
- **Verification & polish:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (`25/25` passing incl. Phase 13 unit & widget flows), `flutter build web --release` (WASM dry-run OK). Headless browser QA at `412×880` verified all screens with **0 console errors** (`final_step_42.png` and `final_step_58.png`) and verified 4 follow-up polish fixes:
  - Added breathing room between `demo://signal-horizon`, `CUSTOM` badge, and compact `Edit`-mode icons (`discover_screen.dart`).
  - Adjusted `BookCover` padding and title font size for `96–110px` covers so `"Clockwork"` stays on one line (`book_cover.dart`).
  - Added unfocused URL ellipsis rendering and `6px` spacing before the shield icon (`in_app_browser_screen.dart`).
  - Floated browser snackbars (`margin.bottom: 84`) cleanly above the bottom `<`/`>` and `Add to Library` bar (`in_app_browser_screen.dart`).

---

## Phase 14 — Real Entry/TOC Extraction, On-Demand Chapter Fetching & Add Custom Source Sheet (2026-12-31)

User reported that the app was unable to fetch novel entries and chapters properly and attached 6 reference screenshots showing live entry metadata/TOC, `OTHER SOURCES`, the novel detail `...` menu, `Add Novel` chapter detection, and `Add Custom Source`.

1. **Root causes fixed:**
   - Bare `http.get` calls lacked `User-Agent`/`Accept-Language` headers and charset-aware decoding; `<nav>`/`<footer>` noise polluted paragraphs; `RoyalRoadAdapter` was an empty subclass; `GenericHtmlSourceAdapter` dumped pages into 1 chapter with no metadata/cover/TOC.
   - `InAppBrowserScreen` didn't reuse site adapters and had a stubbed `Go` handler that closed the sheet instead of fetching live entry previews.
   - `ReaderScreen` never fetched undownloaded chapter URLs, `checkUpdatesForNovel` simulated a fake `"New Dispatch"` chapter, `BookCover` never rendered `novel.coverUrl`, and `.txt` imports used `String.fromCharCodes(bytes)` instead of UTF-8 decoding.
2. **Shared HTML & adapter engine ([html_utils.dart](../lib/services/html_utils.dart) + [web_novel_importer.dart](../lib/services/web_novel_importer.dart)):**
   - Added `HtmlUtils` (browser-like headers for public HTML, charset-aware decoding, named/decimal/hex entity decoding with typographic curly quotes, layout-chrome stripping, OpenGraph/JSON-LD extraction, balanced element extractor, anti-bot challenge detection — never bypasses logins, paywalls, or anti-bot gates).
   - Implemented real public-HTML adapters for **Royal Road**, **Archive of Our Own (AO3)**, **Scribble Hub**, **Syosetu**, **Kakuyomu**, and smart chronological **GenericHtmlSourceAdapter** (auto-reversing newest-first TOCs).
3. **On-demand chapter fetching, batch downloads & real refresh ([app_controller.dart](../lib/state/app_controller.dart) + [reader_screen.dart](../lib/ui/screens/reader_screen.dart) + [novel_detail_screen.dart](../lib/ui/screens/novel_detail_screen.dart) + [book_cover.dart](../lib/ui/widgets/book_cover.dart)):**
   - Added `fetchChapterIfNeeded`, `downloadChaptersBatch` (up to 25 pending chapters with polite 120ms spacing), and `refreshNovelFromSource` (preserving Completed status & reading position).
   - Added loading/retry UI in `ReaderScreen`, download progress bar + `Open source page` / `Mark all read` menu items + `Online · tap to fetch` badges in `NovelDetailScreen`, remote `coverUrl` rendering with cloth fallback in `BookCover`, and UTF-8 `.txt` import decoding in `import_sheet.dart`.
4. **In-app browser & Discover upgrades ([in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart) + [discover_screen.dart](../lib/ui/screens/discover_screen.dart)):**
   - Wired `InAppBrowserScreen` to `webImporter.parseHtmlEntry(...)`, prioritized chapter/story links over nav links, made `Add Novel` `Go` fetch real entry previews inline, and switched the bottom CTA to `Add to Library` automatically when a multi-chapter TOC is detected.
   - Upgraded `Add Custom Source` from a plain `AlertDialog` to the `DISCOVER / Add Custom Source` modal bottom sheet matching the reference layout.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**26/26 passed**, including `MockClient` HTML fixture tests for Royal Road, AO3, generic reversed TOC, anti-bot 403 rejection, lazy chapter fetch, and live update refresh), and `flutter build web --release` (WASM dry-run OK). Headless mobile QA (`412×880`, **0 console errors**, `final_step_38.png`) verified the `Add Custom Source` bottom sheet, `(3 ch)` floating snackbar, and `NovelDetailScreen` `...` menu.

---

## Phase 15 — Empty Fresh-Install Library & Upgrade Purge of Bundled Sample Books (2026-12-31)

User requested removing the pre-installed sample books bundled with installation:

1. **Empty fresh installs ([app_controller.dart](../lib/state/app_controller.dart) + [sample_data.dart](../lib/services/sample_data.dart)):** Renamed `_seedSampleData()` → `_seedInitialState()` so fresh installs start with **0 novels, 0 highlights, 0 bookmarks, 0 chapter notes, 0 term rules, 0 glossary entries, 0 vocab cards, and empty reading activity** (rendering the `"Bring your own books"` empty shelf state immediately), while keeping default categories and the Discover source directory.
2. **Automatic upgrade cleanup:** Added `SampleData.bundledNovelIds` (`novel-lantern-coast-1`, `novel-lantern-coast-2`, `book-orbital-almanac`, `novel-arabic-sample`) and matching bundled annotation ID sets; `_purgeBundledSamples()` runs on `init()` when loading saved state from v1.0.0–v1.2.0 installs and persists once if anything was removed, strictly preserving every user-added book, note, highlight, and stat.
3. **Test fixtures kept separate:** Kept `SampleData.novels()` etc. solely as test fixtures for unit tests in `test/services_test.dart`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**27/27 passed**, including new fresh-install empty-state and upgrade-purge tests in `services_test.dart`, and updated `widget_test.dart` starting from the empty shelf before adding `The Clockwork Meridian`), and `flutter build web --release` (WASM dry-run OK).

---

## Phase 16 — Real Embedded WebView Browser, Multi-Source Novel Search & EPUB-Backed Adapters (2026-12-31)

User reported that website scraping and searching features were not working at all. Live probes against public endpoints confirmed why:
- `Discover`'s search bar only filtered the local source list and never searched websites.
- `royalroad.com`, `scribblehub.com`, and `novelupdates.com` returned `HTTP 403` Cloudflare challenges to bare HTTP requests, and `InAppBrowserScreen` used regex HTML dumping instead of a real JS-capable WebView.
- Official public APIs (`gutendex.com`, `api.syosetu.com/novelapi/api/`), `standardebooks.org`, and `kakuyomu.jp` (`__NEXT_DATA__`) all returned `HTTP 200`.

### Changes Implemented
1. **Real embedded WebView (`webview_flutter: ^4.14.1` + `url_launcher: ^6.3.3`) ([in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart)):**
   - Mounts a real `WebViewWidget` on Android & iOS (full JS, cookies, site search bars, pagination, real `<`/`>` history, reload, progress bar).
   - Inspects the live rendered DOM via `runJavaScriptReturningResult` on page load and before opening `Add Novel`, feeding it into `webImporter.parseHtmlEntry(...)`.
   - Adds `Open in system browser` (`url_launcher`) in the menu and on the Windows/Linux/Web live-fetch fallback card (never auto-solves or auto-bypasses CAPTCHAs/anti-bot gates).
2. **Multi-source live search ([novel_search_service.dart](../lib/services/novel_search_service.dart) + [discover_screen.dart](../lib/ui/screens/discover_screen.dart)):**
   - Added `NovelSearchService` querying **Gutendex** (Project Gutenberg JSON API with direct EPUB3 URLs), **Syosetu Narou JSON API**, **Standard Ebooks**, and **Kakuyomu**.
   - Added `SEARCH ON WEBSITES` chips opening exact site search result pages inside `InAppBrowserScreen` for Royal Road, Scribble Hub, AO3, Novel Updates, Gutenberg, Standard Ebooks, Syosetu, Kakuyomu, Wikisource, Internet Archive, and custom sources.
3. **EPUB-backed & `__NEXT_DATA__` adapters ([web_novel_importer.dart](../lib/services/web_novel_importer.dart) + [app_controller.dart](../lib/state/app_controller.dart)):**
   - Added `ProjectGutenbergAdapter` and `StandardEbooksAdapter` downloading official `.epub` archives parsed offline by `EpubParser` (plus `AppController.importEpubFromUrl`).
   - Upgraded `KakuyomuAdapter` to parse Next.js `__NEXT_DATA__` Apollo state for accurate title, author, synopsis, and episode TOCs.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**28/28 passed**, including `MockClient` tests for Gutendex, Syosetu API, Standard Ebooks HTML/EPUB, Gutenberg EPUB, Kakuyomu `__NEXT_DATA__`, and site search URLs), and `flutter build web --release` (WASM dry-run OK).

---

## Phase 17 — Chapter Content Extraction Fallback & Novel Detail / More Menu UI Rebuild (2026-12-31)

User provided 3 reference screenshots showing the original book detail screen (`1ke89z.jpg`), `...` More Menu modal bottom sheet (`893b6t.jpg`), and library view (`06aoug.jpg` — already matched), and reported that imported web novels showed chapter counts without loading chapter text.

### Root Cause of Empty Chapter Text
- `InAppBrowserScreen` used the real Android/iOS `WebViewWidget` to inspect rendered DOMs and extract TOCs, whereas `ReaderScreen` / `AppController.fetchChapterIfNeeded` only used bare `http.Client.get(uri)` (which fails with HTTP 403 or empty JS shells on those exact sites).
- `GenericHtmlSourceAdapter._extractMainContentFragment` only matched a small set of selectors and lacked a Readability-style fallback for unknown wrappers or site redesigns.

### Changes Implemented
1. **Multi-selector + Readability prose-density chapter extractor ([web_novel_importer.dart](../lib/services/web_novel_importer.dart)):**
   - Expanded `_extractMainContentFragment` to 34 real-world chapter containers (including `#chr-content`, `.chr-c`, `#chapter-c`, `.cha-words`, `.cha-content`, `#showtxt`, `[itemprop="articleBody"]`, etc.), picking the highest-prose match.
   - Added `_extractBestProseContainer(html)` scoring up to 120 `div`/`section`/`article` blocks by prose length minus link density (skipping `comment`, `sidebar`, `menu`, `footer`, `navbar`, `breadcrumb`, rejecting link density `> 0.35`).
   - Exposed `WebNovelImporter.parseChapterHtml(html, uri)` with automatic fallback to `GenericHtmlSourceAdapter` when a site-specific adapter returns empty paragraphs.
2. **Automatic WebView chapter fallback + manual `Save chapter` mode ([webview_html_loader.dart](../lib/ui/widgets/webview_html_loader.dart), [reader_screen.dart](../lib/ui/screens/reader_screen.dart), [in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart), [app_controller.dart](../lib/state/app_controller.dart)):**
   - Added `WebViewHtmlLoader` (`Positioned(-2, -2, 1×1)` + `IgnorePointer` + `Opacity(0.01)` so Android WebView actually creates a surface and executes JS) with 4-attempt hydration retry and `HtmlUtils.looksLikeChallengePage` checks.
   - Added `AppController.saveRenderedChapterHtml(...)` and wired `ReaderScreen._ensureChapterLoaded` to mount `WebViewHtmlLoader` automatically on Android/iOS when HTTP returns empty/blocked content.
   - Added `saveToNovelId` / `saveToChapterIndex` + `Save chapter` CTA to `InAppBrowserScreen` (plus `rawHtml` capture in HTTP mode) so users can also manually open a chapter page and tap `Save chapter` after reviewing it (zero anti-bot bypasses).
3. **`NovelDetailScreen` & `...` More Menu recreation ([novel_detail_screen.dart](../lib/ui/screens/novel_detail_screen.dart)):**
   - Rebuilt `NovelDetailScreen` with blurred cover backdrop, floating circular top bar (back, Story so far, chapter search modal, share/copy link, more), cover + serif title + author + `Set status` pill picker, 3-column `CHAPTERS | READ | STATUS` bar, `Story tools` / `Source` pills (clean-room replacement for central `Discussions`), expandable italic serif synopsis with `Show more`/`Show less`, `Chapters · N` with `Go to ch. X` / sort / refresh, `Ch 1 - 100` range accordion + `All`/`Unread`/`Read`/`Saved` filter dropdown, and floating `Listen | Continue Ch.X | Download` bottom bar.
   - Rebuilt the `...` More Menu modal bottom sheet with drag handle, top 2-column `Bookmarks` + `Notebook` bento cards, grouped card 1 (`Edit details`, `Term replacement`, `Translate title & chapter list` switch, `Open source page` w/ domain subtitle), grouped card 2 (`Export Notebook (.md)` — honest label instead of unimplemented EPUB export, `Download chapters` w/ pending count, `Mark all read`, `Add to category`), and destructive coral `Remove from library` card with Undo snackbar.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 non-deprecation warnings), `flutter test` (**30/30 passed**, incl. new unit tests for `#chr-content`, `.cha-words`, Readability scoring, dedicated-adapter fallback, and `saveRenderedChapterHtml`), `flutter build web --release` (WASM dry-run OK), and mobile browser QA (`412×880`, host-verified `final_step_24.png` showing the `...` More Menu modal bottom sheet with zero clipping/overflows/console errors).

---

## Phase 18 (`v1.4.0`) — Recreated Chapter Reader UI, 3-Tab Display Sheet, Background Textures, Inline TTS Dock, Translate Sheet & Platform Compatibility (2027-01-01)

User provided 10 reference screenshots of the opened chapter experience (`8pweez.jpg` through `49623o.jpg`) and asked to recreate the reader UI, improve codebase modularity & compatibility, verify everything, push `v1.4.0`, and build a GitHub Release.

### Changes Implemented
1. **Modular Reader Architecture ([reader_screen.dart](../lib/ui/screens/reader_screen.dart), [reader_background.dart](../lib/ui/widgets/reader_background.dart), [reader_display_sheet.dart](../lib/ui/widgets/reader_display_sheet.dart), [reader_translate_sheet.dart](../lib/ui/widgets/reader_translate_sheet.dart)):**
   - **Recreated `ReaderScreen` (`8pweez.jpg`, `xgmerl.jpg`):** Editorial top bar (`<`, book title + serif chapter title, Search, Sparkles, Cloud Download/Done), centered italic chapter title heading with hairline rule, 5-icon bottom bar (`Bookmark`, `Notes` replacing server `Comments`, `Listen`, `Chapters`, `Display`), `< CH X | slider | % | CH Z >` scrubber, centered `Auto-turn` toggle + live clock, inline TTS mini-player dock (`1 / N`, transport controls, Sleep timer, Speed, Settings, Close `×`), warm paragraph highlight card, clean word-level highlight spacing, `Slide`/`Curl`/`Fade`/`Cover` page effects, optional haptic page turns, and desktop/web keyboard shortcuts (`ArrowLeft`/`ArrowRight`, `PageUp`/`PageDown`, `Space`, `Escape`).
   - **3-tab `Display` sheet (`jzcz8t.jpg`–`t73p2d.jpg`):** `Text` (Size, Font chips, Left/Justify, Tight/Normal/Loose/Custom spacing & margins, Auto/Custom top & bottom, Italic dialogue, Drop cap, Paragraph indent), `Look` (4×2 theme grid incl. new `Void` theme + custom hex theme, `Match device`, 11 procedural asset-free canvas textures `Dusk`–`Linen` with automatic contrast safety via `resolveReaderCanvasPalette`), and `Reading` (Scroll/Pages, Chapter line, Page number, Bilingual view, Page effect, Vibrate on page turn, Battery percentage, Auto-turn, Chapter length, Tools: Term replacement / Speed Read / Toolbar buttons, This chapter: Reload chapter & clean-room `Open source page` replacing server `Report this chapter`).
   - **`Translate this chapter` sheet (`49623o.jpg`):** `Translate`/`Polish` toggle, `AI (BYOK)`/`Offline` mode toggle, language dropdown, batch chapter translation, `Summarize` (local extractive or BYOK AI), `All chapters`, `Story so far`, `Auto-translate`, `Translate title & chapter list`, `Glossary`, and custom tone/style `Instructions`.
2. **Codebase & Platform Compatibility:**
   - Added 6 backward-compatible `ReaderSettings` fields (`readerBackgroundTexture`, `pageEffect`, `vibrateOnPageTurn`, `autoTranslateChapters`, `translationInstructions`, `translationMode`), `ReaderThemePreset.voidDark`, and `ReaderFontOption.lora`/`georgia` while keeping existing JSON enum names intact ([settings.dart](../lib/models/settings.dart), [app_theme.dart](../lib/theme/app_theme.dart)).
   - Added HTTP timeout (`25s`), empty-choices guard, `instructions`, `offlineOnly`, and `summarizeChapter` in [translation_service.dart](../lib/services/translation_service.dart) + `translateChapter`/`summarizeChapter` in [app_controller.dart](../lib/state/app_controller.dart).
   - Added `<queries>` `https`/`http` `VIEW` intents in [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml) and `LSApplicationQueriesSchemes` in [Info.plist](../ios/Runner/Info.plist) so `url_launcher` works reliably on Android 11+ and iOS.
   - Bumped version to `1.4.0+6` across `pubspec.yaml`, `packaging/windows/installer.iss`, and `settings_screen.dart`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 non-deprecation warnings), `flutter test` (**33/33 passed**, incl. v1.4.0 settings/legacy JSON, texture contrast flip, chapter batch translation, offline summary, and updated widget test covering the new 5-icon bar, 3-tab Display sheet, and Translate sheet), `flutter build web --release` (WASM dry-run OK), and mobile browser QA (`412×880`, host-verified `final_step_60.png` showing the Sepia Reader, editorial top bar, centered italic heading, inline TTS dock, highlighted paragraph, 5-icon bottom bar, scrubber, and `Auto-turn` footer with zero overflows or console errors). Also polished TTS word-highlight trailing space separation and `"Library · 1 title"` singular grammar after QA.

---

## Phase 19 — Play Store Feature Parity Gap Fill (Zero "Pro" Labels / Zero Paywall) (2027-01-01)

User pasted the official Play Store description and asked to compare it against `v1.4.0`, implement every missing feature, and recreate "Pro" features **without** naming them "Pro" or adding any paywall, ads, coins, or mandatory sign-up.

### Gaps Identified & Implemented
1. **Real cross-platform TTS audio & device voice picker ([native_tts_engine.dart](../lib/services/native_tts_engine.dart), [tts_engine.dart](../lib/services/tts_engine.dart), [listening_screen.dart](../lib/ui/screens/listening_screen.dart), [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml)):**
   - Added `flutter_tts: ^4.2.5` + `NativeTtsBridge` speaking real audio on Android, iOS (`setSharedInstance(true)` + `IosTextToSpeechAudioCategory.playback`), macOS, Windows, and Web SpeechSynthesis, with safe fallback to `SimulatedTtsEngine` on Linux and headless unit tests.
   - Added `android.intent.action.TTS_SERVICE` `<queries>` intent on Android.
   - Wired `refreshDeviceVoices()` and a `DEVICE VOICES` section into `ListeningScreen`'s voice picker and updated `AppController.currentVoiceForCurrentParagraph()` to surface selected `device::` voice names & locales cleanly.
   - Renamed `online-cast-beta` / `'Studio Cast (Beta)'` → `online-cast-neural` / `'Neural Cast'` and raised `_rate` clamp to `3.0×` (zero `"Pro"` labels).
   - *Honest limitation:* Full OS lock-screen MediaSession notification cards / hardware media button controls still require a native foreground-service host (`audio_service` + `MainActivity`), which is not bundled yet.
2. **Unlimited batch chapter downloads + live cancel ([app_controller.dart](../lib/state/app_controller.dart), [novel_detail_screen.dart](../lib/ui/screens/novel_detail_screen.dart)):**
   - Removed the `25`-chapter UI cap in `NovelDetailScreen` (`all: true` default), updated More Menu and FAB labels to `Download all chapters`, and added a live `Cancel` button next to the download progress indicator via `cancelBatchDownload()`.
3. **Per-novel sharded offline storage ([storage_service.dart](../lib/services/storage_service.dart)):**
   - Upgraded from a single `novelreader_r_state_v1` JSON blob to `novelreader_r_meta_v2` + `novelreader_r_novel_<id>` with automatic one-shot migration, orphan shard GC on removal, and full cleanup in `clearAll()`.
4. **Encrypted cross-device sync — no account required ([sync_service.dart](../lib/services/sync_service.dart), [sync_screen.dart](../lib/ui/screens/sync_screen.dart), [settings_screen.dart](../lib/ui/screens/settings_screen.dart)):**
   - Added `cryptography: ^2.9.0` + `EncryptedSyncService` (`AES-256-GCM` + `PBKDF2-HMAC-SHA256`, `100_000` iterations, random 16-byte salt & 12-byte nonce, envelope `'novelreader-r-enc-v1'`).
   - Added `CrossDeviceSyncScreen` under `Settings → DATA` offering encrypted clipboard bundle transfer and optional self-hosted HTTPS/LAN `PUT`/`GET` sync with `Merge`/`Replace` modes (enforcing `isAllowedOpdsEndpoint`).
5. **Free escalating daily check-in rewards ([stats.dart](../lib/models/stats.dart), [gamification_service.dart](../lib/services/gamification_service.dart), [library_screen.dart](../lib/ui/screens/library_screen.dart)):**
   - Added `dailyRewardStreak`, `lastRewardClaimDate`, and `bonusXp` (backward-compatible JSON defaults), 7-day XP ladder (`+20, +30, +45, +60, +80, +100, +150 XP`), `claimDailyReward()`, and the `Daily check-in reward` bottom sheet on Library's Reading Lamp button.
6. **Vocabulary quiz mini-game & Discover genre chips ([vocabulary_screen.dart](../lib/ui/screens/vocabulary_screen.dart), [discover_screen.dart](../lib/ui/screens/discover_screen.dart)):**
   - Added a 4th pill icon (`Mini-game quiz`) with multiple-choice quiz mode directly inside `VocabularyScreen`.
   - Added horizontally scrollable `POPULAR GENRES` quick-search chips in `DiscoverScreen` (17 genres from the Play Store list; intentionally omits the mature `Harem` tag and does not hardcode pirate aggregator sites like `NovelFull` or `AllNovel`).
- **Bug fixes caught during Phase 19 integration:** Replaced non-existent `c.currentStreak` with `GamificationService.currentStreak(c.activity)` in `library_screen.dart`, guarded `NativeTtsBridge.speak().then` simulation fallback by `novelId` & `chapterIndex`, and fixed `AppBackup(exportedAt: ...)` in `services_test.dart`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings; 1 pre-existing `prefer_initializing_formals` info in `sync_service.dart` kept to preserve named `client` API), `flutter test` (**37/37 passed**), `flutter build web --release` (succeeded in 70.4s; note upstream `flutter_tts 4.2.5`'s `flutter_tts_web.dart` emits 3 WASM dry-run JS interop warnings, while the standard JS Web release bundle runs cleanly), and mobile browser QA (`412×880`, host-verified `final_step_30.png`, zero console errors/overflows/Pro labels across `Daily check-in reward`, `Discover → POPULAR GENRES`, and `Settings → Cross-device sync`).

---

## Phase 20 — Expandable Scope Switcher Pill & In-App Free Classics / Public-Domain Libraries (2027-01-02)

User supplied 10 comparison screenshots (`ky3wj6.jpg`–`qwmbcv.jpg`) pointing out two UX gaps:
1. Library's shelf scope switcher showed 3 icons permanently instead of 1 compact icon + chevron pill that elongates on tap (`t5zmum.jpg`).
2. `Public-domain libraries` / `Free classics` only copied links or showed an info dialog instead of opening the native Project Gutenberg catalog (`qnxker.jpg`) and opening the other 5 libraries directly inside the in-app browser (`qxgmz4.jpg`–`oaouem.jpg`).

### Changes Implemented
1. **Compact expandable scope switcher pill ([library_screen.dart](../lib/ui/screens/library_screen.dart)):**
   - Replaced the always-expanded 3-icon switcher with `_buildScopeSwitcherPill` using `AnimatedSize`: collapsed by default to `[active icon + unfold_more_rounded]` left of the hairline divider; tapping smoothly elongates into `All`, `Web novels`, and `Books` options; picking any option selects it and collapses back.
2. **Native `Free classics` catalog ([novel_search_service.dart](../lib/services/novel_search_service.dart), [free_classics_screen.dart](../lib/ui/screens/free_classics_screen.dart)):**
   - Extracted shared `_parseGutendexResponse` and added `NovelSearchService.browseGutendex({query, language, limit})` returning popular Project Gutenberg books with covers, authors, and direct EPUB URLs.
   - Built `FreeClassicsScreen` with `PillAppBar`, debounced `Title or author` search, 7 language filter pills (`English`, `Français`, `Deutsch`, `Español`, `Italiano`, `Português`, `日本語`), `MOST POPULAR`/`SEARCH RESULTS` list with book cover thumbnails (and monogram fallback), 1-tap EPUB download via `AppController.importEpubFromUrl` (spinner → checkmark + `Open` snackbar), and clean retry/`Open website` fallback on offline/CORS errors.
3. **Open all public-domain libraries in-app ([public_domain_sheet.dart](../lib/ui/widgets/public_domain_sheet.dart), [import_sheet.dart](../lib/ui/widgets/import_sheet.dart)):**
   - Updated `showPublicDomainLibrariesSheet` (wrapped cleanly in `Material`) to accept `AppController`: tapping **Project Gutenberg** opens `FreeClassicsScreen`; tapping **Standard Ebooks**, **Internet Archive**, **ManyBooks**, **Global Grey**, or **Public Domain Library** opens `InAppBrowserScreen` directly inside the app. Kept a secondary copy-link icon button on each card.
   - Wired the **Free classics** row inside `import_sheet.dart`'s `Book or file` step straight to `FreeClassicsScreen`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**38/38 passed**, incl. updated expand→select→collapse scope pill assertions in `widget_test.dart` and new `browseGutendex` unit test in `services_test.dart`), `flutter build web --release` (`72.1s`), and mobile browser QA (`412×880`, host-verified `final_step_20.png`, zero console errors or `RenderFlex` overflows across collapsed/expanded/re-collapsed scope pill, 6-card `Public-domain libraries` sheet, and `Free classics` screen). (Note: the sandboxed Chromium network timed out reaching `gutendex.com`, confirming the clean retry + `Open website` fallback state.)

---

## Phase 21 — Native `Free audiobooks`, `Free comics` (Pepper&Carrot CC BY 4.0), `ComicReaderScreen`, `Free comic sites` Sheet & `Browse the web` (2027-01-02)

User supplied 9 reference screenshots (`jdw6s6.jpg`–`wmcmqf.jpg`) from the `Add a book → Free books` section of the original app.

### Changes Implemented
1. **Official Public Catalog Client ([free_catalog_service.dart](../lib/services/free_catalog_service.dart)):**
   - Added `FreeCatalogService.browseLibriVox` querying Internet Archive's public JSON API (`collection:librivoxaudio`, sorted by `downloads desc`) with Solr string/list normalization, runtime formatting (`"01:12:45"` → `"1h 12m"`), and cover URLs (`https://archive.org/services/img/<id>`).
   - Added `FreeCatalogService.fetchPepperCarrotEpisodes` implementing the official Pepper&Carrot `130_API.html` schema (`https://www.peppercarrot.com/0_sources/episodes.json`), sorted newest-first with exact cover/page URL builders and language labels.
2. **Native `Free audiobooks` screen ([free_audiobooks_screen.dart](../lib/ui/screens/free_audiobooks_screen.dart)):**
   - `PillAppBar` with trailing globe-search button (`librivox.org` in-app), `Title or author` search, 7 language pills, `MOST POPULAR` list with cover thumbnails + `Author · runtime`, and `↓` saving `SourceKind.audiobook` items to Library (opening Internet Archive's built-in HTML5 MP3/M4B player & downloads in `InAppBrowserScreen` — honestly noted without fabricating a native MP3 engine).
3. **Native `Free comics` & `ComicReaderScreen` ([free_comics_screen.dart](../lib/ui/screens/free_comics_screen.dart), [comic_reader_screen.dart](../lib/ui/screens/comic_reader_screen.dart)):**
   - 2-column grid of Pepper&Carrot CC BY 4.0 episodes with horizontal language filter pills, dark circular `↓` download buttons (amber checkmark once added), CC BY 4.0 attribution footer, and the **`Free comic sites`** bottom sheet opening **Digital Comic Museum** and **Comic Book Plus** directly inside `InAppBrowserScreen`.
   - Clean-room vertical webtoon `ComicReaderScreen` with `InteractiveViewer` pinch-to-zoom, toggleable `PillAppBar`, and source fallback.
4. **Menu & Shelf Routing ([import_sheet.dart](../lib/ui/widgets/import_sheet.dart), [library_screen.dart](../lib/ui/screens/library_screen.dart)):**
   - Wired `Free audiobooks`, `Free comics`, and added the 5th `Free books` row **`Browse the web`** (`Open any site in-app`, matching `gtl91a.jpg` / `wmcmqf.jpg`).
   - Updated `LibraryScreen._openNovel` / `_openReader` to route `SourceKind.comic` → `ComicReaderScreen` and `SourceKind.audiobook` → `InAppBrowserScreen`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**39/39 passed**, incl. new `FreeCatalogService` unit test verifying LibriVox + Pepper&Carrot parsing & URL generation), `flutter build web --release` (`75.6s`), and mobile browser QA (`412×880`, host-verified `final_step_18.png`, zero `RenderFlex` overflows across all 5 `Free books` rows, `Free audiobooks`, `Free comics`, and `Free comic sites`). During web QA, live `archive.org` LibriVox titles loaded cleanly (`"The Heart of a Mystery"`, `"William Again"`), while browser CORS blocked `archive.org/services/img/*` cover images and `peppercarrot.com/0_sources/episodes.json` (native Android/iOS/Windows/Linux builds are unaffected; web shows clean fallback + `More free comic sites`).

---

## Phase 22 — Chapter Scraper Bug Fixes & Clean-Room FanFicFare-Compatible Adapters (2027-01-02)

User reported chapter scraping was failing and referenced FanFicFare's public `SupportedSites` wiki list (`https://github.com/JimmXinu/FanFicFare/wiki/SupportedSites`). Only the public Markdown domain/URL list was consulted — zero GPL Python source code from FanFicFare was read or reused.

### Root Causes Fixed
1. **Catastrophic nested-`<div>` paragraph drop in [html_utils.dart](../lib/services/html_utils.dart):**
   - `extractReadableParagraphs` previously matched `<(p|...|div)>([\s\S]*?)</\1>` lazily and skipped any `<div>` containing nested `<p>`/`<div>` tags, advancing the regex cursor past `</div>` and silently deleting entire chapters wrapped in nested divs! Replaced with O(n) block-boundary splitting (`<br>` + block open/close tags → `\n`) plus `cleanInlineText` (avoids stray spaces before punctuation around `<em>`/`<i>` tags).
   - Stripped comments and `<script>`/`<style>` blocks before balanced tag extraction in `extractElementInnerHtml` so embedded `"</div>"` strings inside inline JS never terminate extraction prematurely.
   - Added `preserveFragment` to `resolveUrl`/`extractLinks` so XenForo threadmarks keep `#post-<id>` fragments.
2. **Query-parameter TOCs, `WebViewHtmlLoader` premature capture & eFiction trailing `#`:**
   - Expanded `GenericHtmlSourceAdapter._extractMainContentFragment` with FanFicFare site containers (`#story`, `#storytext`, `.storytext`, `#storyinnerbody`, `#rescontent`, `#user-submitted-body`, `.user-formatted-inner`, `.js-part-text`, `.part_text`, `.fic_text`, `.texto-capitulo`, `.panel-reading`, `.bbWrapper`, `#chapter-container`, `.eText`, `.eMessage`) and updated `extractGenericToc` to accept `?chapter=`/`?chap=`/`?ch=` query params.
   - Added optional `hasContent` predicate (and 5th retry) to [webview_html_loader.dart](../lib/ui/widgets/webview_html_loader.dart) wired to `AppController.hasReadableChapterHtml` in [reader_screen.dart](../lib/ui/screens/reader_screen.dart) so WebView waits until real chapter paragraphs hydrate instead of stopping on bare nav chrome.
   - Fixed `EFictionAdapter` chapter URL builder to use `Uri.removeFragment()` instead of `fragment: ''` (caught by unit test emitting a trailing `#`).

### Clean-Room Site Adapters Added ([fanfic_adapters.dart](../lib/services/adapters/fanfic_adapters.dart))
- **`OtwArchiveAdapter`**: AO3 + OTW clones (`squidgeworld.org`, `adastrafanfic.com`, `cfaarchive.org`, `superlove.sayitditto.net`); preserves actual clone host and prefers `<div class="userstuff" role="article">` to skip author notes.
- **`XenForoAdapter`**: SpaceBattles, Sufficient Velocity, Questionable Questing, AlternateHistory/AltHistory, The Sietch; preserves `#post-<id>` fragments and extracts only `<article id="js-post-<id>">`'s `.bbWrapper`.
- **`EFictionAdapter`**: 33+ active general-audience `viewstory.php?sid=` archives with `<select name="chapter">` TOCs and `#story`/`#storytext` extraction.
- **`FanFictionNetAdapter`**: FanFiction.Net & FictionPress (`<select id="chap_select">` + `#storytext`). *(Honest note: frequently Cloudflare-gated — never bypassed.)*
- **`FimFictionAdapter`**, **`WattpadAdapter`** (`<p data-p-id="...">`), **`TthFanficAdapter`** (`#storyinnerbody`), **`QuotevAdapter`** (`#rescontent`), and table-driven **`GeneralFanficSitesAdapter`** (27 additional active sites including Ficbook, FanFiktion.de, SpiritFanfiction, AsianFanfics, MediaMiner, ChiReads, FictionHunt, Fiction.live, etc.).
- **Clean-room exclusions:** Removed/dead sites, test stubs (`test1–4.com`), pirate aggregators (`novelfull`, `novelonlinefull`, `novelall`), and explicitly adult/NSFW-only sites were intentionally omitted from dedicated adapters.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings in all modified/new files), `flutter test` (**43/43 passed**, incl. nested-div regression test and synthetic HTML fixture tests for OTW clones, XenForo `#post` isolation, eFiction, FFN, Wattpad, FIMFiction, TTH, Quotev, Ficbook, FanFiktion.de, SpiritFanfiction, and AsianFanfics), and `flutter build web --release` (`74.1s`).

---

## Phase 23 — AO3 Scraping Fixes, Browser Ad/Tracker Shield, EPUB Export & Library Sheets (2027-01-02)

Addressed the user's report of broken `archiveofourown.org` scraping, request for a golden/hollow ad & tracker blocker shield inside the in-app browser, and four new original-app reference screenshots (`mqtoqe`, `z77ljz`, `h4ebrc`, `n1g4q2`).

### Changes Implemented
1. **AO3 / OTW Archive Scraping Fixes ([fanfic_adapters.dart](../lib/services/adapters/fanfic_adapters.dart), [app_controller.dart](../lib/state/app_controller.dart), [in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart)):**
   - Inspected live AO3 DOM (`works/2080878` single-chapter and `works/10057010` 188-chapter work): real single-chapter works place `role="article"` on `<div id="chapters">` rather than inner `<div class="userstuff">`, and soft content-warning gates require AO3's public `?view_adult=true` query parameter.
   - Overrode `fetchNovel` and `fetchChapter` in `OtwArchiveAdapter` to append `?view_adult=true`, raise timeout from `12s` to `25s`, handle HTTP `429` with a single `Retry-After` retry (capped at `5s`) plus early-exit in `downloadChaptersBatch`, detect archive-locked works cleanly, fall back to `/works/<id>/navigate` when `select#selected_id` is absent, parse `?view_full_work=true` multi-chapter `<div class="chapter" id="chapter-N">` sections, join multiple `<a rel="author">` tags, and strip notes/landmark headings.
   - Updated `InAppBrowserScreen`'s `isNovelDetail` check so single-chapter `/works/\d+` pages with prose show **Add to Library** instead of **Favorited source**.
2. **Ad & Tracker Blocker Shield ([ad_tracker_blocker.dart](../lib/services/ad_tracker_blocker.dart), [settings.dart](../lib/models/settings.dart), [in_app_browser_screen.dart](../lib/ui/screens/in_app_browser_screen.dart)):**
   - Created pure-Dart `AdTrackerBlocker` with a curated third-party ad network, pop-under, and analytics domain blocklist plus path heuristics (never blocking first-party site requests).
   - Added interactive shield icon inside the top URL pill bar: **golden solid shield** (`Icons.shield_rounded`, `#D4A36A`) when UP, **hollow outlined shield** (`Icons.shield_outlined`) when DOWN; single tap toggles per-host (persisted via `adBlockEnabled` & `adBlockDisabledHosts`), long-press or menu opens the Shields sheet with live blocked counter, blocked hosts, and global toggle.
   - Wired `NavigationDelegate.onNavigationRequest` blocking, injected cosmetic CSS + `fetch`/`XHR` interceptor JS reporting via `NovelReaderShield` channel, and stripped ad containers/links in desktop/web HTML preview mode.
3. **Pure-Dart EPUB 3 Exporter ([epub_exporter.dart](../lib/services/epub_exporter.dart)):**
   - Emits valid EPUB 3 archives (`mimetype` stored first, `container.xml`, `content.opf`, `nav.xhtml`, `toc.ncx`, `style.css`, XML-escaped XHTML chapters) using `package:archive`, saved via `FilePicker.saveFile`.
4. **Screenshots 1–3 UI Parity ([library_screen.dart](../lib/ui/screens/library_screen.dart), [category_picker_sheet.dart](../lib/ui/widgets/category_picker_sheet.dart), [novel.dart](../lib/models/novel.dart)):**
   - **Screenshot 1 (`_showNovelOptionsSheet`):** Long-press on a shelf cover opens the dark rounded options sheet with thumbnail/title/chapter count/share button, `Bookmarks` & `Notebook` bento cards, 6-circle `READING STATUS` picker (`Reading`, `Marinate`, `Plan`, `Finished`, `Dropped`, `None`), and 8 action rows (`Select`, `Arrange...`, `Mark all read`, `Download all`, `Save as EPUB`, `Add to category`, `Add to folder...`, `Edit details`). Added `ReadingStatus.none` cleanly across switches.
   - **Screenshot 2 (`_showArrangeSheet`):** Replaced list sheet with a 3-column cover grid modal featuring dark bottom-left rank badges (`1`, `2`, ...), long-press drag-and-drop AND tap-two-covers-to-swap, and golden pill `Done` committing atomically via `setCustomNovelOrder`.
   - **Screenshot 3 (`showAddToCategorySheet`):** Added multi-category `Novel.categoryIds` (backwards-compatible with legacy `categoryId`) and shared multi-select bottom sheet with gold `Done`, warm accent dot bullets, square checkboxes (gold filled w/ dark check), and `+ New category`. Reused by `NovelDetailScreen`.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**47/47 passed**), `flutter build web --release` (`67.9s`), and mobile `412×880` visual QA (`final_step_74.png`, zero `RenderFlex` overflows or app console exceptions; verified golden→hollow→golden shield toggle, Shields sheet, Arrange shelf swap 1↔2, Novel Options sheet, and Add to category checkboxes). Live AO3 probe returned HTTP `429`, confirming throttling protection.

---

## Phase 24 — Modular Source Plugin Architecture & 122 Built-In Site Plugins (2027-01-02)

User supplied 10 screenshots of supported sites in the original app and requested supporting them as easily maintainable separate plugins/adapters.

### Architecture Implemented ([lib/services/plugins/](../lib/services/plugins/))
- **[source_plugin.dart](../lib/services/plugins/source_plugin.dart):** Defines `SourcePluginFamily` (`core`, `fanfic`, `mediawiki`, `wordpress`, `novelCms`, `publicDomain`, `custom`), `SourcePluginMetadata` (domains, base URL, language, badge color, `searchUrlTemplate`, `statusNote`, `supportsEpub`), `SourcePlugin`, `AdapterSourcePlugin` (wraps existing specialized adapters with zero regressions), `DeclarativeHtmlProfile` / `DeclarativeHtmlPlugin` (clean-room template-driven HTML extractor with `toManifestJson` / `fromManifestJson`), and `SourcePluginRegistry`.
- **[sites/core_site_plugins.dart](../lib/services/plugins/sites/core_site_plugins.dart) (16 plugins):** Wraps Demo, Project Gutenberg, Standard Ebooks, Royal Road, Scribble Hub, OTW Archive (AO3 + clones), XenForo (SpaceBattles, Sufficient Velocity, QQ, AltHistory, The Sietch), FanFiction.Net/FictionPress, eFiction (30+ archives), FIMFiction, Wattpad, Twisting the Hellmouth, Quotev, Syosetu, Kakuyomu, and Global Fanfic Archives (27+ sites).
- **[sites/mediawiki_plugin.dart](../lib/services/plugins/sites/mediawiki_plugin.dart) (2 plugins):** `Baka-Tsuki` (`baka-tsuki.org`) and `Wikisource` (`wikisource.org`), parsing `.mw-parser-output` while stripping `.toc`, `.mw-editsection`, `.navbox`, `.printfooter`, and `.catlinks`.
- **[sites/wordpress_novel_plugins.dart](../lib/services/plugins/sites/wordpress_novel_plugins.dart) (43 plugins):** Madara (`bcnovels`, `cherrymist`, `creativenovels`, `dragonholictranslations`, `foxaholic`, `knoxt`, `lunoxscans`) and WordPress translation blogs (`divinedaolibrary`, `chrysanthemumgarden`, `lightnovelstranslations`, `panda-translations`, etc.) with newest-first TOC reversal and noise stripping (`sharedaddy`, `code-block`, `comments-area`).
- **[sites/novel_reader_engine_plugins.dart](../lib/services/plugins/sites/novel_reader_engine_plugins.dart) (45 plugins):** Dedicated novel CMS and MTL portals (`botitranslation`, `fanmtl`, `freewebnovel`, `novelarrow`, `novelbuddy`, `novelping`, `novgo`, `wtr-lab`, `libread`, `novelfire`, `lnmtl`, `mvlempyr`, `novelcool`, `novelhall`, etc.).
- **[sites/epub_and_media_plugins.dart](../lib/services/plugins/sites/epub_and_media_plugins.dart) (16 plugins):** Public-domain, EPUB-catalog, and mixed-media sites (`novelupdates`, `internetarchive`, `manybooks`, `globalgrey`, `publicdomainlibrary`, `librivox`, `bdebooks`, `cyrisia`, `lnori`, `chikari`, `atsu.moe`, `genztoons`, `lunaranime`, `mgeko`, `goodnovel` public previews only, and separate Discover listing for `Sufficient Velocity`).
- **[builtin_plugins.dart](../lib/services/plugins/builtin_plugins.dart):** Single registry entry point wired into [web_novel_importer.dart](../lib/services/web_novel_importer.dart), [sample_data.dart](../lib/services/sample_data.dart), [novel_search_service.dart](../lib/services/novel_search_service.dart), and [app_controller.dart](../lib/state/app_controller.dart) (with `_mergeBuiltinSources` upgrading existing users cleanly).
- **[plugins_screen.dart](../lib/ui/screens/plugins_screen.dart):** New `Source Plugins` manager screen (accessible from `Discover` header pill and `Settings → Community & Extensions`) with enabled counter, search, family filter chips, enable/disable switches, in-app browser links, and custom JSON manifest import/removal persisted in `ReaderSettings` (`disabledPluginIds`, `customPluginManifests`).
- **Clean-room exclusions:** Deliberately omitted pirate-mirror clones (`novelfull.com`, `allnovelfull.net`, `allnovel.org`) and explicit profanity mirror (`fucknovelpia.com`). Paywalled sites (`goodnovel.com`) are marked public-previews-only; Cloudflare-gated sites are never bypassed.
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings), `flutter test` (**50/50 passed**; updated `widget_test.dart` to scroll `Top picks` and assert `Plugins` button).

---

## Phase 25 — Additional English (P–X), Chinese (`zh`, 19) & Japanese (`ja`, 5 New) Plugins (2027-01-02)

User supplied 7 additional reference screenshots covering English portals P–X, expanded `中文 (ZH)` (19 sites), and expanded `日本語 (JA)` (7 sites total; 2 already existed in `core_site_plugins.dart`). Collapsed section headers (`العربية AR 9`, `Português PT 7`, `Русский RU 6`, `Bahasa Indonesia ID 4`, `Français FR 3`) had no visible URLs and were not invented.

### Changes Implemented (122 → 184 Built-In Plugins)
- **[sites/wordpress_novel_plugins.dart](../lib/services/plugins/sites/wordpress_novel_plugins.dart) (+23 EN plugins, 66 total):** Added P–X WordPress/Madara/Blogspot translation blogs (`penguin-squad`, `rainbow-reads`, `randomtranslator`, `razure`, `roliascan`, `scrollerspub`, `secondlifetranslations`, `shmtranslations`, `shynovels`, `skydemonorder`, `soafp`, `storyseedling`, `tapon`, `teanovel`, `transcendentaltls`, `translation.harish.id`, `vagabondstoryteller.blogspot.com`, `velicresrealm`, `wetriedtls`, `woopread`, `wordrain69`, `wordstotellfeelingstoshow`, `xoxonovels`). Added Blogger/Blogspot `.post-body` & `h3.post-title` selectors and optional `searchUrlTemplate` override.
- **[sites/novel_reader_engine_plugins.dart](../lib/services/plugins/sites/novel_reader_engine_plugins.dart) (+15 EN plugins, 60 total):** Added `ranobes.net`, `ranobes.top`, `readnovel.eu`, `readonlinefreebook.com`, `readrealms.com`, `skynovelvault.com`, `sonicmtl.com`, `thenovel.net`, `universalnovel.com`, `willothewisp.to`, `wuxia.city`, `wuxia.click`, `wuxiaspot.com`, `wuxiatranslate.com`, `xnovel.me`. Intentionally **excluded `readnovelfull.com`** (pirate-mirror clone of `novelfull`).
- **[sites/chinese_novel_plugins.dart](../lib/services/plugins/sites/chinese_novel_plugins.dart) (new, 19 `zh` plugins):** Added `69shuba.com`, `8book.com`, `biquge.tw`, `dmxs.org`, `hetushu.com`, `ixdzs.hk`, `jpxs123.com`, `lcoptech.cc`, `m.wfxs.tw`, `n.novelia.cc`, `qidian.com`, `read.qq.com`, `shu.tw`, `shuhaoxs.com`, `spudnovel.com`, `twkan.com`, `wap.faloo.com`, `wenku8.net`, and `zhenhunxiaoshuo.com` with Chinese novel container selectors (`#chaptercontent`, `#content`, `#BookText`, `.txtnav`, `.read-content`). Marked commercial platforms (`qidian`, `read.qq.com`, `wap.faloo.com`) as public free chapters only and noted legacy GBK/Big5 encoding / JS-rendering caveats honestly where applicable.
- **[sites/japanese_novel_plugins.dart](../lib/services/plugins/sites/japanese_novel_plugins.dart) (new, 5 `ja` plugins; 7 JA total):** Added `akatsuki-novels.com`, `alphapolis.co.jp`, `dengekibunko.jp` (public previews only), `novelup.plus`, and `syosetu.org` (Hameln, verified distinct from `syosetu.com`) with `#novel_honbun`, `#honbun`, `#episode-body`, `.p-novel__body`, and `.novel_view` selectors.
- **[builtin_plugins.dart](../lib/services/plugins/builtin_plugins.dart):** Registered `ChineseNovelPlugins.all` and `JapaneseNovelPlugins.all` (`122 + 23 + 15 + 19 + 5 = 184`).
- **Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings; 38 pre-existing info notices), `flutter test` (**52/52 passed**, incl. Phase 25 tests verifying 184 unique plugins, `zh=19`/`ja=7`, routing across 32 domains, commercial preview notes, `readnovelfull.com` exclusion, `syosetu.org` vs `syosetu.com` distinction, and Blogspot/Chinese/Japanese HTML extraction), `flutter build web --release` (`64.7s`), and mobile `412×880` visual QA (`final_step_30.png`, verified `184 SOURCES`, `Chinese (19)`, `Japanese (7)`, `readnovelfull` absent, and `184 / 184 ENABLED` on `Source Plugins` with zero overflows or console errors).

---

## Phase 26 — Plugin System Removed, Remade 184-Adapter System & Multi-Agent Independent Verification Loop (2027-01-02)

User requested removing the plugin system, remaking the adapter system with every previously mentioned site preserved, verifying that stories can be added and chapters open properly, and looping parallel builders with an independent verifier until everything passes.

### Architecture Remade (`lib/services/plugins/` & `plugins_screen.dart` Deleted)
- Removed `lib/services/plugins/`, `lib/ui/screens/plugins_screen.dart`, `disabledPluginIds` & `customPluginManifests` from [settings.dart](../lib/models/settings.dart) (legacy saved keys are safely ignored on load), the `Plugins` button from [discover_screen.dart](../lib/ui/screens/discover_screen.dart), and the `Source Plugins` row from [settings_screen.dart](../lib/ui/screens/settings_screen.dart) (`Capability & Adapter Hub` now reports `184 site adapters`).
- Built clean modular adapter system under [lib/services/adapters/](../lib/services/adapters/): `site_adapter.dart`, `adapter_registry.dart`, `core_adapters.dart` (16), `fanfic_adapters.dart` (specialized parsers + 33+ eFiction + 27+ global fanfic), `mediawiki_adapter.dart` (2), `wordpress_adapters.dart` (66), `novel_cms_adapters.dart` (60, adding `novelbuddy.me`), `chinese_adapters.dart` (19 `zh`), `japanese_adapters.dart` (5 new `ja`), and `catalog_media_adapters.dart` (16) — **184/184 sites intact** vs `f2c3768` (0 missing, 0 duplicates; pirate/profanity mirrors `novelfull`, `allnovelfull`, `allnovel`, `readnovelfull`, `fucknovelpia` remain excluded).

### Multi-Agent Build → Independent Verify → Fix Loop
- **Builders:** `Builder A` (`html_utils.dart`, `site_adapter.dart`, `mediawiki_adapter.dart`, `core_adapters.dart`, `catalog_media_adapters.dart`, `fanfic_adapters.dart`) & `Builder B` (`wordpress_adapters.dart`, `novel_cms_adapters.dart`, `chinese_adapters.dart`, `japanese_adapters.dart`), plus Coordinator integration (`adapter_registry.dart`, `web_novel_importer.dart`, UI/settings cleanup, tests).
- **Round 1 Independent Verification — `FAIL`:** Caught 1 failing unit test (`brightnovels` leaking `<div class="ad-slot">`), 1 stale `"Source Plugin"` string in Settings What's New, 10 synthetic stress/edge bugs, and 12 real-world **live HTTP 200 DOM bugs** (incl. `ncode.syosetu.com/n2267be/` returning `情報提供`, Wikisource Parsoid `data-mw` attribute leak, Akatsuki multi-line `<a>` attribute leak, Fictioneer Stimulus `data-action` leak, `hetushu.com` `<dl id="dir">` shadowed by `<dl class="tag">`, `zhenhunxiaoshuo.com` `.excerpts`, `novgo.net` `"Same Author"` sidebar, `tthfanfic.org` `&bull;` + review/challenge links, `wattpad.com` recommended blurb, `woopread.com` Next.js migration, `divinedaolibrary.com` cover `.jpg` as Ch 0, and `vagabondstoryteller.blogspot.com` single-ch post misread as TOC).
- **Round 1 Fixes Applied:** Quote-aware `_htmlTagRe` pre-split stripping, balanced `removeElementsMatching` w/ `replacement`, unquoted `href`, 38 named entities, AWS WAF/Anubis/`browser_check` challenge detection, void `<input>` fix, two-tier dedicated prose container scoring, multi-match TOC scanning, Chinese numeral ordering, `og:novel:author`/JSON-LD priority, asset/review/challenge URL exclusions, `MediaWikiAdapter` plural `references` & non-story subpage filtering, `TthFanficAdapter` & `WattpadAdapter` `parseNovelHtml`, scoped `_fictioneerProfile`/`_woopreadProfile`/`_zhenhunProfile`/`_akatsukiProfile`, `SyosetuAdapter` relative ncode regex, `KakuyomuAdapter` `tableOfContents`/`episodeUnions` ordering, and `extractGenericToc` CJK support.
- **Round 2 Independent Verification — `PASS`:** `0` blocking bugs; `51/51` unit/widget tests, `45/45` synthetic stress tests, `14/14` edge tests, `4/4` challenge/MediaWiki checks, and **all 16 reachable live sites** (`gutenberg`, `standardebooks`, `syosetu` Re:Zero 100 chs, `kakuyomu` 9 eps, `archiveofourown`, `tthfanfic` 183 paras, `wattpad` 6 public chs, `divinedaolibrary` 219 chs, `woopread` 50 ordered chs, `vagabondstoryteller`, `novgo` 50 chs, `fanmtl` 100 chs, `libread` 40-ch TOC, `hetushu` 915 chs, `zhenhunxiaoshuo` 117 chs, `akatsuki-novels` 23 chs, `en.wikisource`, `baka-tsuki` 25 entries) verified clean.
- **Round 3 Polish & Spot-Check — `PASS`:** Added HTML-escaped apostrophe forms (`&#39;`, `&#x27;`, `&apos;`) for Anubis titles and prioritized `data-src` → `data-lazy-src` → `src` for cover extraction (verified `fanmtl` now resolves its real cover instead of `placeholder-158.jpg`).

### Live Reachability Snapshot (42 Probed Sites, Zero Anti-Bot Bypass)
- **Live verified OK:** 16+ open sites/stories listed above (Gutenberg EPUB3, Standard Ebooks, Syosetu, Kakuyomu, AO3, TTH, Wattpad free parts, DDL, WoopRead, Vagabond Storyteller, NovGo, FanMTL, LibRead TOC, Hetushu, Zhenhunxiaoshuo, Akatsuki, Wikisource, Baka-Tsuki).
- **Cloudflare / Bot-Gated (not bypassed):** `royalroad`, `scribblehub`, `spacebattles`, `sufficientvelocity`, `fimfiction`, `fanfiction.net`, `foxaholic`, `freewebnovel`, `novelhall`, `69shuba`, `biquge.tw`, `wenku8`, `syosetu.org`, `novelup.plus`, `libread` ch1 (403); `ranobes.net` (503 JS cookie); `alphapolis.co.jp` (202 AWS WAF); `squidgeworld.org` (200 Anubis).
- **JS SPA / Closed / DNS:** `quotev.com`, `wtr-lab.com`, `creativenovels.com`, `novelbuddy.io`→`novelbuddy.me` (SPA shells); `chrysanthemumgarden.com` (closure notice added); `novelcool.com` (DNS error); `secondlifetranslations.com` (linked TOC 404).
- **Final Verification:** `flutter analyze --no-fatal-infos` (0 errors, 0 warnings, 37 pre-existing infos), `flutter test` (**51/51 passed**), `flutter build web --release` (`70.2s`), and mobile `412×880` QA (`final_step_22.png`, verified Discover `184 SOURCES` with no `Plugins` button, `Japanese 7`, `Chinese 19`, Settings with no `Source Plugins` row and `Capability & Adapter Hub` showing `184 site adapters · OPDS, Comics, Audio & sync`, zero overflows or console errors).
