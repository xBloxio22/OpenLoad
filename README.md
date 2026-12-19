# OpenLoad

OpenLoad is a self-hosted media utility. Use it only for media you own, have permission to download, or are otherwise legally allowed to save. It does not bypass DRM, paywalls, private-content restrictions, or authentication.

## Features in 0.2.0

- MP3 audio and MP4 video processing through yt-dlp and FFmpeg.
- MP3 metadata editor for title, artist, album, year, and embedded cover art.
- Download queue with progress, status, and completion links.
- Persistent download history and settings stored locally in data/.
- Playlist analysis and playlist downloads for authorized content.
- Version display and GitHub update notifications; install updates through run.bat.

## Requirements

- Windows 10/11, Python 3.11+, Git for Windows.
- FFmpeg and FFprobe available on PATH.

## Run

1. Clone this repository into a writable folder such as C:\OpenLoad.
2. Install Python and FFmpeg.
3. Run run.bat; it creates .venv and installs dependencies on first launch.
4. Open http://127.0.0.1:8000. Other devices on your trusted home network can use http://YOUR-PC-IP:8000.

## Metadata editor

The editor writes ID3 tags and embedded cover art to MP3 files. It does not edit MP4 metadata. Select a completed MP3 from History or the Metadata Editor, enter the desired fields, optionally select a JPG/PNG/WebP cover image, and save.

## Playlist support

Playlist mode is intended for playlists whose contents you are authorized to save. A playlist is queued as one task; individual per-track progress is not yet separated.

## Local data and security

History/settings are stored in data/ and downloaded media in downloads/; both are excluded from Git. Keep the app on a trusted private network. Do not port-forward port 8000 or expose Flask's development server to the public internet. Public deployment requires a production WSGI server, authentication, rate limits, HTTPS, storage limits, and a security review.
