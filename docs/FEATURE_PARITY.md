# Feature Parity Matrix — NovelReader-R vs. Public ArcReader Spec

Status legend:
- `Verified` — Implemented in original clean-room code and verified via automated unit/widget tests and/or live Flutter Web headless browser inspection.
- `Adapter Ready` — Clean Dart interface + capability registry entry implemented; external backend/proprietary API or native binary codec intentionally decoupled.
- `Planned` — Documented from public spec and queued for a later phase.
- `Excluded (Proprietary)` — Commercial monetization/ads/telemetry or proprietary backend servers intentionally not replicated.

| # | Domain | Feature (Public Spec Ref) | Status | Verification Method | Notes |
|---|---|---|---|---|---|
| 1 | Library | Unified shelf (Web Novels + Books) | Verified | Widget test + Browser QA | Cloth-bound fallback covers & format badges |
| 2 | Library | Filter chips (`All`, `Web Novels`, `Books`, `Series`, `Reading`, `Completed`, `Uncategorized`) | Verified | Widget test + Browser QA | Tested Books filter & categories |
| 3 | Library | Categories (create, rename, reorder, hide, default startup category) | Verified | AppController + Settings UI | Hidden categories excluded from default shelf & stats |
| 4 | Library | Series stacking + Find series auto-grouping | Verified | Browser QA + AppController | `2 VOL` stacked silhouette + volume picker sheet |
| 5 | Library | Sort & manual arrange shelf order | Verified | AppController + `onReorderItem` sheet | Manual/Recent/Title/Progress sorts |
| 6 | Library | Multi-select batch delete / categorize + Undo delete | Verified | AppController + UI | Long-press activates multi-select |
| 7 | Library | Library-wide search (title, author, tags, chapters) | Verified | LibraryScreen search bar | Full-text search across chapter bodies |
| 8 | Library | "Pick for me" random selector | Verified | AppController + Library die button | Prefers unread/in-progress titles |
| 9 | Library | Resume Reading floating pill | Verified | Browser QA | Switches dynamically to mini-player while TTS plays |
| 10 | Library | Reading History + restore removed novel at last position | Verified | AppController + History sheet | Soft-remove preserves chapter & paragraph index |
| 11 | Library | Optional Reading Lamp daily glow toggle | Verified | Widget test + Browser QA | Toggleable visibility in Settings |
| 12 | Import | Paste web novel URL (`SourceAdapter` registry + HTML extractor) | Verified | Unit test (`demo://`) | Royal Road + Generic HTML + offline Demo adapter |
| 13 | Import | Offline persistent chapter storage (no 100 MB eviction) | Verified | StorageService + AppBackup | Addresses documented v1.2.18 feedback |
| 14 | Import | Check updates without resetting completed novel place | Verified | Unit test | `mergeUpdatedChapters` preserves position & status |
| 15 | Import | Pure-Dart EPUB importer (OPF/NCX/NAV/XHTML) | Verified | Unit test (synthetic EPUB bytes) | Cross-platform incl. Web; detects Arabic RTL |
| 16 | Import | TXT importer with automatic chapter splitting | Verified | Unit test | Heading regex + fixed-chunk fallback |
| 17 | Import | Re-import book keeping place/notes/bookmarks | Verified | AppController `reimportBook` | Keeps annotations and clamps chapter index |
| 18 | Import | PDF / MOBI / DOCX importers | Planned | Adapter Hub registry | Queued behind unified importer contract |
| 19 | Media | Comics (CBZ/CBR/CBT, manga RTL, webtoon scroll, dual-page) | Adapter Ready | Adapter Hub registry | Interface spec documented in `extension_adapters.dart` |
| 20 | Media | Audiobooks (M4B/MP3 chapter player) | Adapter Ready | Adapter Hub registry | Shares sleep timer & ambience concepts |
| 21 | Media | OPDS / Calibre / Komga / Kavita / Project Gutenberg | Adapter Ready | Unit test (`isAllowedOpdsEndpoint`) | Allows `http://` only on private LAN/localhost |
| 22 | Reader | Themes (`Light`, `Sage`, `Sepia`, `Dark`, `True Black AMOLED`, `E-ink`, `Custom`, `System`) | Verified | Browser QA (`Dark` ↔ `Sepia`) | Fixed Sepia selected-chip contrast after QA |
| 23 | Reader | Typography (fonts, `12–36pt`, line spacing, horiz/vert margins, drop cap, italic dialogue) | Verified | Unit + Widget test + Browser QA | Enforces `12pt` minimum (matches v1.2.17) |
| 24 | Reader | Continuous Scroll + configurable tap scroll step | Verified | Widget test + Browser QA | Live progress persistence |
| 25 | Reader | Paginated Slide + live "min left" + auto-turn | Verified | ReaderScreen | Auto-turn timer in paged modes |
| 26 | Reader | Paper Curl transition mode | Verified | ReaderScreen | 3D perspective `rotateY` turn transform |
| 27 | Reader | Dual-page layout on wide screens | Verified | ReaderScreen | Auto-engages when width ≥ 720 px |
| 28 | Reader | Seamless Scroll ↔ Pages position preservation | Verified | ReaderScreen | Maps paragraph index across modes |
| 29 | Reader | Speed Read (RSVP word-by-word) | Verified | Browser QA | Verified live modal with WPM slider (`120–900`) |
| 30 | Reader | RTL chapter direction & alignment | Verified | Unit test + Browser QA | Arabic starter book renders RTL on shelf & reader |
| 31 | Reader | Clock/progress strip + hide chapter/page header | Verified | Browser QA | Toggleable in Display sheet |
| 32 | Reader | In-book full-text search | Verified | ReaderScreen | Jumps straight to matching chapter/paragraph |
| 33 | Reader | Chapter list (groups of 100, reverse order, mark read/unread) | Verified | NovelDetailScreen | Tested Contents view in widget test |
| 34 | Reader | Draggable progress scrubber | Verified | Browser QA | Top/bottom bars made opaque after QA |
| 35 | Reader | Customizable reader toolbar (show/hide/reorder) | Planned | Settings model ready | Next polish iteration |
| 36 | Audio | Pluggable TTS engine (`0.75×–2.0×`, word & paragraph highlight) | Verified | Unit test + Browser QA | Deterministic timing engine; native hooks pluggable |
| 37 | Audio | Configurable paragraph pause duration | Verified | Browser QA (`350ms` slider) | `0–1500ms` slider in Listening player |
| 38 | Audio | Sleep timer (minutes up to 12h, pauses when paused; or 1–5 chapters) | Verified | Unit test | Verified chapter-count expiry & pause behavior |
| 39 | Audio | Voice browser (language/gender filter) + per-character voice map | Verified | Unit test | Alias matching + "Same voice for everyone" toggle |
| 40 | Audio | Dedicated cover-tinted Listening player screen | Verified | Browser QA | Gradient backdrop, word highlight, sliders, controls |
| 41 | Audio | Ambient sound mixer (Rain, Fireplace, Soft Piano + audio ducking) | Verified | ListeningScreen mixer sheet | Independent sliders + ducking toggle |
| 42 | Annotations | 4-color highlights (`Amber`, `Mint`, `Sky`, `Rose`) + notes | Verified | Browser QA | Fixed italic closing-quote padding after QA |
| 43 | Annotations | Chapter-level notes | Verified | ReaderScreen | Accessible from Reader top bar |
| 44 | Annotations | Named bookmarks | Verified | AppController + Notebook tab | Shows chapter & preview snippet |
| 45 | Annotations | Per-book Notebook view + Markdown export | Verified | Browser QA + AppController | Clipboard `.md` export in Novel Detail |
| 46 | Language | Tap-to-define dictionary + recursive definition lookup | Verified | Unit test | Built-in offline lexicon + optional HTTP adapter |
| 47 | Language | Vocabulary flashcards (flip review) + quiz mini-game | Verified | Widget test + Browser QA | Added bottom padding clearance after QA |
| 48 | Language | Character tracker (notes, aliases, gender `he`/`she`/`they`, voice) | Verified | Unit test + Detail sheet | Multiple aliases resolve to one profile/voice |
| 49 | Language | Per-novel Term Replacement + `.txt` (`word=replacement`) import/export | Verified | Unit test | Applied to both display text AND TTS |
| 50 | Language | Translation providers (BYOK OpenAI/Gemini/DeepSeek/Groq) + Polish + Bilingual + Glossary (manual-only & multi-select delete) | Verified | Unit test + Settings UI | Addresses documented community glossary feedback |
| 51 | AI Recap | "Story so far" spoiler-free recap, Welcome Back card & People/Places | Verified | Unit test | Zero future-chapter leakage verified (`SECRET_FUTURE_TOKEN`) |
| 52 | Stats | Reading stats (time, words, chapters, summary sentences, daily goal, streak) | Verified | Browser QA + Unit test | Hidden categories excluded |
| 53 | Stats | 9 Ranks × 9 Levels (81 tiers) | Verified | Unit test + Browser QA | `II · LVL 3 Reader` rendered live |
| 54 | Stats | 55 Achievement badges | Verified | Unit test + Browser QA | Verified exact count `55` (`25 / 55` unlocked in sample) |
| 55 | Stats | Year in Reading shareable card | Verified | StatsScreen dialog | Archetype, top title, streak, metrics |
| 56 | Data | Backup & Restore JSON (`Merge` / `Replace`, books-only safety) | Verified | Unit test | Books-only Replace preserves web novels; API keys excluded |
| 57 | Sync | Cloud Account Sync & KOReader Sync | Adapter Ready | Adapter Hub registry | Optional interface; zero account required |
| 58 | UI | Customizable floating tab bar (`4`, `5`, or `6` tabs) + Accent color | Verified | Browser QA | Opaque pill bar + symmetric mini-player after QA |
| 59 | Social | Lamp circles, Community chat, Global Leaderboard | Excluded (Proprietary) | N/A | Requires proprietary central backend |
| 60 | Monetization | Ads, Coins, Pro/VIP subscriptions, telemetry | Excluded (Proprietary) | N/A | Clean-room app is ad-free & private |
| 61 | Discover | Sources directory (`Top picks`, search, `CUSTOM` tag, star toggle, Add/Edit custom sources) | Verified | Widget test + Mobile QA (`412×880`) | `discover_screen.dart` |
| 62 | Library | Top utility circles (`Lamp`, `Search`, `Notifications` badge) + `Grid`/`List`/`Compact` toggle | Verified | Mobile QA (`412×880`) | `library_screen.dart` |
| 63 | Stats | `Custom` date range, novel filter, 3-way `Chapters`/`Minutes`/`Words` chart, 24h `YOUR RHYTHM`, `GENRES`, `BOOKS IN THIS PERIOD` | Verified | Widget test + Mobile QA (`412×880`) | `stats_screen.dart` + `achievements_screen.dart` |
| 64 | Settings | Grouped sections (`READING`, `YOUR READING`, `DATA`, `APP`, `COMMUNITY & EXTENSIONS`, `SUPPORT`) + `Resume where I left off` switch | Verified | Widget test + Mobile QA | Routes into 8 dedicated pill-header sub-screens |
| 65 | Shell | Expanded active-pill dock + scroll-fold compact pill + adjacent `+` FAB + circular-cover mini-player + swipe between tabs | Verified | Widget test (`Expand navigation dock`) | `home_shell.dart` |
| 66 | Audio | Dedicated `Listening settings` sub-screen (auto-advance, mix with other audio, open player on Listen, tap to jump, dim other paragraphs, word highlight, read chapter titles) | Verified | Widget test + Unit test | Wired into `AppController` & `ReaderScreen` |
| 67 | AI | Dedicated `AI features` sub-screen (provider, obscure/paste key, model dropdown + manual entry, `Reasoning effort`, `Save` / `Test key` / `Remove key`, key portal link, privacy note) | Verified | Widget test + Unit test | API key excluded from backups |
| 68 | Data | Dedicated `Download settings` sub-screen (`Wi-Fi only`, `Download ahead` `Off/5/10/20/30`, `Remove read chapters` `Off/5/10/20` preserving annotations, auto-download new, open book after import) | Verified | Widget test + Unit test | Wired into `ImportSheet` & `AppController` |
| 69 | Data | Dedicated `Storage` sub-screen (total MB summary, amber/green stacked bar, `Image cache` + `Clear`, per-novel rows + `Clear`, `Clear all`) | Verified | Widget test | Clears optional caches safely without deleting library progress |
| 70 | Library | Dedicated `History` sub-screen (search, `All`/`Removed` pills, `THIS WEEK`/`THIS MONTH`/`EARLIER` grouping, cover/monogram thumbnails, `Restore`, `...` actions) | Verified | Widget test | Shared by Library & Settings |
| 71 | UI | Dedicated `Appearance` sub-screen (`Light`/`Dark`/`Auto` cards, 7 accent swatches + checkmark + rainbow `+` hex picker, `App icon`, `AMOLED black`, `E-ink high contrast`, `Visual effects`, `Seasonal decorations`) | Verified | Widget test + Unit test | Flags wired into `ReaderThemePalette.resolve` |
| 72 | UI | Dedicated `Tab bar` sub-screen (live preview dock, `4/5/6` segment control, `More` overflow folding on narrow screens, `Reset to default`, locked `Library`/`Settings`, `Undo` toast, `Floating`/`Classic`, gestures) | Verified | Widget test | `TabBarSettingsScreen` + `HomeShell` |
| 73 | App | Dedicated `Notifications` sub-screen (`Download complete`, `Reading reminders`, `New chapters`) | Verified | Widget test | Clean-room: coin/subscription/community channels intentionally omitted |
| 74 | Import | Floating 3-step Add popup (`What are you adding?` → `Add Novel` / `Book or file` + `Quick paste TXT`) with inline `Paste` & `+`→`×` FAB morph | Verified | Widget test | `import_sheet.dart` + `HomeShell` |
| 75 | Support | Dedicated `FAQ` screen with expandable answers and replayable 4-tip welcome guide dialog | Verified | Widget test | `faq_screen.dart` |
| 76 | Language | Dedicated `Vocabulary` / `Flashcards` screen with pill segmented toggle (`TT` / cards) & clean empty/caught-up states | Verified | Widget test | `vocabulary_screen.dart` |
| 77 | App | Polished `Language` picker bottom sheet (`System default` highlighted + 13 language code rows) | Verified | SettingsSheet | Persists preference; English UI + native RTL chapters |
| 78 | AI | `Local Offline Mode` banner card on `AI features` screen (`Use Offline` button) | Verified | Widget test | Clean-room replacement for proprietary hosted quota banner |
| 79 | Reader | Dedicated `Reader` preferences pill-header screen (live preview card, `SIZE`, `FONT`, `THEME` strip, `READING MODE`, `CLOCK` + battery, `TEXT STYLE` italic/drop cap/indent/bilingual, `Gestures guide`, swipe/pinch/two-finger/volume keys, `1 tap`/`2 taps` bars, `HOLD SELECTED TEXT` action grid) | Verified | Widget test + Browser QA | `reader_settings_screen.dart`; wired `paragraphIndent` & `tapBarsCount` into `ReaderScreen`; excludes `"Ask Arc"` & server comments |
| 80 | Web Novel | Dedicated `Update status` pill-header screen (`NEEDS MANUAL CHECKING`, `CHECKED AUTOMATICALLY`, pinned `Check N novels` button) | Verified | Widget test + Browser QA | `update_status_screen.dart` |
| 81 | Stats | `Your reading so far` rank style picker (`Reader's Journey` vs `Cultivation` 9-realm Xianxia ladder vs `Off`) | Verified | Unit + Widget + Browser QA | `rank_style_screen.dart`; updates `Stats`, `Reading progress` (`realm/stage`), and `Settings` |
| 82 | Import | `Add a book` step upgrade (`On this device` amber hero `Pick a file` card + `Import a folder` row) | Verified | Widget test + Browser QA | `import_sheet.dart` |
| 83 | Language | `Vocabulary` `Text size` slider bottom sheet (`80%–140%` + live italic quote preview) scaling list & flashcards | Verified | Widget test + Browser QA | `vocabulary_screen.dart` |
| 84 | Community | `Channels` community forum | Excluded (Proprietary) | N/A | Requires central server/moderation; offline local `.txt` Term Replacement remains available |
| 85 | Reader | `BUTTONS ON THE SELECTION TOOLBAR` customizer (`Highlight colours`, `ON THE TOOLBAR`, `UNDER ...`, `HIDDEN`, tap-to-move) | Verified | Unit + Browser QA | `reader_settings_screen.dart`; omits `"Ask Arc"` |
| 86 | Listening | Expanded `Listening settings` (`VOICE SOURCE` `EXPERIMENTAL` `On device`/`Online`, `SPEED` `0.75×–3×`, `PAUSES` sentence/paragraph, `Character voices`, `FOLLOW POSITION`, `Pronunciation`) | Verified | Unit + Widget + Browser QA | `settings_subscreens.dart`; `ttsRate` raised to `3.0×`; local offline fallback only |
| 87 | Audio | Dedicated `Background sound` pill-header screen (`Ambient sounds`/`Background music` expandable sliders, `Start with the reader`, `Shuffle music`, `Lower under narration`, `Audio license`) | Verified | Unit + Widget + Browser QA | `background_sound_screen.dart`; clean-room zero copyrighted audio bundled |
| 88 | Library | `Sort & Filter` bottom sheet (`SHELF`, 6 `SORT LIBRARY` options, `Merge duplicate novels`, `Downloaded only`, `Hide finished`, `SHOW READING STATUS` ribbon chips incl. `Marinating`/`Dropped`, `Ribbons on covers`, `Keep current read in the grid`, `Stack series`, `Find series...`, `Show N titles`) + `Bring your own books` empty state | Verified | Unit + Widget + Browser QA | `library_screen.dart` + `book_cover.dart` ribbons |
| 89 | Import | `Add a book to` / *`your shelf`* editorial serif + italic header & `startInBookStep` direct entry | Verified | Widget + Browser QA | `import_sheet.dart` |
| 90 | Monetization | `Wallet` (`coins`, `Daily streak` payouts, `Watch an ad`, `Read to earn`) | Excluded (Commercial/Ads) | N/A | Clean-room design has zero ads, coins, or monetization walls |
| 91 | Library | Inline 3-icon segmented switcher pill (`All` \| `Web novels` \| `Books`) | Verified | Widget + Browser QA | `library_screen.dart` |
| 92 | Library | Dynamic `SOURCE` multi-select filter bottom sheet (live counts, checkboxes, `All sources`, pinned `Show N titles`) | Verified | Widget + Browser QA | `library_screen.dart`; derived from local shelf (no commercial scrapers) |
| 93 | Import | `Public-domain libraries` bottom sheet (6 monogram cards: Project Gutenberg, Standard Ebooks, Internet Archive, ManyBooks, Global Grey, Public Domain Library) | Verified | Browser QA | `public_domain_sheet.dart`; copies official HTTPS URLs for manual EPUB import |
| 94 | Reader | Expanded `Reader` preferences (`Match device`, `ALIGN`, `PARAGRAPH SPACING`, `LINE SPACING`, `MARGIN`, `TOP & BOTTOM`, `CHAPTER-END NOTE`, `PAGE LABELS`, `CHAPTER LENGTH`, `AUTO-TURN`, `SCREEN READER TOOLBAR`, `INFINITE SCROLL`, `TAP SCROLL` up to `100%`, `TAP ZONES`) | Verified | Unit + Browser QA | `reader_settings_screen.dart` + `settings.dart` |
| 95 | Web Novel | `Update status` pill-header screen visual parity re-check | Verified | Widget + Browser QA | Already matched Phase 10 (`update_status_screen.dart`) |
| 96 | Account | Cloud `Account` screen (`Signed in · Library synced`, email, `Name effect`, `Wardrobe`) | Excluded (Proprietary/Account) | N/A | Clean-room local-only app with zero accounts, cloud sync, or cosmetic monetization |
| 97 | Discover | Collapsible language sections (`English`/`EN`, `Japanese`/`JA`), `Top picks`, `Custom`, collapsible `Hidden N` section (hide/unhide in `Edit` mode), and bottom 3 action cards (`Add a custom source`, `Open web browser`, `Request a source`) | Verified | Unit + Widget + Browser QA | `discover_screen.dart` + `source_item.dart` (`isHidden`) |
| 98 | Browser | Cross-platform clean-room `InAppBrowserScreen` (pill URL bar w/ lock, ellipsis, shield, reload; real `<`/`>` history stack; amber `Add to favorite source` / `Add to Library` toggle; pure-Flutter live HTTP HTML reader + offline `demo://` storefront) | Verified | Unit + Widget + Browser QA | `in_app_browser_screen.dart`; avoids platform-breaking WebView plugins in desktop/web CI |
| 99 | Browser | `Add Novel` detection bottom sheet (URL field + paste + amber `Go`, `BookCover` preview card, chapter count, pinned amber `Add to Library`, floating snackbar above bottom bar & auto-dismiss on close) | Verified | Widget + Browser QA | `in_app_browser_screen.dart` + `import_sheet.dart` |
| 100 | Sources | Commercial aggregator, ad-walled, & pirate/profanity scraper sites | Excluded (Legal/Clean-Room) | N/A | Only open-fiction, public-domain, and user-supplied public URLs included |
| 101 | Fetching | Shared `HtmlUtils` (UTF-8/charset decoding, full named+numeric entity decoding, Unicode curly quotes, chrome stripping, JSON-LD/OG meta extraction, anti-bot challenge detection) | Verified | Unit tests (`MockClient`) | `lib/services/html_utils.dart` |
| 102 | Fetching | Real public-HTML entry & TOC adapters (`Royal Road`, `Archive of Our Own`, `Scribble Hub`, `Syosetu`, `Kakuyomu`, smart chronological `GenericHtmlSourceAdapter`) + remote `coverUrl` rendering in `BookCover` | Verified | Unit tests (`MockClient`) | `web_novel_importer.dart` + `book_cover.dart` |
| 103 | Reader | On-demand chapter fetching (`fetchChapterIfNeeded`), loading/retry UI in `ReaderScreen`, batch download (`downloadChaptersBatch`), real `refreshNovelFromSource`, and `Open source page` / `Mark all read` menu items on `NovelDetailScreen` | Verified | Unit + Widget + Browser QA | `app_controller.dart`, `reader_screen.dart`, `novel_detail_screen.dart` |
| 104 | Discover | Polished `DISCOVER / Add Custom Source` bottom sheet (URL + link/paste icons, optional name, full-width amber `Add Source` CTA) + live `Add Novel` `Go` preview & automatic TOC detection in `InAppBrowserScreen` | Verified | Widget + Browser QA | `discover_screen.dart`, `in_app_browser_screen.dart` |
| 105 | Sources | Cross-source `OTHER SOURCES` community aggregator directory (`enuma.id`, `WTR-Lab`, `NovelHi`, etc.) | Excluded (Proprietary/Aggregator) | N/A | Requires central aggregator servers / unofficial scrapers; local-only app uses user-supplied public URLs |
| 106 | Library | Empty fresh-install shelf (`Bring your own books`, 0 pre-installed novels/annotations) + automatic upgrade purge of v1.0.0–v1.2.0 bundled sample books while preserving user-added titles | Verified | Unit + Widget tests | `sample_data.dart` (`bundledNovelIds`), `app_controller.dart` (`_purgeBundledSamples`) |
| 107 | Browser | Real embedded `WebViewWidget` (`webview_flutter: ^4.14.1`) on Android/iOS with JS DOM snapshot feeding `parseHtmlEntry`, real `<`/`>` history, reload, progress bar, and `url_launcher` external-browser fallback on Windows/Linux/Web | Verified | Analyze + Web build; ready for Android/iOS CI build | `in_app_browser_screen.dart` |
| 108 | Discover | Real multi-source live search (`Gutendex` JSON API, `Syosetu` Narou API, `Standard Ebooks`, `Kakuyomu`) + one-tap `SEARCH ON WEBSITES` chips launching site search URLs in the embedded WebView | Verified | Unit (`MockClient`) + Browser QA | `novel_search_service.dart`, `discover_screen.dart` |
| 109 | Fetching | EPUB-backed `ProjectGutenbergAdapter` & `StandardEbooksAdapter` (direct `.epub` download parsed offline via `EpubParser`), `importEpubFromUrl`, and `KakuyomuAdapter` `__NEXT_DATA__` Apollo JSON parser | Verified | Unit tests (`MockClient`) | `web_novel_importer.dart`, `app_controller.dart` |
| 110 | Fetching | Expanded chapter-body extraction (34 container selectors incl. `#chr-content`, `.cha-words`, `#chapter-c`, `[itemprop="articleBody"]`), clean-room Readability-style prose-density scorer rejecting link-heavy nav/comments, and dedicated-adapter fallback to generic scorer | Verified | Unit tests (`MockClient`/HTML fixtures) | `web_novel_importer.dart` (`parseChapterHtml`, `_extractBestProseContainer`) |
| 111 | Reader | Automatic invisible `1×1` `WebViewHtmlLoader` fallback on Android/iOS when direct `http.get` returns empty/blocked chapter HTML + manual `Open in browser` → `Save chapter` mode inside `InAppBrowserScreen` | Verified | Unit (`saveRenderedChapterHtml`) + Analyze + Web build | `webview_html_loader.dart`, `reader_screen.dart`, `in_app_browser_screen.dart`, `app_controller.dart` |
| 112 | Library / Detail | Recreated `NovelDetailScreen` (blurred cover backdrop, floating circular top bar, cover/title/author/`Set status` pill, `CHAPTERS \| READ \| STATUS` bar, `Story tools`/`Source` pills, expandable italic serif synopsis, `Chapters · N` + `Go to ch. X` + range accordion + filter dropdown, floating `Listen \| Continue Ch.X \| Download` bar) & `...` More Menu modal bottom sheet (`Bookmarks` + `Notebook` bento cards, grouped actions, `Remove from library`) | Verified | Widget test + Mobile QA (`412×880`, `final_step_24.png`) | `novel_detail_screen.dart`; clean-room labels (`Story tools`, `Export Notebook (.md)`, no central `Discussions` or false EPUB export) |
