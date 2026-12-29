from pathlib import Path
import hashlib,gzip,json,re,shutil
base=Path(__file__).resolve().parents[2]/'builds/studio'
site=base/'public'
web=base/'web'
assert 'theme/custom_font="res://assets/fonts/Cairo.ttf"' in (base/'src/project.godot').read_text('utf8')
digest=hashlib.sha256()
for lang in ['en','ar']:
    for file in sorted((web/lang).glob('index.*')):
        digest.update(file.read_bytes())
version=digest.hexdigest()[:20]
print('release',version)
for lang in ['en','ar']:
    src=web/lang
    dest=site/'game'/lang/version
    dest.mkdir(exist_ok=True)
    config=json.loads(re.search('const GODOT_CONFIG = (.*?);',(src/'index.html').read_text('utf8'))[1])
    assert not config.get('threads')
    config['executable']=f'/game/{lang}/{version}/index'
    for f in src.glob('*.js'):shutil.copy2(f,dest/f.name)
    files={}
    for name in ['index.wasm','index.pck']:
        data=(src/name).read_bytes()
        assert len(data)==config['fileSizes'][name]
        parts=files[name]=[]
        size=6*1024**2
        for pos in range(0,len(data),size):
            part=data[pos:pos+size]
            key=hashlib.sha256(part).hexdigest()
            path=site/'game/blobs'/(key+'.chunk.gz')
            if not path.exists():path.write_bytes(gzip.compress(part,compresslevel=9,mtime=0))
            assert gzip.decompress(path.read_bytes())==part
            parts.append([key,len(part),path.stat().st_size])
        print(lang,name,len(data),len(parts))
    (dest.parent/'manifest.json').write_text(json.dumps(dict(language=lang,version=version,config=config,files=files))+'\n','utf8')
    page=site/lang/'play/abcareno/index.html'
    page.write_text(re.sub(r'/play.js\?v=[a-f0-9]+','/play.js?v='+version,page.read_text('utf8')),'utf8')
(site/'version.json').write_text(json.dumps(dict(version=version,v=version,gameVersion=version))+'\n','utf8')

