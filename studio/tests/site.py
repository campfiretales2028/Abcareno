from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit
import gzip, hashlib, json, wave
base=Path(__file__).resolve().parents[2]/'builds/studio'
site=base/'campaign-public'
class Links(HTMLParser):
    def handle_starttag(self,tag,attrs):
        for key,value in attrs:
            if key in ('href','src') and value.startswith('/'):
                assert (site/urlsplit(value).path[1:]).exists(),value
pages=list(site.rglob('*.html'))
assert len(pages)==23,len(pages)
for path in pages:
    html=path.read_text('utf8')
    Links().feed(html)
    if path==site/'index.html':continue
    lang,*rest=path.relative_to(site).parts[:-1]
    if rest in ([],['games'],['games','abqareno'],['play','abqareno']):
        title,subtitle=('TREE','The Adventure of Knowledge') if lang=='en' else ('الشجرة','مغامرة المعرفة')
        assert title in html and subtitle in html
    assert ('dir="rtl"' in html)==(lang=='ar')
    assert ('id="ad"' in html)==(not rest or rest==['games'] or rest[0]=='articles')
    assert ('/play.js' in html)==(rest==['play','abqareno'])
    assert 'adsbygoogle' not in html
    assert (site/('ar' if lang=='en' else 'en')/Path(*rest)/'index.html').exists()
for lang in ['en','ar']:
    m=json.loads((site/'game'/lang/'manifest.json').read_text())
    assert m['language']==lang
    pack=(base/'web'/lang/'index.pck').read_bytes()
    assert ('studio_'+lang).encode() in pack and b'Cairo.ttf' in pack
    for n in range(1,7):
        assert f'المرحلة {n} / 6'.encode() in pack,(lang,n)
    assert f'lang="{lang}"' in (base/'web'/lang/'index.html').read_text('utf8')
    for name,parts in m['files'].items():
        with (base/'web'/lang/name).open('rb') as f:
            for key,size,compressed_size in parts:
                compressed=(site/'game/blobs'/(key+'.gzip.chunk')).read_bytes()
                assert len(compressed)==compressed_size
                b=gzip.decompress(compressed)
                assert len(b)==size and hashlib.sha256(b).hexdigest()==key and f.read(size)==b
            assert not f.read(1)
# Verify exact recordings and reject silent placeholders, including character efforts.
original=base.parents[1]/'godot_abqareno/assets'
for source in original.rglob('*.wav'):
    if 'voice' not in source.parts and not source.name.startswith(('ali_', 'climb_effort', 'jump_')):
        continue
    staged=base/'src/assets'/source.relative_to(original)
    assert source.read_bytes()==staged.read_bytes(),source
    with wave.open(str(staged)) as wav:
        assert any(wav.readframes(wav.getnframes())),staged
assert max(f.stat().st_size for f in site.rglob('*') if f.is_file())<25*1024**2
print('23 pages, internal links, RTL, ad isolation, both game manifests, file sizes and original character audio OK')
