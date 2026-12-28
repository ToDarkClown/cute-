"""Windows, standalone HTML only. No game process or persistent browser profile."""
from pathlib import Path
import os
import tempfile
import subprocess
import re
import json

here = Path(__file__).resolve().parent
edge = Path(os.environ['ProgramFiles(x86)'])/'Microsoft/Edge/Application/msedge.exe'
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    env = os.environ.copy()
    for name in ('APPDATA','LOCALAPPDATA','TEMP','TMP'):
        (folder/name).mkdir()
        env[name] = str(folder/name)
    html = (here/'index.html').read_text(encoding='utf8')
    with tempfile.NamedTemporaryFile(mode='w', dir=here, suffix='.html', delete=False, encoding='utf8') as f:
        f.write(html.replace('</html>', (here/'checks.inc').read_text(encoding='utf8')))
    path = Path(f.name)
    try:
        args = [str(edge), '--headless', '--disable-gpu', '--disable-background-networking',
                '--no-first-run', '--no-default-browser-check', '--test-user',
                '--user-data-dir='+str(folder/'profile'), '--window-size=1280,800',
                '--virtual-time-budget=3000', '--dump-dom', '--screenshot='+str(folder/'view.png'), path.as_uri()]
        result = subprocess.run(args, env=env, capture_output=True, timeout=30, check=True)
        title = re.search(r'<title>(.*?)</title>', result.stdout.decode('utf8'))[1]
        print(title[:400])
        assert title.startswith('RESULT ') and json.loads(title[7:])[::2] == [89, []]
        (here/'handbook.png').write_bytes((folder/'view.png').read_bytes())
    finally:
        path.unlink()
