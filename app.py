from pathlib import Path
from flask import Flask, jsonify, request, send_file, render_template
from datetime import datetime, timezone
import yt_dlp, uuid, threading, json, urllib.request, subprocess, re, base64, io
from mutagen.id3 import ID3, TIT2, TPE1, TALB, TDRC, APIC
from mutagen.mp3 import MP3

BASE=Path(__file__).resolve().parent
DOWNLOADS=BASE/"downloads"; DATA=BASE/"data"
DOWNLOADS.mkdir(exist_ok=True); DATA.mkdir(exist_ok=True)
HISTORY=DATA/"history.json"; SETTINGS=DATA/"settings.json"
VERSION="0.2.0"; REPO="xBloxio22/OpenLoad"
app=Flask(__name__); app.config["MAX_CONTENT_LENGTH"]=12*1024*1024
jobs={}; lock=threading.RLock()

def read_json(p, default):
    try: return json.loads(p.read_text(encoding="utf-8"))
    except Exception: return default
def write_json(p, data):
    tmp=p.with_suffix(".tmp"); tmp.write_text(json.dumps(data,indent=2),encoding="utf-8"); tmp.replace(p)
def save_history(item):
    with lock:
        h=read_json(HISTORY,[]); h.insert(0,item); write_json(HISTORY,h[:300])
def safe_file(name):
    if not name or Path(name).name != name: return None
    p=(DOWNLOADS/name).resolve()
    return p if DOWNLOADS.resolve() in p.parents and p.is_file() else None
def extract(url, playlist=False):
    opts={"quiet":True,"no_warnings":True,"skip_download":True,"extract_flat":"in_playlist" if playlist else False,"noplaylist":not playlist}
    with yt_dlp.YoutubeDL(opts) as y: return y.extract_info(url,download=False)

@app.get("/")
def index(): return render_template("index.html",version=VERSION)
@app.get("/api/version")
def version():
    latest=None
    try:
        req=urllib.request.Request(f"https://api.github.com/repos/{REPO}/branches/main",headers={"User-Agent":"OpenLoad"})
        with urllib.request.urlopen(req,timeout=3) as r: latest=json.loads(r.read()).get("commit",{}).get("sha")
    except Exception: pass
    try: current=subprocess.check_output(["git","rev-parse","HEAD"],cwd=BASE,stderr=subprocess.DEVNULL,text=True).strip()
    except Exception: current=None
    return jsonify(current=VERSION,latest=latest[:7] if latest else None,update_available=bool(latest and current and latest!=current),release_url=f"https://github.com/{REPO}/commits/main")
@app.get("/api/settings")
def get_settings(): return jsonify(read_json(SETTINGS,{"default_format":"mp3","default_quality":"best","playlist_mode":False}))
@app.post("/api/settings")
def set_settings():
    d=request.get_json(silent=True) or {}
    s={"default_format":d.get("default_format") if d.get("default_format") in ("mp3","mp4") else "mp3","default_quality":str(d.get("default_quality","best")) if str(d.get("default_quality","best")) in ("best","1080","720","480","360") else "best","playlist_mode":bool(d.get("playlist_mode",False))}
    write_json(SETTINGS,s); return jsonify(s)
@app.get("/api/history")
def history(): return jsonify(items=read_json(HISTORY,[]))
@app.post("/api/analyze")
def analyze():
    d=request.get_json(silent=True) or {}; url=(d.get("url") or "").strip(); playlist=bool(d.get("playlist"))
    if not url: return jsonify(error="Paste a media URL first."),400
    try:
        info=extract(url,playlist); entries=info.get("entries") if playlist else None
        if entries is not None:
            items=[{"title":e.get("title") or "Untitled","url":e.get("url") or e.get("webpage_url")} for e in entries if e]
            return jsonify(is_playlist=True,title=info.get("title") or "Playlist",uploader=info.get("uploader") or "",thumbnail=info.get("thumbnail"),count=len(items),items=items[:200],extractor=info.get("extractor_key") or "Media source")
        formats=[]
        for f in info.get("formats",[]):
            if f.get("vcodec")!="none" and f.get("height"):
                label=f"{f['height']}p · {f.get('ext','')}"
                if label not in formats: formats.append(label)
        return jsonify(is_playlist=False,title=info.get("title") or "Untitled",uploader=info.get("artist") or info.get("uploader") or info.get("channel") or "",album=info.get("album") or "",thumbnail=info.get("thumbnail"),duration=info.get("duration"),formats=formats[-12:],extractor=info.get("extractor_key") or "Media source")
    except Exception as e: return jsonify(error=f"Could not analyze URL: {str(e)[:220]}"),400
