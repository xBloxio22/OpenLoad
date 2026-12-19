const $ = id => document.getElementById(id);
let analyzedUrl = "";
$("format").addEventListener("change", () => {
  $("quality-wrap").classList.toggle("hidden", $("format").value !== "mp4");
});
function message(text, error=false){$("message").textContent=text;$("message").classList.toggle("error",error);}
$("analyze").addEventListener("click", async () => {
  const url=$("url").value.trim();
  if(!url){message("Paste a URL first.",true);return;}
  $("analyze").disabled=true;$("download").disabled=true;$("preview").classList.add("hidden");$("result").classList.add("hidden");message("Analyzing…");
  try{
    const r=await fetch("/api/analyze",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({url})});
    const d=await r.json();if(!r.ok)throw new Error(d.error||"Analysis failed.");
    analyzedUrl=url;$("media-title").textContent=d.title;$("media-uploader").textContent=d.uploader;$("media-source").textContent=d.extractor;
    if(d.thumbnail){$("thumbnail").src=d.thumbnail;$("thumbnail").classList.remove("hidden");}else{$("thumbnail").classList.add("hidden");}
    $("preview").classList.remove("hidden");$("download").disabled=false;message("Ready. Choose a format and quality.");
  }catch(e){message(e.message,true);}
  finally{$("analyze").disabled=false;}
});
$("download").addEventListener("click",async()=>{
  $("download").disabled=true;$("result").classList.add("hidden");message("Preparing your file…");
  try{
    const r=await fetch("/api/download",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({url:analyzedUrl,kind:$("format").value,quality:$("quality").value})});
    const d=await r.json();if(!r.ok)throw new Error(d.error||"Could not start download.");
    const id=d.job_id;
    const poll=async()=>{
      const sr=await fetch("/api/status/"+id);const s=await sr.json();
      if(s.status==="working"){message(s.message||"Processing…");setTimeout(poll,1500);return;}
      if(s.status==="error")throw new Error(s.message||"Processing failed.");
      $("result").innerHTML=`Ready: <a href="/api/file/${encodeURIComponent(s.filename)}">Download ${escapeHtml(s.filename)}</a>`;
      $("result").classList.remove("hidden");message("Your file is ready.");$("download").disabled=false;
    };
    await poll();
  }catch(e){message(e.message,true);$("download").disabled=false;}
});
function escapeHtml(s){return String(s).replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));}
