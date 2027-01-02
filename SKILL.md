---
name: novelreader-r
description: Clean-room Flutter/Dart architecture, development workflow, verification checklist, and parity tracking guide for NovelReader-R (Android, iOS, Windows, Linux, Web).
---

# NovelReader-R Development & Clean-Room Skill

Use this guide whenever adding features, fixing bugs, verifying parity, or updating documentation in `NovelReader-R`.

## Clean-Room Rules (Non-Negotiable)

1. **Public specification only:** Derive behavior strictly from `docs/SPEC.md` and publicly published feature descriptions (`docs/FEATURE_PARITY.md`).
2. **Never inspect proprietary binaries:** Do not download, decompile, disassemble, or copy code/assets/logos from ArcReader or any closed-source app.
3. **Original UX & assets:** Use NovelReader-R's own ink-and-paper palette, icons (`Icons.*` / custom painters), and original/public-domain starter fiction.
4. **No dark patterns or lock-in:** No ads, coin walls, telemetry beacons, or hidden cache eviction.

## Architecture Overview

```text
lib/
  main.dart                    # App entry point, Theme & AppController wiring
  models/                      # Pure Dart immutable data models + JSON serialization
    novel.dart                 # Novel, Chapter, SourceKind, ReadingStatus, CharacterNote
    annotations.dart           # Highlight (4 colors), Bookmark, ChapterNote, TermRule, VocabCard, GlossaryEntry
    settings.dart              # ReaderSettings, ReaderThemePreset, ReadingMode, TabSlot, AmbientSettings
    stats.dart                 # ReadingSession, DailyStat, RankInfo, AchievementBadge, YearInReading
    backup.dart                # AppBackup envelope + Merge/Replace safety logic
  services/                    # Platform-agnostic domain logic & pluggable adapters
    storage_service.dart       # StorageBackend (IO / Web / Memory) + atomic JSON store
    epub_parser.dart           # Pure-Dart EPUB (ZIP + OPF/NCX/NAV/XHTML) parser
    txt_parser.dart            # Chapter-splitting plain-text importer
    web_novel_importer.dart    # WebNovelImporter delegating to SourceAdapterRegistry
    adapters/                  # Remade modular adapter system (184 built-in site adapters)
      site_adapter.dart        # SourceSiteAdapter, SourceAdapterRegistry, TemplateSourceAdapter
      adapter_registry.dart    # Unified registry assembly & default Discover directory
      core_adapters.dart       # 16 core/fanfic wrappers (Demo, Gutenberg, SE, RR, SH, Syosetu, Kakuyomu, etc.)
      fanfic_adapters.dart     # Specialized fanfic parsers (OTW/AO3, XenForo, eFiction 33+, FFN, Wattpad, TTH, Quotev, 27+ global)
      mediawiki_adapter.dart   # MediaWikiAdapter (Baka-Tsuki, Wikisource) w/ namespace & footnote filtering
      wordpress_adapters.dart  # 66 WordPress / Madara / Blogspot / Fictioneer / WoopRead adapters
      novel_cms_adapters.dart  # 60 Novel CMS / MTL adapters (incl. Ranobes)
      chinese_adapters.dart    # 19 Chinese (zh) adapters (incl. Hetushu, Zhenhunxiaoshuo)
      japanese_adapters.dart   # 5 new Japanese (ja) adapters (Hameln, AlphaPolis, Akatsuki, NovelUp+, Dengeki)
      catalog_media_adapters.dart # 16 public-domain, EPUB-catalog & mixed-media adapters
    ad_tracker_blocker.dart    # Pure-Dart ad/tracker domain & cosmetic JS blocker for InAppBrowserScreen
    epub_exporter.dart         # Pure-Dart EPUB 3 archive exporter (Save as EPUB)
    term_replacer.dart         # Ordered find/replace engine + .txt import/export
    dictionary_service.dart    # Offline starter lexicon + optional Free Dictionary API adapter
    translation_service.dart   # Pluggable BYOK translation providers + bilingual builder + glossary
    recap_service.dart         # Spoiler-free "Story so far" recap & character mention scanner
    tts_engine.dart            # Pluggable TtsEngine + timing simulator + sleep timer + voice map
    ambient_audio_service.dart # Independent Rain / Fireplace / Soft Piano mixer state + audio hook
    backup_service.dart        # Versioned backup export/import preserving books-only / novels-only safety
    gamification_service.dart  # 9x9 Rank XP system, 55 achievements evaluator, streaks, Year in Reading
    extension_adapters.dart    # Clean interfaces for OPDS/Calibre/Komga/Gutenberg, Comics, Audiobooks, Sync
    sample_data.dart           # Directory delegation to buildDefaultSourceDirectory() + legacy sample IDs
  state/
    app_controller.dart        # Central ChangeNotifier orchestrating persistence, library, reader, audio, stats
  theme/
    app_theme.dart             # Material 3 themes + ReaderThemePalette (Light/Sepia/Dark/AMOLED/E-ink/Custom)
  ui/
    home_shell.dart            # Customizable floating bottom tab bar (4–6 tabs) + Resume pill
    screens/
      library_screen.dart      # Unified shelf, long-press options sheet, 3-col Arrange grid, Lamp rewards
      discover_screen.dart     # 184-adapter directory (EN, JA 7, ZH 19), Top picks, search, Edit mode
      in_app_browser_screen.dart # Embedded WebView + golden/hollow Ad & Tracker Shield toggle
      novel_detail_screen.dart # Cover, metadata edit, 100-ch groups, terms, recap, notebook, translation
      reader_screen.dart       # Scroll/Slide/Curl/Dual-page, RSVP Speed Read, RTL, search, selection actions
      listening_screen.dart    # Cover-tinted full TTS player, voices, sleep timer, ambient mixer
      notebook_vocab_screen.dart # Highlights/notes/bookmarks + Flashcards swipe + quiz mini-game
      stats_screen.dart        # Daily goal, streak, 9x9 ranks, 55 badges, history, Year in Reading card
      settings_screen.dart     # Themes, accent, tab bar, backup/restore, Source Plugins, adapters
    widgets/                   # Reusable cards, cover generator, CategoryPickerSheet, sheets, dialogs
```

## Standard Feature Workflow (Implement → Verify → Record)

1. **Check spec:** Locate the requirement in `docs/SPEC.md` and row in `docs/FEATURE_PARITY.md`.
2. **Write pure logic first:** Add/update models and services with no Flutter widget dependencies where possible.
3. **Add unit tests:** Verify happy path and documented edge cases (e.g., books-only backup safety, spoiler-free chapter ceiling, case/whole-word term replacement).
4. **Build UI:** Wire through `AppController` using Material 3 theme tokens and accessible semantics labels.
5. **Verify:**
   - `flutter analyze --no-fatal-infos` (zero errors/warnings expected)
   - `flutter test` (all unit & widget tests passing)
   - `flutter build web --release` + headless browser screenshot check for UI changes
   - `flutter build apk --debug` for milestone Android verification
   - Push a `v*` tag (or trigger `.github/workflows/build-installers.yml` via `workflow_dispatch`) to build and publish Android APK/AAB, Windows Setup `.exe`/portable `.zip`, Linux `AppImage`/`.deb`/`.tar.gz`, iOS unsigned `.ipa`, and Web `.zip` installers with `SHA256SUMS.txt`.
6. **Record:** Update the row in `docs/FEATURE_PARITY.md` (`Verified`), append verification notes to `docs/RECREATION_LOG.md`, and keep `README.md` current.
7. **Commit:** Commit logical milestones with clear messages (no generated build artifacts committed).