@app.post("/api/download")
def download():
    d=request.get_json(silent=True) or {}; url=(d.get("url") or "").strip(); kind=d.get("kind"); quality=str(d.get("quality") or "best"); playlist=bool(d.get("playlist"))
    if not url or kind not in ("mp3","mp4"): return jsonify(error="A URL and valid format are required."),400
    if kind=="mp4" and quality not in ("best","1080","720","480","360"): return jsonify(error="Unsupported video quality."),400
    jid=uuid.uuid4().hex[:12]
    with lock: jobs[jid]={"id":jid,"status":"queued","progress":0,"message":"Waiting in queue","created_at":datetime.now(timezone.utc).isoformat(),"title":d.get("title") or "Media","kind":kind}
    def hook(x):
        with lock:
            j=jobs[jid]
            if x["status"]=="downloading":
                total=x.get("total_bytes") or x.get("total_bytes_estimate") or 0; done=x.get("downloaded_bytes") or 0
                j.update(status="downloading",progress=round(done*100/total,1) if total else 0,message="Downloading…")
            elif x["status"]=="finished": j.update(status="processing",progress=99,message="Converting and tagging…")
    def work():
        try:
            out=str(DOWNLOADS/f"%(title).140B-{jid}.%(ext)s")
            opts={"outtmpl":out,"noplaylist":not playlist,"quiet":True,"no_warnings":True,"windowsfilenames":True,"writethumbnail":kind=="mp3","progress_hooks":[hook],"overwrites":False}
            if kind=="mp3": opts.update(format="bestaudio/best",postprocessors=[{"key":"FFmpegExtractAudio","preferredcodec":"mp3","preferredquality":"0"},{"key":"FFmpegMetadata"},{"key":"EmbedThumbnail"}])
            else:
                h="" if quality=="best" else f"[height<={quality}]"
                opts.update(format=f"bestvideo{h}+bestaudio/best[ext=mp4]/best",merge_output_format="mp4",postprocessors=[{"key":"FFmpegMetadata"}])
            with yt_dlp.YoutubeDL(opts) as y: info=y.extract_info(url,download=True)
            media=[p for p in DOWNLOADS.glob(f"*-{jid}*") if p.suffix.lower() in (".mp3",".mp4")]
            if not media: raise RuntimeError("No media file produced. Check FFmpeg and source support.")
            results=[]
            for p in media:
                item={"filename":p.name,"title":p.stem,"kind":p.suffix[1:],"created_at":datetime.now(timezone.utc).isoformat()}
                results.append(item); save_history(item)
            with lock: jobs[jid].update(status="done",progress=100,message="Complete",files=results,title=info.get("title") or "Download")
        except Exception as e:
            with lock: jobs[jid].update(status="error",message=str(e)[:300])
    threading.Thread(target=work,daemon=True).start()
    return jsonify(job_id=jid)
@app.get("/api/queue")
def queue():
    with lock: return jsonify(items=sorted([dict(v) for v in jobs.values()],key=lambda x:x.get("created_at",""),reverse=True))
@app.get("/api/file/<path:name>")
def file(name):
    p=safe_file(name)
    return send_file(p,as_attachment=True) if p else (jsonify(error="File not found."),404)
@app.post("/api/metadata")
def metadata():
    d=request.get_json(silent=True) or {}; p=safe_file(d.get("filename"))
    if not p or p.suffix.lower()!=".mp3": return jsonify(error="Choose a valid downloaded MP3."),400
    try:
        tags=ID3(str(p))
    except Exception: tags=ID3()
    for key,frame in (("title",TIT2),("artist",TPE1),("album",TALB),("year",TDRC)):
        value=str(d.get(key) or "").strip()
        tags.delall(frame.__name__)
        if value: tags.add(frame(encoding=3,text=value))
    cover=d.get("cover_data")
    if cover:
        if not str(cover).startswith("data:image/"): return jsonify(error="Invalid cover image."),400
        mime,data=cover.split(",",1); raw=base64.b64decode(data,validate=True)
        if len(raw)>8*1024*1024: return jsonify(error="Cover image is too large."),400
        tags.delall("APIC"); tags.add(APIC(encoding=3,mime=mime.split(";")[0][5:],type=3,desc="Cover",data=raw))
    tags.save(str(p),v2_version=3)
    return jsonify(success=True)
if __name__=="__main__": app.run(host="0.0.0.0",port=8000,debug=False,threaded=True)
