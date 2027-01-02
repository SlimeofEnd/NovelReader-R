# NovelReader-R

A clean-room, offline-first, cross-platform novel, ebook, and read-aloud reader built with **Flutter / Dart** for **Android, iOS, Windows, Linux, and Web**.

> **Clean-Room Notice:** `NovelReader-R` is an original implementation written entirely from scratch based solely on **publicly documented product specifications** (such as `https://arcreaders.app/`, public Google Play and Apple App Store listings, and release notes `v1.0.33`–`v1.2.23`). No proprietary binaries were downloaded, decompiled, or disassembled, and no third-party code, trademarks, ads, telemetry, or copyrighted assets are reused.

---

## Key Features Implemented

- **Unified Library & Organization:** Editorial `Continue reading` serif/italic header, top utility circles (`Lamp`, `Search`, `Notifications` with update badge), scope switcher + category pills with dot & count, hero `PICKING UP WHERE YOU LEFT OFF` card, `YOUR SHELF` toolbar (`Pick for me`, `Arrange`, `Multi-select`, `Find series`), **`Grid | List | Compact`** switcher, cloth-bound fallback covers (with monogram mini thumbnails), series stacking (`2 VOL`), soft-remove Reading History with restore, and expanded-pill floating dock + circular `+` FAB + circular-cover mini-player.
- **Discover Sources Directory & Modular Adapter System:** **184 built-in site adapters** organized cleanly by engine and language family under `lib/services/adapters/` (`Core`, `Fanfiction`, `MediaWiki`, `WordPress/Madara/Blogspot/Fictioneer/WoopRead`, `Novel CMS/MTL`, `Chinese (zh)`, `Japanese (ja)`, `Public Domain & EPUB`), `Top picks` section with count badge, search across sources, language-grouped sections (`English`, `Japanese 7`, `Chinese 19`), emblem cards, star toggles, and `Edit` mode (plugin manager removed).
- **Offline-First Importers:**
  - Pure-Dart **EPUB** importer (ZIP + `container.xml` + OPF metadata + NCX TOC + XHTML sanitization + automatic Arabic/Hebrew RTL detection).
  - **TXT** importer (heading-based chapter splitter + fallback chunking).
  - Pluggable **Web Novel URL Importer** (`SourceAdapter` registry with Royal Road, Generic HTML, and offline `demo://` feed), plus update merging that never resets your position on completed novels.
  - Persistent local storage with **no automatic cache eviction**.
- **Distraction-Free Reader:**
  - **9 Paper Themes + 11 Textures:** `Light`, `Sage`, `Sepia`, `Dark`, `Void`, `True Black (AMOLED)`, `E-ink`, `System`, and `Custom` colors + procedural asset-free canvas textures (`Dusk`, `Midnight`, `Slate`, `Ember`, `Forest`, `Rose`, `Vignette`, `Cream`, `Parchment`, `Paper`, `Linen`) with automatic foreground contrast safety.
  - **Typography, Layout & Page Effects:** 6 font options (`Newsreader`, `Lora`, `Georgia`, `Clean Sans`, `Humanist`, `Mono`), `12–36 pt` size, tight/normal/loose/custom spacing & margins, drop cap, italic dialogue, paragraph indent, RTL directionality, `Slide`/`Curl`/`Fade`/`Cover` page effects with optional haptic feedback, keyboard shortcuts on desktop/web, and a 3-tab `Display` bottom sheet (`Text` | `Look` | `Reading`).
  - **4 Reading Modes & Inline Listening Dock:** `Scroll`, `Pages`, `Paper Curl`, and wide-screen `Dual Page`, preserving paragraph position across modes, `Auto-turn` pacing, **Speed Read (RSVP)** dialog, **inline TTS mini-player dock**, and the new **Translate this chapter** sheet (BYOK AI / Offline, Polish, Summarize, Glossary, Instructions).
  - **Book Detail & Clean-Room Browser:** Blurred-cover `NovelDetailScreen` + `...` More Menu bento sheet, embedded Chromium/WebKit WebView on Android/iOS with clean-room FanFicFare-compatible site adapters (upgraded `OtwArchiveAdapter` for AO3 `?view_adult=true`, `/navigate` fallback, `view_full_work=true`, HTTP `429` handling), **interactive Ad & Tracker Blocker Shield** (golden solid shield = UP, hollow outlined shield = DOWN, per-site toggle, live blocked tracker report, cosmetic CSS + `fetch`/`XHR` blocking), multi-source live search (`Gutendex`, `Syosetu`, `Standard Ebooks`, `Kakuyomu`), and empty fresh installs.
  - **Shelf Organization & EPUB Export:** Long-press book options sheet (`Bookmarks`/`Notebook` bento cards, 6-circle `READING STATUS` incl. `Marinate` & `None`, quick actions), 3-column `Arrange shelf` grid (hold-drag OR tap-two-to-swap w/ rank badges), multi-select `Add to category` checkboxes, folder grouping, and pure-Dart **EPUB 3 export** (`Save as EPUB`).
