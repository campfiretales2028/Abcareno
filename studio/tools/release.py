"""Give each release a stable URL namespace, including Godot audio worklets."""
import hashlib
import json
import os
import re
import shutil
from pathlib import Path


def publish_version(site: Path):
    manifests = sorted((site / 'game').glob('*/manifest.json'))
    release = hashlib.sha256(os.getenv('STUDIO_BUILD_ID', os.getenv('GITHUB_SHA', '')).encode())
    scripts = sorted(site.glob('*.js'))
    styles = sorted(site.glob('*.css'))
    games = []
    for path in manifests:
        manifest = json.loads(path.read_text('utf8'))
        manifest.pop('version', None)
        manifest['config']['executable'] = '/game/' + path.parent.name + '/index'
        release.update(json.dumps(manifest, sort_keys=True).encode())
        games.append((path, manifest))
    for asset in scripts + styles + [site / 'config.json'] + sorted((site / 'game').glob('*/*.js')):
        release.update(asset.name.encode())
        release.update(asset.read_bytes())
    version = release.hexdigest()[:20]
    for path, manifest in games:
        engine = path.parent / version
        engine.mkdir(exist_ok=True)
        for js in path.parent.glob('*.js'):
            shutil.copy2(js, engine / js.name)
        manifest['version'] = version
        manifest['config']['executable'] = f'/game/{path.parent.name}/{version}/index'
        path.write_text(json.dumps(manifest), 'utf8')
    # Version relative module imports too, so the browser never mixes releases.
    for js in scripts:
        if js.name.endswith('.bundle.js'):
            continue
        source = js.read_text('utf8')
        source = re.sub(r"""(['"])(\./[\w.-]+\.js|/config\.json)\1""",
                        lambda m: m[1]+m[2]+'?v='+version+m[1], source)
        js.write_text(source, 'utf8')
    for page in site.rglob('*.html'):
        html = page.read_text('utf8')
        html = re.sub(r'((?:src|href)="/[\w.-]+\.(?:js|css))(?:\?v=[\w.-]+)?"',
                      lambda m: m[1]+'?v='+version+'"', html)
        page.write_text(html, 'utf8')
    (site/'version.json').write_text(json.dumps({'version': version}), 'utf8')
    print('Release', version)
