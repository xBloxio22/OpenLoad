# OpenLoad

OpenLoad is a self-hosted media utility beta. It can analyze supported media URLs and process content that you own, have permission to download, or are otherwise legally allowed to save. Respect the source platform's terms, copyright, and access controls. It does not attempt to bypass DRM, paywalls, private content restrictions, or authentication.

## Requirements

- Windows 10/11
- Python 3.11 or newer (during setup, enable **Add Python to PATH**)
- Git for Windows (for GitHub-based updates)
- FFmpeg available on PATH (required for MP3 extraction, merging, and metadata processing)

## Run

1. Extract/clone the project into a normal writable folder, e.g. `C:\OpenLoad`.
2. Install Python and FFmpeg.
3. Open `run.bat`.
4. On first run, it creates `.venv` and installs Python packages.
5. Open `http://127.0.0.1:8000`.

For other devices on your home Wi-Fi, use `http://YOUR-PC-IP:8000`. Find the address using `ipconfig`. Allow Python/OpenLoad through Windows Defender Firewall on **Private networks only**.

## GitHub setup

Clone this repository, then run `run.bat`. The launcher can check for updates, create a timestamped backup, protect local edits, and fast-forward pull updates. `updater.bat` runs the update process manually.

## Folder permissions

Use a folder under your user profile or `C:\OpenLoad`, not `Program Files` or the Windows folder. Right-click the folder > Properties > Security > Edit, select your Windows account, and allow **Modify** and **Write**. Do not grant `Everyone` Full Control. The downloads folder is intentionally ignored by Git.

## Important beta security notes

- The development server is bound to `0.0.0.0` for LAN testing. Keep it on a trusted private network.
- Do not port-forward port 8000 or expose the Flask development server directly to the public internet.
- A public GitHub repository publishes your source code, not your running website. Never commit passwords, tokens, cookies, personal downloads, or private configuration.
- For public hosting later, use a production WSGI server, authentication, rate limits, HTTPS, storage limits, and a proper deployment review.
- Use the tool only for content you are authorized to download. Platform restrictions and terms still apply.