- **Audio / Read-Aloud & Ambience:**
  - Real cross-platform TTS via `flutter_tts` (`NativeTtsBridge`) on Android, iOS (`AVAudioSession` playback category), macOS, Windows, and Web SpeechSynthesis (Linux & headless tests fall back cleanly to `SimulatedTtsEngine`).
  - Cover-tinted Listening player with live word-by-word & paragraph highlighting, `0.75×–3.0×` speed slider, `0–1500 ms` paragraph pause control, real OS/browser **Device voices** + voice profiles (language/gender filters, zero "Pro" lock), **per-character voice mapping by alias** + "Same voice for everyone" toggle.
  - Sleep timer (up to 12 hours, pausing automatically when paused; or `1–5` chapters).
  - Ambient soundscape mixer (`Rain`, `Fireplace`, `Soft Piano` + audio ducking toggle).
- **Annotations, Dictionary, Translation & Spoiler-Free Recap:**
  - 4-color highlights (`Amber`, `Mint`, `Sky`, `Rose`) + notes, named bookmarks, per-book Markdown Notebook export.
  - Offline starter dictionary with recursive tap-a-word lookup + Vocabulary flashcards & built-in **multiple-choice quiz mini-game**.
  - Per-novel **Term Replacement** engine applied to both display and TTS, with `.txt` (`word=replacement`) import/export.
  - Pluggable **BYOK Translation** (OpenAI-compatible, Gemini, DeepSeek, Groq, plus offline demo), **Polish** mode, **Bilingual** stacked view, translated title/synopsis toggle, and **manual-only glossary** with locking and multi-select delete.
  - Strictly spoiler-free **Story so far** recap, Welcome Back card, People & Places tracker, and Q&A grounded exclusively at `<= currentChapterIndex`.
- **Stats, Gamification, Unlimited Downloads & Data Safety:**
  - **Free daily check-in rewards** (7-day escalating XP ladder on the Library Reading Lamp, zero ads/coins), daily goal, streaks, period summary sentences (`Week`, `Month`, `Year`, `All`), daily minutes bar chart, **9 Ranks × 9 Levels**, **55 Achievement Badges**, and **Year in Reading** summary card. Hidden categories are excluded from stats.
  - **Unlimited chapter downloads** with live `Cancel` button + **per-novel sharded offline storage** (`novelreader_r_meta_v2` + `novelreader_r_novel_<id>`) with automatic migration from legacy single-key saves.
  - Single-file **JSON Backup & Restore** (`Merge` and scope-safe `Replace` — a books-only backup never clears web novels, and API keys are excluded from backups).
  - **Account-free encrypted cross-device sync** (`AES-256-GCM` + `PBKDF2-HMAC-SHA256` via `cryptography`) using encrypted clipboard bundles or optional self-hosted HTTPS/LAN PUT/GET endpoints.
  - **Discover `POPULAR GENRES`** quick-search chips across 17 popular web-novel genres.
- **Adapter Hub:** Clean interfaces for future native/codec and self-hosted extensions (`PDF/MOBI/DOCX`, `CBZ/CBR/CBT` comics, `M4B/MP3` audiobooks, `OPDS/Calibre/Komga/Kavita` with HTTPS-for-remote validation, `Project Gutenberg`, and `KOReader`/cloud sync).

---

## Documentation & Process Records

- [docs/SPEC.md](docs/SPEC.md) — Clean-room functional specification
- [docs/FEATURE_PARITY.md](docs/FEATURE_PARITY.md) — 147-item parity matrix with verification status
- [docs/RECREATION_LOG.md](docs/RECREATION_LOG.md) — Chronological log of research, implementation, verification, and visual QA fixes
- [SKILL.md](SKILL.md) — Repository architecture, clean-room rules, and feature workflow

---

## Getting Started

```bash
# Fetch dependencies
flutter pub get

# Run static analysis & automated tests
flutter analyze --no-fatal-infos
flutter test

# Build for Web (verified) or Android / iOS / Windows / Linux
flutter build web --release
flutter build apk --debug
```

## Downloads & Installers (GitHub Actions)

