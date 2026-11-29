# winxui — Metro Win10 & WP8.1 Launcher

[![License: GPL v3](https://shields.io)](https://gnu.org)

A Windows Phone 8.1 & Windows 10 Mobile Metro-inspired Android home launcher built with **Flutter** and native **Kotlin**.

> **Note on Development:** This is my **first vibe-coded app** — the codebase is **written by AI coding agents under my supervision**, testing, and direction. I'm **happy to welcome contributions, PRs, bug reports, and ideas** from the community!

---

## Screenshots

<p align="center">
  <i>Swipe or scroll horizontally to view all screenshots →</i>
</p>

<table>
  <tr>
    <td align="center"><img src="screenshots/1.png" width="220" alt="Start Screen (Transparent Blur)"/><br/><b>Start Screen (Blur)</b></td>
    <td align="center"><img src="screenshots/8.png" width="220" alt="Start Screen (Vibrant Tiles)"/><br/><b>Start Screen (Accent)</b></td>
    <td align="center"><img src="screenshots/2.png" width="220" alt="App List Grid"/><br/><b>App List (Grid)</b></td>
    <td align="center"><img src="screenshots/9.png" width="220" alt="App List Purple Accent"/><br/><b>App List (Themed)</b></td>
    <td align="center"><img src="screenshots/4.png" width="220" alt="App List Launcher Settings"/><br/><b>App List & Jump</b></td>
    <td align="center"><img src="screenshots/5.png" width="220" alt="Zune Now Playing"/><br/><b>Zune (Now Playing)</b></td>
    <td align="center"><img src="screenshots/6.png" width="220" alt="Zune Songs List"/><br/><b>Zune (Songs)</b></td>
    <td align="center"><img src="screenshots/7.png" width="220" alt="Built-in Files Manager"/><br/><b>Files Manager</b></td>
    <td align="center"><img src="screenshots/3.png" width="220" alt="Launcher Settings"/><br/><b>Settings</b></td>
    <td align="center"><img src="screenshots/10.png" width="220" alt="Start & Wallpaper Settings"/><br/><b>Start + Wall</b></td>
  </tr>
</table>

---

## Features

### Start Screen & App List
- **Authentic Metro Live Tiles**: Supports `1×1`, `2×1`, `3×1`, `4×1`, `2×2`, `2×3`, `2×4`, and `4×2` tile sizes, tile folders, drag-to-reorder, resize, custom names, rounded tile corners, transparent tiles, dimming, and blurred wallpapers.
- **Smart First-Run Layout**: Automatically pins top used apps alongside built-in Alarms, Files, Music, and Launcher Configurations tiles.
- **Two Animation Schemes**:
  - **Windows 10 Mobile** (default): Smooth Z-axis depth scaling transitions.
  - **Windows Phone 8.1**: Classic 3D Turnstile staggered tile hinge animations.
- **App List**: Fast alphabetical list & grid views with A–Z jump grid overlay, instant app search, and native `CATEGORY_HOME` gesture handling.
- **High-Refresh-Rate Ready**: Locks display mode to the highest supported refresh rate (e.g., 120Hz) with GPU-friendly `RepaintBoundary` isolation and downscaled wallpaper blur caching.

### Built-in Music Player (`Zune`)
- Background playback powered by `audioplayers` with persistent state across Start Live Tile, Action Center, and **Android System Media Notification (`MediaSession` + `MediaStyle`)**.
- Initial library scan & album-art caching with duplicate/generic thumbnail detection.
- Alphabetical A–Z / Z–A sorting, A–Z jump grid, list & 3-column grid views, and live search.
- Floating mini-player with animated **Material 3 wavy seek bar** (`WavySeekBar`).
- Custom playlists with gallery cover auto-crop (256×256 internal PNG), notes, inline rename, horizontal playlist tabs, and quick favorite (`♥`) buttons.

### Built-in File Manager (`Files`)
- Full storage access (`MANAGE_EXTERNAL_STORAGE`) supporting **Internal Storage**, **microSD Card**, and **USB OTG** with live `StatFs` storage usage progress bars (color-shifting dynamically above 50% toward danger red).
- 5-column Grid View & List View with directory caching, skeleton loading, and folder search.
- Native APK icon extraction (`PackageManager`) and extension-aware previews (images, PDF, Office docs, audio, video, archives, code).
- Tap any file to open in the corresponding device app via `FileProvider` (`ACTION_VIEW`).
- ZArchiver-style chunked copy/move/delete progress bar with **Hide in background** and **Keep screen on** (`FLAG_KEEP_SCREEN_ON`).
- Inline rename, multi-select (auto-exits when unselected), human-readable size subtitles, and developer **Properties (`i`)** inspector (category, timestamps, POSIX permissions, full path, SHA-256 checksum).

### Built-in Internet Explorer (`iexplore`)
- Minimal `hi, winx user` start page with **Google** as default search engine, one-tap engine switching (Google, DuckDuckGo, Bing, Brave, Yahoo), and a permanent default toggle.
- Floating bottom search/address bar with live loading progress bar.
- Multi-tab manager, persisted search history, and desktop mode toggle.
- **Multi-chunk Resumable Download Manager**: Splits large files into parallel HTTP range chunks with pause/resume, live speed/progress telemetry, and automatic retries for unstable connections.

### Built-in Metro Apps
- `alarms` — Alarms, stopwatch & countdown timer
- `battery` — Battery status & details
- `calculator` — Metro Calculator
- `calendar` — Calendar view
- `cortana` — Voice/text assistant shortcuts
- `files` — Full-featured storage & file manager
- `iexplore` — Modern Windows Mobile web browser
- `messaging` — SMS/Messaging interface
- `minesweeper` — Classic Metro Minesweeper
- `news` — Multi-feed Metro News reader
- `notepad` — Quick notes
- `people` — Contacts hub
- `phone` — Dialer & call log
- `solitaire` — Metro Solitaire
- `weather` — Weather forecasts & Live Tile data
- `welcome` — Release notes & setup
- `zune` — Music player

### Settings (`Launcher Configurations`)
- Horizontal Metro Pivot slider across `theme` (20 classic WP8.1 accents, Olive default, Dark/Light mode), `start+wall`, `app list`, `launcher apps`, `system`, `backup+restore`, and `about`.

---

## Tech Stack

- **Framework**: Flutter (Dart SDK `>=3.3.0 <4.0.0`)
- **Native Android**: Kotlin (`MainActivity.kt`, `NotificationService.kt`) via `MethodChannel` (`com.windowsphone.fahimfrk/platform`)
- **Key Packages**: `audioplayers`, `webview_flutter`, `shared_preferences`, `image_picker`, `path_provider`, `crypto`, `flutter_svg`, `url_launcher`, `share_plus`

---

## Getting Started

1. **Clone the repository**
   ```bash
   git clone https://github.com
   cd metro-win10-launcher
   ```
2. **Install dependencies**
   ```bash
   flutter pub get
   ```
3. **Run on an Android device**
   ```bash
   flutter run
   ```

---

## Contributing

Contributions are always welcome! Since this project is my first vibe-coded app built with AI coding agents under supervision, there is plenty of room for refactoring, new Metro apps, performance tuning, and bug fixes:

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/my-improvement`)
3. Commit your changes
4. Open a Pull Request

---

## License & Copyright

Copyright © 2026 **fahimfrk**

This project is licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see the [LICENSE](LICENSE) file for full details.

### What this means for you:
- **Free to Use & Modify:** You are free to download, run, study, and modify this code for personal or commercial use.
- **Must Stay Open Source (Copyleft):** If you distribute or publish a modified version of this project, you **must** release your full source code under the same **GPL-3.0** license. Closed-source forks or proprietary redistributions are not permitted.
- **Credit & Attribution Required:** You must retain the original copyright notice, credit **winxui (`fahimfrk`)**, and include a copy of the GPL-3.0 license in any redistribution or derivative work.
