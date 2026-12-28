# tests/hub/qc_browser.py <folder>: every page made by qc_all_diagrams.R - Play bar, plays to Replay, nothing left hidden, no script error, no text outside its drawing
import glob,os,json,sys,re
from playwright.sync_api import sync_playwright
D=sys.argv[1]; out={}
CHK="""()=>{var bad=[]; document.querySelectorAll('.hub-visual svg').forEach(function(s){ if(s.closest('.ha-bar,.hub-foot,.hub-explain')||!s.getAttribute('viewBox')) return; var r=s.getBoundingClientRect(); if(r.width<60) return;
  s.querySelectorAll('text').forEach(function(t){ var b=t.getBoundingClientRect(); if(!b.width) return; if(b.left<r.left-4||b.right>r.right+4||b.top<r.top-4||b.bottom>r.bottom+4) bad.push(t.textContent.trim().slice(0,30)); }); }); return bad.slice(0,4)}"""
PLAY="""()=>new Promise(function(res){ var h=[].filter.call(document.querySelectorAll('svg,[data-anim-type]'),function(x){return x.__ha&&x.__ha.bar})[0]; if(!h) return res({bar:0,td:document.querySelectorAll(".tds-play").length});
  var S=h.__ha, sp=S.speed; S.go.click(); S.paused=true; var caps={}, t=0; (function step(){ for(var i=0;i<12;i++){ S.clock+=40; var a=S.tw.slice(); for(var j=0;j<a.length;j++){ var x=a[j],k=Math.min(1,(S.clock-x.t0)/x.d); if(x.fn) x.fn(x.e(k)); if(k>=1){ var q=S.tw.indexOf(x); if(q>=0) S.tw.splice(q,1); x.res(); } } if(S.loop) S.loop(S.clock); }
   caps[S.bar.querySelector('.ha-n').textContent+S.bar.querySelector('.ha-t').textContent]=1; t++; if(!S.running||t>1500) return res({bar:1,end:S.go.textContent.trim(),steps:Object.keys(caps).length,speed:sp,kind:S.kind,junk:Object.keys(caps).filter(function(c){return /undefined|NaN|null/.test(c)}).length}); setTimeout(step,0); })(); })"""
# 1.4.44: the page fits its width and the main drawing is centred in its card
FIT="""()=>{var t=document.querySelector('.export-capture-target')||document.body,tr=t.getBoundingClientRect(),P=[];
  if(document.documentElement.scrollWidth>window.innerWidth+2) P.push('page wider than the window: '+document.documentElement.scrollWidth+' px');
  var big=null,a=0;[].forEach.call(t.querySelectorAll('svg'),function(s){if(s.closest('.ha-bar,.hub-caption,.hub-enrich,.plotly,.js-plotly-plot'))return;var r=s.getBoundingClientRect();if(r.width*r.height>a){a=r.width*r.height;big=s;}});
  if(big&&a>40000){var r=big.getBoundingClientRect(),c=big.parentElement,cr=c.getBoundingClientRect();
    if(r.width<cr.width-20&&Math.abs((r.left+r.width/2)-(cr.left+cr.width/2))>Math.max(8,cr.width*0.01)) P.push('drawing not centred ('+Math.round(r.left+r.width/2-cr.left-cr.width/2)+' px off)');
    if(r.right>tr.right+2) P.push('drawing runs past the card');}
  if(location.pathname.indexOf('/ig_')<0&&!t.querySelector('.hub-formulas')) P.push('no formulas box');   // infographic block pages are drawn without the reply step here
  return P}"""
with sync_playwright() as p:
    b=p.chromium.launch(executable_path="/usr/bin/google-chrome",args=["--no-sandbox","--allow-file-access-from-files"])
    pg=b.new_page(viewport={"width":1220,"height":900}); errs=[]; pg.on("pageerror",lambda e:errs.append(str(e)[:120])); pg.route("**/*",lambda r:r.abort() if r.request.url.startswith("http") else r.continue_())
    for f in sorted(glob.glob(D+"/*.html")):
        n=os.path.basename(f)[:-5]; errs.clear(); pg.goto("file://"+f); pg.wait_for_timeout(350); P=[]
        o=pg.evaluate(CHK); P+=pg.evaluate(FIT); r=pg.evaluate(PLAY)
        if o: P.append("text outside the drawing: "+" / ".join(o))
        if r["bar"]:
            if "Replay" not in r["end"]: P.append("animation did not finish: "+r["end"])
            if r["steps"]<2: P.append("animation has no steps")
            if r["junk"]: P.append("empty value in a caption")
        elif not r["td"]: P.append("no Play bar")
        if errs: P.append("script error: "+errs[0])
        out[n]={"problems":P,"kind":r.get("kind","player"),"steps":r.get("steps",0)}
        if P: print("FAIL",n,"-","; ".join(P),flush=True)
    b.close()
json.dump(out,open(D+"/qc_browser.json","w")); print(len(out),"pages,",sum(1 for v in out.values() if v["problems"]),"with problems")
