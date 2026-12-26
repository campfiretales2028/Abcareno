"""Stage an unchanged copy of the shared game with the original recordings."""
from pathlib import Path
import os, re, shutil, subprocess, sys
root=Path(__file__).resolve().parents[2]
game=root/'godot_abqareno'
folder=root/'builds/studio'
src=folder/'src'
engine=os.environ.get('GODOT','Godot_v4.8-stable_win64_console.exe')
targets = [('itch','Web',folder/'itch')] if '--itch' in sys.argv else [
    (lang,'Studio Web '+lang.upper(),folder/'web'/lang) for lang in ('en','ar')
]
def copy_asset(source,dest):
    source,dest=Path(source),Path(dest)
    if dest.exists() and dest.stat().st_mtime_ns==source.stat().st_mtime_ns and dest.stat().st_size==source.stat().st_size:
        return dest
    return shutil.copy2(source,dest)

def stage():
    for sub in ['scripts','assets','scenes']:
        shutil.copytree(game/sub,src/sub,dirs_exist_ok=True,copy_function=copy_asset)
    for f in [*game.glob('icon.*'),game/'default_bus_layout.tres',game/'export_presets.cfg']:
        shutil.copy2(f,src)
    # Editor-only helpers are unavailable in an isolated release copy.
    project=re.sub(r'(?m)^.*res://addons/.*$','',(game/'project.godot').read_text('utf-8-sig'))
    (src/'project.godot').write_text(project,'utf8')

def run(name,args):
    log=folder/(name+'.log')
    with log.open('w',encoding='utf8') as stream:
        subprocess.run([engine,'--headless',*args],cwd=src,stdout=stream,stderr=subprocess.STDOUT,check=True)
    errors=[l for l in log.read_text('utf8',errors='replace').splitlines() if 'ERROR:' in l]
    if name!='import' and errors: raise RuntimeError(errors[:5])

def export_game(lang,target,out):
    out.mkdir(parents=True,exist_ok=True)
    run('export-'+lang,['--export-release',target,str(out/'index.html')])
    if lang in ('en','ar'):
        html=out/'index.html'
        tag='lang="'+lang+'" dir="'+('rtl' if lang=='ar' else 'ltr')+'"'
        title='TREE — The Adventure of Knowledge' if lang=='en' else 'الشجرة — مغامرة المعرفة'
        page=re.sub(r'<html[^>]*>', '<html '+tag+'>', html.read_text('utf8'),count=1)
        html.write_text(re.sub(r'<title>.*?</title>', '<title>'+title+'</title>', page,count=1),'utf8')
        shutil.make_archive(str(folder/('TREE-'+lang.upper())),'zip',out)
    print(out,flush=True)

if __name__ == '__main__':
    stage()
    run('import',['--import','--quit'])
    for target in targets:
        export_game(*target)
