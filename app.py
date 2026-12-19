from pathlib import Path
from flask import Flask, jsonify, request, send_file, render_template
import yt_dlp
import uuid
import re
import threading

BASE = Path(__file__).resolve().parent
DOWNLOADS = BASE / "downloads"
DOWNLOADS.mkdir(exist_ok=True)
app = Flask(__name__, template_folder="templates", static_folder="static")
jobs = {}
lock = threading.Lock()

def safe_name(value):
    value = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "_", value or "media")
    return value[:160].strip(" .") or "media"

def extract_info(url):
    opts = {"quiet": True, "no_warnings": True, "skip_download": True, "noplaylist": True}
    with yt_dlp.YoutubeDL(opts) as ydl:
        return ydl.extract_info(url, download=False)

@app.get("/")
def index():
    return render_template("index.html")

@app.post("/api/analyze")
def analyze():
    data = request.get_json(silent=True) or {}
    url = (data.get("url") or "").strip()
    if not url:
        return jsonify(error="Paste a media URL first."), 400
    try:
        info = extract_info(url)
        formats = []
        for f in info.get("formats", []):
            if not f.get("url"):
                continue
            height = f.get("height")
            ext = f.get("ext", "")
            if f.get("vcodec") != "none" and height:
                label = f"{height}p · {ext}"
                if label not in formats:
                    formats.append(label)
        return jsonify({
            "title": info.get("title") or "Untitled",
            "uploader": info.get("uploader") or info.get("channel") or "Unknown artist",
            "thumbnail": info.get("thumbnail"),
            "duration": info.get("duration"),
            "formats": formats[-12:],
            "webpage_url": info.get("webpage_url") or url,
            "extractor": info.get("extractor_key") or "Media source"
        })
    except Exception as exc:
        return jsonify(error=f"Could not analyze this URL: {str(exc)[:240]}"), 400

@app.post("/api/download")
def download():
    data = request.get_json(silent=True) or {}
    url = (data.get("url") or "").strip()
    kind = data.get("kind")
    quality = str(data.get("quality") or "best")
    if not url or kind not in ("mp3", "mp4"):
        return jsonify(error="A URL and valid format are required."), 400
    if kind == "mp4" and quality not in ("best", "1080", "720", "480", "360"):
        return jsonify(error="Unsupported video quality."), 400

    job_id = uuid.uuid4().hex[:12]
    with lock:
        jobs[job_id] = {"status": "working", "message": "Preparing your file…"}

    def work():
        try:
            outtmpl = str(DOWNLOADS / f"%(title).150B-{job_id}.%(ext)s")
            opts = {
                "outtmpl": outtmpl,
                "noplaylist": True,
                "quiet": True,
                "no_warnings": True,
                "windowsfilenames": True,
                "restrictfilenames": False,
                "writethumbnail": True,
                "embedthumbnail": True,
                "addmetadata": True,
                "overwrites": False,
            }
            if kind == "mp3":
                opts.update({
                    "format": "bestaudio/best",
                    "postprocessors": [
                        {"key": "FFmpegExtractAudio", "preferredcodec": "mp3", "preferredquality": "0"},
                        {"key": "FFmpegMetadata"},
                        {"key": "EmbedThumbnail"},
                    ],
                })
            else:
                height = "" if quality == "best" else f"[height<={quality}]"
                opts["format"] = f"bestvideo{height}+bestaudio/best[ext=mp4]/best"
                opts["merge_output_format"] = "mp4"
                opts["postprocessors"] = [{"key": "FFmpegMetadata"}]
            with yt_dlp.YoutubeDL(opts) as ydl:
                info = ydl.extract_info(url, download=True)
                final_path = Path(ydl.prepare_filename(info))
                if kind == "mp3":
                    final_path = final_path.with_suffix(".mp3")
                elif final_path.suffix.lower() != ".mp4":
                    candidates = list(DOWNLOADS.glob(f"*-{job_id}*.mp4"))
                    if candidates:
                        final_path = candidates[0]
                if not final_path.exists():
                    candidates = list(DOWNLOADS.glob(f"*-{job_id}*"))
                    candidates = [p for p in candidates if p.suffix.lower() in (".mp3", ".mp4")]
                    if candidates:
                        final_path = candidates[0]
                if not final_path.exists():
                    raise RuntimeError("The processed output file could not be found.")
            with lock:
                jobs[job_id] = {"status": "done", "filename": final_path.name, "title": info.get("title", final_path.stem)}
        except Exception as exc:
            with lock:
                jobs[job_id] = {"status": "error", "message": str(exc)[:300]}

    threading.Thread(target=work, daemon=True).start()
    return jsonify(job_id=job_id)

@app.get("/api/status/<job_id>")
def status(job_id):
    with lock:
        result = jobs.get(job_id)
    if not result:
        return jsonify(error="Unknown job."), 404
    return jsonify(result)

@app.get("/api/file/<path:filename>")
def get_file(filename):
    candidate = (DOWNLOADS / filename).resolve()
    if DOWNLOADS.resolve() not in candidate.parents or not candidate.is_file():
        return jsonify(error="File not found."), 404
    return send_file(candidate, as_attachment=True, download_name=candidate.name)

if __name__ == "__main__":
    # LAN accessible. Keep this on trusted networks; do not expose Flask directly to the internet.
    app.run(host="0.0.0.0", port=8000, threaded=True)