Prebuilt installers are compiled automatically via [.github/workflows/build-installers.yml](.github/workflows/build-installers.yml) on every `v*` tag push (or manual `workflow_dispatch`) and published to [GitHub Releases](https://github.com/SlimeofEnd/NovelReader-R/releases):

| Platform | Artifacts | Notes |
| --- | --- | --- |
| **Android** | `android-universal.apk`, `android-arm64-v8a.apk`, `armeabi-v7a`, `x86_64`, `android.aab` | Debug-signed by default unless `ANDROID_KEYSTORE_*` secrets are configured |
| **Windows (x64)** | `windows-x64-setup.exe`, `windows-x64-portable.zip` | Inno Setup installer (per-user by default, no admin required) |
| **Linux (x86_64)** | `linux-x86_64.AppImage`, `linux-amd64.deb`, `linux-x64.tar.gz` | Packaged via `packaging/linux/build-appimage.sh` and `build-deb.sh` |
| **iOS** | `ios-unsigned.ipa` | Unsigned release bundle for sideloading (AltStore / SideStore / Sideloadly / TrollStore) |
| **Web** | `web.zip` | Static Flutter Web release bundle |

Every release also includes `SHA256SUMS.txt`.

### Project Layout

```text
.github/workflows/
  build-installers.yml        # Multi-platform CI/CD & GitHub Release pipeline
packaging/
  assets/generate_icons.py    # Original clean-room icon generator
  linux/build-deb.sh          # Debian .deb packager
  linux/build-appimage.sh     # AppImage packager
  windows/installer.iss       # Inno Setup 6 Windows installer script
lib/
  main.dart                   # Entry point & dynamic Material 3 theme wiring
  models/                     # Novel (multi-category, ReadingStatus.none), annotations, settings (shield state; legacy plugin keys ignored), stats, backup
  services/
    adapters/                 # Remade modular adapter system: 184 built-in site adapters across 10 files (site_adapter, adapter_registry, core, fanfic, mediawiki, wordpress, novel_cms, chinese, japanese, catalog_media)
    ...                       # Pure-Dart EPUB import/export, TXT, AdTrackerBlocker, search, TTS, sync, storage, translation, recap, backup, gamification
  state/app_controller.dart   # Central ChangeNotifier state orchestration
  theme/app_theme.dart        # 9 paper themes & accent swatches
  ui/
    home_shell.dart           # Customizable floating dock, + FAB, & circular-cover mini-player
    screens/                  # Library, Discover, Browser (w/ Shield), Detail, Reader, Listening, Notebook/Vocab, Stats, Achievements, Sync, Settings
    widgets/                  # BookCover, CategoryPickerSheet, ImportSheet, ReaderBackground, ReaderDisplaySheet, ReaderTranslateSheet, WebViewHtmlLoader
test/
  services_test.dart          # 50 unit tests covering services, all 184 adapters (add story + open chapter), EN/ZH/JA/Blogspot/Fictioneer/WoopRead/MediaWiki/AO3/TTH/Wattpad/Syosetu/Kakuyomu, GBK guard, AdTrackerBlocker, EPUB export, sync, storage, TTS, rewards, & edge cases
  widget_test.dart            # Integration test traversing core UI flows (asserts Plugins button removed)
```

---

## Verification Summary

- **Automated tests:** `51/51` passing (`flutter test` covering all 184 built-in adapters adding a story + opening a chapter, balanced noise stripping, legacy GBK charset error, legacy plugin JSON upgrade, excluded-mirror guards incl. `novelfull`/`allnovelfull`/`allnovel`/`readnovelfull`/`fucknovelpia`, EPUB import & EPUB 3 export round-trip, TXT/URL import, AO3/TTH/Wattpad/Syosetu/Kakuyomu, `AdTrackerBlocker`, multi-category & custom shelf reorder, search APIs, translation/summarization, spoiler-free recap, TTS/voices/sleep timer, sharded storage migration/GC, AES-256-GCM encrypted sync, daily check-in rewards, unlimited batch downloads & cancel, backup safety, 9×9 ranks, 55 badges, `v1.4.0` reader settings/contrast helper, plus end-to-end widget test at `412×915`).
- **Multi-agent independent QA:** Parallel builders (`Builder A`, `Builder B`) + independent verifier looped **Round 1 (`FAIL`) → Round 2 (`PASS`) → Round 3 polish (`PASS`)**, fixing all 12 real-world live HTTP 200 DOM bugs (`syosetu` Re:Zero, `woopread`, `vagabondstoryteller`, `divinedaolibrary`, `hetushu`, `zhenhunxiaoshuo`, `akatsuki-novels`, `tthfanfic`, `wattpad`, `novgo`, `fanmtl`, `wikisource`, `baka-tsuki`), `45/45` synthetic stress tests, and `14/14` edge tests.
- **Static analysis:** `flutter analyze --no-fatal-infos` — 0 errors, 0 warnings (37 pre-existing info notices).
- **Web build:** `flutter build web --release` succeeded (`70.2s`; JS release bundle verified; upstream `flutter_tts 4.2.5` emits 3 WASM dry-run warnings).
- **Visual QA:** Verified on mobile (`412×880`) in headless Chrome via Flutter Web (`final_step_22.png`) with zero `RenderFlex` overflows or app console exceptions — `Discover` shows `184 SOURCES`, `Japanese (7)`, `Chinese (19)`, and NO `Plugins` button; `Settings → COMMUNITY & EXTENSIONS` shows NO `Source Plugins` row and displays `Capability & Adapter Hub` (`184 site adapters · OPDS, Comics, Audio & sync`).
- **CI Installers:** Built on GitHub Actions across `ubuntu-latest`, `windows-latest`, and `macos-latest` (Android APKs/AAB, Windows Setup `.exe`/portable `.zip`, Linux `AppImage`/`.deb`/`.tar.gz`, iOS unsigned `.ipa`, Web `.zip`).