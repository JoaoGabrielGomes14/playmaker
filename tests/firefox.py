"""Repeat the offline UI scenarios in disposable Firefox profiles on Fedora."""
from pathlib import Path
import tempfile,subprocess,shutil,os
root=Path(__file__).resolve().parents[1]
screens=root/'dist/screens'
screens.mkdir(exist_ok=True,parents=True)
firefox=Path('/usr/lib64/firefox/firefox')
if not firefox.exists():firefox='firefox'
scenario=(root/'tests/scenario.js').read_text()
def run(name,size,script='',check=False):
    with tempfile.TemporaryDirectory() as tmp:
        app=Path(tmp)/'app'
        shutil.copytree(root/'app',app)
        dest=screens/(name+'.png')
        dest.unlink(missing_ok=True)
        with (app/'start.js').open('a') as f:
            f.write('\ntry{\n'+script+'\n}catch(err){document.body.textContent=err.message+" "+err.stack}\n')
        env=dict(os.environ,HOME=tmp,MOZ_CRASHREPORTER_DISABLE='1',GSETTINGS_BACKEND='memory')
        cmd=[firefox,'-offline','-headless','--profile',tmp,'--no-remote','--window-size',size,'--screenshot',dest,(app/'index.html').as_uri()]
        try:
            subprocess.run(cmd,env=env,timeout=6,stderr=subprocess.PIPE,check=True)
        except subprocess.TimeoutExpired:
            # Offline Firefox may hang at shutdown after writing the PNG.
            if not dest.exists():raise
        assert dest.read_bytes().endswith(b'IEND\xaeB`\x82')
        if check:
            color=subprocess.check_output(['magick',dest,'-format','%[hex:p{100,100}]','info:'])
            assert color.startswith(b'B0E8DC'),f'Inspect {dest} for the failed assertion'
        print('Passed',name,flush=True)
for mode,size in [('mouse','1360,820'),('touch','390,844')]:
    run(mode,size,scenario+f"\nscenario('{mode}');document.documentElement.style.background='#b0e8dc'",True)
run('Desktop','1440,1000')
run('Tablet','768,1024','openPlay(plays[1])')
run('Phone','390,844','openPlay(plays[1])')
