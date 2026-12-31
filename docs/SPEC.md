# NovelReader-R — Clean-Room Functional Specification

> **Clean-Room Notice:** This specification is derived **exclusively** from publicly available documentation and observable feature descriptions (the official website `https://arcreaders.app/`, Google Play listing `com.notasimplestudio.arcreaders`, Apple App Store listing `id6762717697`, and public release notes `v1.0.33`–`v1.2.23`). No proprietary binaries were downloaded, decompiled, or inspected, and no proprietary code, copy, or visual assets are reused.

---

## 1. Product Vision & Principles

NovelReader-R is an **offline-first, cross-platform novel, ebook, and audio reading app** built in Flutter/Dart for Android, iOS, Windows, Linux, and Web.

Core design principles derived from the public spec:
- **Zero sign-up wall:** Opens directly into a usable local library. Optional sync adapters never block local reading.
- **True local ownership:** Imported books and downloaded chapters persist locally until the user deletes them (no silent cache eviction).
- **Unified shelf:** Web novels and imported books live in one organized library with fast filtering, series stacking, categories, and search.
- **Long-session comfort:** Distraction-free typography, multiple visual themes (including True Black AMOLED and high-contrast E-ink), scroll and paginated modes, and smooth progress preservation.
- **Listen-first ergonomics:** Integrated read-aloud player with live paragraph/word highlighting, adjustable speed (`0.75×–2.0×`), paragraph pause, sleep timer, and ambient sound mixer.
- **Language-learner friendly:** Term replacement rules, tap-to-define dictionary, vocabulary flashcards/quiz, and pluggable translation/bilingual paragraph architecture.
- **Original identity:** Original "NovelReader-R" branding, ink-and-paper palette, icons, and public-domain/original starter fiction.

---

## 2. Feature Domains (Publicly Documented `v1.0.33`–`v1.2.23`)

### 2.1 Library & Organization
- Unified shelf for web novels and imported local books.
- Filter chips: `All`, `Web Novels`, `Books`, `Series`, `Reading`, `Completed`, `Uncategorized`, plus user-defined categories (add, rename, reorder, hide from default view).
- Series stacking: multiple volumes sharing a `seriesId` collapse into one shelf tile ordered by `volumeNumber`; "Find series" auto-groups matching titles.
- Sorting (`Recent`, `Title`, `Unread`, `Progress`, `Custom Order`) and manual drag-to-arrange shelf order.
- Multi-select mode for batch category assignment or deletion, with Undo toast on removal.
- Library-wide search across title, author, tags, and chapter text.
- "Pick for me" random unread/in-progress title chooser.
- Floating "Resume Reading" pill above the tab bar.
- Reading History view tracking all opened/removed titles with one-tap restore preserving reading position.
- Daily Reading Lamp / streak toggle on the library header (optional visibility).

### 2.2 Content Import & Format Support
- **Web novel URL importer:** Pluggable `SourceAdapter` architecture (Royal Road adapter spec, Generic article/chapter-list HTML adapter, demo offline adapter). Extracts title, author, cover URL, synopsis, tags, status, and chapter list. Supports background/queued chapter download, update checking, and clean HTML-to-paragraph sanitization.
- **Local book import:**
  - `EPUB` (pure-Dart ZIP + OPF/NCX/NAV/XHTML parser extracting metadata, spine order, chapter titles, and cleaned text/paragraphs).
  - `TXT` (automatic chapter splitting by heading patterns such as `Chapter 1`, `Prologue`, `Epilogue`, or fixed-length fallback).
  - `MOBI`, `DOCX`, `PDF` (documented adapter interfaces / queued roadmap specs with format routing).
- **Extended media (adapter specs in Core MVP):**
  - Comics (`CBZ`, `CBR`, `CBT` — manga RTL and webtoon scroll modes, dual-page wide layout).
  - Audiobooks (`M4B`, `MP3` — chapter playback).
  - External catalogs (`OPDS`, `Calibre`, `Komga`, `Kavita`, `Project Gutenberg`).
- Share/paste link or file entry point.
- Re-import a local book while preserving reading place, bookmarks, highlights, and notes.

### 2.3 Reader Engine & Customization
- **Themes:** `Light`, `Sepia`, `Dark`, `True Black (AMOLED)`, `E-ink` (high-contrast monochrome, reduced animation), `Follow System`, and `Custom` (user-picked background/text/accent).
- **Typography:** Font family picker (bundled serif, sans, mono, humanist/dyslexia-friendly style), font size `12–36 pt` (pinch-friendly/step controls), line height `1.1–2.4`, horizontal margins `8–64 px`, vertical margins `8–72 px`, paragraph spacing, text alignment (left/justify/RTL).
- **Reading Modes:**
  - `Continuous Scroll` (smooth chapter scroll with configurable tap-scroll step).
  - `Paginated Slide` (horizontal paging with estimated pages, live "min left" based on reading pace, auto-turn interval).
  - `Paper Curl` (animated page-turn visual transition).
  - `Dual Page` (side-by-side layout automatically offered/enabled on wide screens / tablets).
