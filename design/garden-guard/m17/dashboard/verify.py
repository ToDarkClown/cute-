"""Offline Edge file-open integration. No WebDriver, dependency install, server or Godot."""
from pathlib import Path
import hashlib,html,json,os,re,shutil,subprocess,tempfile,time
from html.parser import HTMLParser
BASE=Path(__file__).resolve().parent
OUT=BASE.parent/'evidence'/'dashboard'
OUT.mkdir(parents=True,exist_ok=True)
report={'scope':'Native Edge headless file:// direct launch; ordinary DOM controls; development self-check, no human study, no Godot','checks':{},'passed':[],'failures':[]}
class Offline(HTMLParser):
    def handle_starttag(self,t,attrs):
        a=dict(attrs)
        for k in ['href','src','action','poster']:
            value=a.get(k,'')
            if value and not value.startswith(('#','data:')): raise ValueError((t,k,value))
def main():
    source=BASE/'index.html'; doc=source.read_text('utf8'); Offline().feed(doc)
    m=re.search(r'<script id="dataset" type="application/json">(.*?)</script>',doc,re.S)
    data=json.loads(m[1]); assert not re.search(r'@@(?:CSS|JS|DATA)@@',doc)
    for n,h in data['checksums'].items():
        paths=[BASE.parent/root/n for root in ('data','evidence')]
        assert any(p.is_file() and hashlib.sha256(p.read_bytes()).hexdigest()==h for p in paths),n
    report['checks'].update({'self_contained':True,'inputs_verified':len(data['checksums']),'rows':len(data['sim']['rows']),'map_count':len(data['campaign']['levels']),'simulation_runs_per_cohort':data['sim']['meta']['replicates_each'],'html_bytes':source.stat().st_size,'html_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'m18_skus':len(data['shopOverlay']['items']),'m18_price_sum':sum(r['price'] for r in data['shopOverlay']['items'])})
    exe=next((x for env,leaf in [('PROGRAMFILES(X86)','Microsoft/Edge/Application/msedge.exe'),('PROGRAMFILES','Microsoft/Edge/Application/msedge.exe'),('PROGRAMFILES','Google/Chrome/Application/chrome.exe')] if (x:=Path(os.getenv(env) or 'C:/missing')/leaf).is_file()),None)
    if exe is None:raise RuntimeError('Chromium browser unavailable; browser checks not passed')
    with tempfile.TemporaryDirectory(prefix='m17-',dir=OUT,ignore_cleanup_errors=True) as tmp:
        tmp=Path(tmp); probe=tmp/'local-probe.html'
        probe.write_text(doc.replace('</body>','<script>'+ (BASE/'probe.js').read_text('utf-8-sig')+'</script></body>'),'utf8')
        for ix,entry in enumerate((source,probe)):
            profile=tmp/('profile-'+str(ix)); args=[str(exe),'--headless=new','--disable-background-networking','--disable-extensions','--disable-sync','--disable-component-update','--no-first-run','--no-default-browser-check','--disable-gpu','--disable-breakpad','--noerrdialogs','--host-resolver-rules=MAP * ~NOTFOUND','--user-data-dir='+str(profile),'--dump-dom',entry.resolve().as_uri()]
            r=subprocess.run(args,capture_output=True,timeout=55,creationflags=getattr(subprocess,'CREATE_NO_WINDOW',0))
            if r.returncode:raise RuntimeError('Browser exit '+str(r.returncode)+': '+r.stderr.decode('utf-8','replace')[-800:])
            dom=r.stdout.decode('utf8','replace')
            if ix==0:
                assert '<h1>萝卜田经营手账</h1>' in dom and dom.count('data-i="')>=10,'direct file did not mount';report['checks']['direct_file_mount']=True
            else:
                match=re.search(r'<output id="audit-output">(.*?)</output>',dom,re.S)
                if not match:raise ValueError('Probe did not finish; inspect errors')
                res=json.loads(html.unescape(match[1]));report['passed']=res['pass'];report['failures']=res['failed']
                assert not res['failed'],res['failed']
    report['checks']['browser']='Microsoft Edge / Chromium headless, real DOM';print('Passed:',len(report['passed']),'interactive assertions')
if __name__=='__main__':
    try: main()
    except Exception as e:
        report['failures'].append(str(e));raise
    finally:(OUT/'verification.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),'utf8')
