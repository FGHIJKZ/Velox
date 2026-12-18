# Velox

Modern OLED-dark Android Mobile & Android TV media client for **Emby** and **Jellyfin** servers, powered by Flutter and `libmpv` (`media_kit`).

## Features
- **Unified Emby & Jellyfin Client**: Auto-detects Emby (`/emby`) and Jellyfin servers, supports multiple servers/accounts with Android Keystore token encryption and optional per-server self-signed HTTPS trust.
- **Adaptive Mobile + Android TV UI**: Bottom navigation on phones; left NavigationRail, D-Pad focus rings, and Android TV Leanback launcher support on tablets and TVs.
- **Direct Play + HLS Transcoding (`libmpv`)**:
  - Plays MKV, HEVC/H.265, AV1, and styled **ASS/SSA, SRT, PGS** subtitles directly without transcoding.
  - Automatic HLS fallback + manual quality/bitrate selector (`Auto Direct`, `1080p 20M/8M`, `720p 4M`, `480p 1.5M`) with server `ActiveEncodings` cleanup.
  - Multi-version file selector (e.g. 4K vs 1080p), Next Episode auto-play countdown, mobile brightness/volume/double-tap gestures, and TV D-Pad controls.
- **Offline Downloads**: Download movies or episodes along with external subtitles and posters, with HTTP Range pause/resume and local offline playback.

## Build & Run
```bash
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```