- **Speed Read (RSVP):** Word-by-word focal-point reader launched from the reader bottom bar with adjustable WPM (`150–900 WPM`).
- **Presentation toggles:** Drop caps, italic dialogue highlighting, show/hide chapter header & page count, clock & battery status strip, RTL direction support.
- **Navigation:** Tap zones (prev/menu/next), draggable progress scrubber, in-book full-text search, chapter list (groups of 100, reverse order, mark read/unread), seamless switching between Scroll and Pages without losing paragraph position.
- **Customizable toolbar:** Toggle visible bottom bar tools and reorder them.

### 2.4 Audio / Text-to-Speech & Ambient Sound
- Pluggable `TtsEngine` abstraction (offline neural/Kokoro adapter spec, system TTS adapter, online voices adapter spec with quota tracking concept, plus deterministic simulated word-timing engine for Web/test environments).
- Live paragraph highlight and gliding spoken-word highlight synchronized to playback.
- Tap any paragraph to jump narration there; jump-back pill if scrolled away.
- Speed `0.75×–2.0×`, configurable pause after paragraphs (`0–1500 ms`).
- Auto-advance to next chapter.
- Sleep timer: duration presets (`15 min`, `30 min`, `45 min`, `1 hr`, `2 hr`, up to `12 hr`, pausing timer when narration is paused) OR chapter-count presets (`1`, `2`, `3`, `5` chapters).
- Voice browser with language & gender filters and narrator preview.
- Per-character voice mapping & "Same voice for everyone" toggle.
- Ambient sound mixer (`Rain`, `Fireplace`, `Soft Piano`) with independent volume sliders playable while reading or listening.
- Dedicated full-screen Listening player tinted to the current book's cover color, showing active line right below.

### 2.5 Annotations, Dictionary & Vocabulary
- **Highlights:** 4 colors (`Amber`, `Mint`, `Sky`, `Rose`), optional note per highlight, edit/delete.
- **Chapter Notes:** Dedicated free-form note per chapter.
- **Bookmarks:** Named bookmarks tied to chapter + paragraph index.
- **Notebook:** Per-book consolidated view of highlights, notes, and bookmarks with Markdown export/share.
- **Dictionary:** Tap any word for instant definition (built-in offline starter lexicon + optional Free Dictionary API HTTP lookup adapter). Recursive word lookup inside definitions.
- **Vocabulary Flashcards & Mini-game:** Save words with source context sentence; swipe/flip flashcard review (rating `Again` / `Good` / `Easy` scheduling); multiple-choice quiz mini-game.
- **Character Notes:** Select a name or add a character manually with gender (`he`/`she`/`they`), role, notes, and optional voice assignment.

### 2.6 Translation, Term Replacement & Story So Far
- **Term Replacement:** Per-novel ordered find-and-replace rules (applied to display text AND TTS output). Supports `matchCase`, `wholeWord`, toggle enable/disable, and `.txt` import/export (`word=replacement`, one rule per line).
- **Translation architecture:** Pluggable `TranslationProvider` (Google/Free adapter slot, On-device offline slot, BYOK OpenAI-compatible/Gemini/DeepSeek/Groq slot). Supports inline paragraph translation, **Bilingual mode** (original + translation stacked), translated title/synopsis toggle, and per-novel glossary hint injection with manual-only editing and multi-select delete (addressing documented user feedback).
- **Story So Far (Spoiler-Free):** Local deterministic recap engine + optional AI adapter strictly bounded to chapters `0..currentChapterIndex`:
  - Recap of key chapter openings/highlights read so far.
  - Cast & Places tracker counting character/entity mentions strictly up to current chapter.
  - Q&A prompt slot (answers from read text only; never leaks future chapters).

### 2.7 Stats, Gamification & Social Specs
- Reading session tracking (time read, words read, chapters completed) in both Scroll and Pages modes.
- Daily reading goal (minutes/day) with ring indicator and consecutive-day streak.
- Period summary sentences (`Today`, `7 Days`, `30 Days`, `All Time`).
- **Ranks:** 9 ranks × 9 levels (81 tiers total), driven by reading XP (minutes + words + chapters + vocabulary reviews).
- **Achievements:** 55 distinct badges covering library size, streaks, reading time, words read, highlights, vocabulary, TTS listening, speed reading, themes, and backups.
- **Year in Reading:** Interactive reader card summary generated from annual reading metrics (shareable text/card summary).
- **Hidden categories privacy:** Titles inside hidden categories are excluded from stats breakdowns.
- **Community / Lamp Circles / Leaderboard / Coins:** Documented as optional online-service adapter specs (not connected to proprietary servers).

### 2.8 Data Safety, Backup, Sync & Accessibility
- **Local Backup & Restore:** Single versioned JSON backup file containing library metadata, downloaded chapter text, reading positions, highlights, bookmarks, notes, term rules, glossary, vocabulary, stats, achievements, and settings.
  - Restore modes: `Merge` (non-destructive union) and `Replace`.
  - Safety rule from `v1.2.23`: Restoring a books-only backup in `Replace` mode **never** clears web novels (and vice-versa).
  - Restoring brings back missing chapters; new chapter updates do not shift position on a completed novel.
- **Sync adapter specs:** Optional cloud account sync and KOReader progress sync server interface.
- **UI Localization & Accessibility:** Multi-language-ready strings, RTL layout alignment support, semantic labels for VoiceOver/TalkBack, dynamic dark/AMOLED themes, customizable floating tab bar (`4`, `5`, or `6` tabs).
