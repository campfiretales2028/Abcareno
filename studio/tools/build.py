"""Build standalone static pages and split Godot binaries for Cloudflare Pages."""
import gzip, hashlib, shutil, json, re, sys
from pathlib import Path
from html import escape
studio=Path(__file__).resolve().parents[1]
root=studio.parent
out=root/'builds/studio'
site=out/'campaign-public'
source=studio/'site'
site.mkdir(parents=True,exist_ok=True)
assets=site/'art'
assets.mkdir(exist_ok=True)
for name,path in {
    'mark.png':'Abcareno-Studios/logo.png','sky.jpg':'Abcareno-Studios/youtube.jpg',
    'magnet.png':'output/imagegen/magnet/02.png','workshop.png':'output/imagegen/magnet/01.png',
    'river.jpg':'godot_abqareno/assets/bg_river.jpg','valley.jpg':'godot_abqareno/assets/bg_meadow.jpg',
    'tree.jpg':'godot_abqareno/assets/bg_tree_of_knowledge.jpg',
    'Cairo.ttf':'godot_abqareno/assets/fonts/Cairo.ttf'}.items():
    shutil.copy2(root/path,assets/name)
for f in source.iterdir():
    if f.suffix in ('.css','.js','.mjs'):shutil.copy2(f,site/f.name)
play_id=hashlib.sha256((source/'play.js').read_bytes()).hexdigest()[:12]
css_id=hashlib.sha256((source/'style.css').read_bytes()).hexdigest()[:12]
config=source/'config.local.json'
cfg=json.loads(config.read_text('utf8')) if config.exists() else {}
(site/'config.json').write_text(json.dumps({k:cfg[k] for k in ('firebase','ads','contact') if k in cfg}),'utf8')
(site/'_headers').write_text('''/*
  X-Content-Type-Options: nosniff
  Referrer-Policy: strict-origin-when-cross-origin
  Permissions-Policy: camera=(), microphone=(), geolocation=()
/admin/*
  X-Robots-Tag: noindex, nofollow
/game/blobs/*
  Cache-Control: public, max-age=31536000, immutable
/game/*/manifest.json
  Cache-Control: no-cache
/game/*/index.js
  Cache-Control: public, max-age=86400, stale-while-revalidate=86400
/art/*
  Cache-Control: public, max-age=604800, stale-while-revalidate=86400
/*.js
  Cache-Control: public, max-age=86400, stale-while-revalidate=86400
/*.css
  Cache-Control: public, max-age=604800, stale-while-revalidate=86400
''')
def package(lang):
    web=out/'web'/lang
    dest=site/'game'/lang
    dest.mkdir(parents=True,exist_ok=True)
    blobs=site/'game/blobs'
    blobs.mkdir(exist_ok=True)
    config=json.loads(re.search('const GODOT_CONFIG = (.*?);', (web/'index.html').read_text('utf8'))[1])
    config['executable']='/game/'+lang+'/index'
    manifest={'language':lang,'config':config,'files':{}}
    for f in sorted(web.glob('*.js')):
        shutil.copy2(f,dest/f.name)
    for suffix in ('wasm','pck'):
        f=web/('index.'+suffix)
        parts=[]
        with f.open('rb') as stream:
            while data:=stream.read(6*1024**2):
                key=hashlib.sha256(data).hexdigest()
                gz=gzip.compress(data,compresslevel=9,mtime=0)
                path=blobs/(key+'.gzip.chunk')
                if not path.exists() or path.read_bytes()!=gz:
                    path.write_bytes(gz)
                parts.append([key,len(data),len(gz)])
        manifest['files'][f.name]=parts
    (dest/'manifest.json').write_text(json.dumps(manifest),'utf8')
    print(lang,[(k,sum(x[1] for x in p),sum(x[2] for x in p)) for k,p in manifest['files'].items()])
if '--pages-only' not in sys.argv:
    for lang in ['ar','en']:package(lang)
    used={key+'.gzip.chunk' for lang in ['ar','en'] for parts in json.loads((site/'game'/lang/'manifest.json').read_text())['files'].values() for key,*_ in parts}
    # Only prune obsolete generated chunks in the isolated release directory.
    for f in (site/'game/blobs').glob('*.chunk*'):
        if re.fullmatch(r'[a-f0-9]{64}(?:[.]gzip)?[.]chunk(?:[.]gz)?',f.name) and f.name not in used:f.unlink()
    assert all(f.stat().st_size<25*1024**2 for f in site.rglob('*') if f.is_file())
icons={
'play':'<path fill="currentColor" stroke="none" d="M5 3Q5 1 7 2L22 11Q24 12 22 13L7 22Q5 23 5 21Z"/>',
'person':'<circle cx="12" cy="8" r="4"/><path d="M4 21a8 7 0 0 1 16 0"/>',
'world':'<circle cx="12" cy="12" r="10"/><ellipse cx="12" cy="12" rx="4.5" ry="10"/><path d="M2 12h20"/>',
'arrow':'<path d="M3 12h17m-7-7 7 7-7 7"/>',
'menu':'<path d="M3 6h18M3 12h18M3 18h18"/>',
'full':'<path d="M3 9V3h6m6 0h6v6M3 15v6h6m6 0h6v-6"/>',
'book':'<path d="M12 6Q7 2 2 5v15q5-3 10 0 5-3 10 0V5q-5-3-10 1v14"/>',
'game':'<path d="M8 6h8q4 0 5 6l1 5q0 5-6-1H8q-6 6-6 1l1-5q1-6 5-6Z M8 9v5m-2.5-2.5h5M16 12h.3m2-2h.3"/>'}
def icon(i):
    return f'<svg aria-hidden="true" class="icon {i}" viewBox="0 0 24 24" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" fill="none" stroke="currentColor">{icons[i]}</svg>'
def put(path,data):
    f=site/path/'index.html'
    f.parent.mkdir(exist_ok=True,parents=True)
    f.write_text('<!doctype html>'+data,encoding='utf8')
put('',"""<html lang="en"><meta charset="utf-8"><title>Abcareno Studios</title><script>
let l;try{l=localStorage.getItem('language')}catch{}
location.replace('/'+(['ar','en'].includes(l)?l:navigator.language.startsWith('ar')?'ar':'en')+'/')</script>
<a href="/en/">English</a> · <a href="/ar/">العربية</a></html>""")
content=json.loads((studio/'articles.json').read_text('utf8'))
for lang in ['en','ar']:
    ar=lang=='ar'
    other='en' if ar else 'ar'
    def t(en,arabic):return arabic if ar else en
    base='/'+lang+'/'
    title=t('TREE','الشجرة')
    subtitle=t('The Adventure of Knowledge','مغامرة المعرفة')
    full_title=title+' — '+subtitle
    intro=t('Join Ali and Salim on a puzzle adventure through hidden workshops, river crossings and magnetic cranes.','انضم لعلي وسليم في مغامرة ألغاز بين الورش الخفية ومعابر النهر والأوناش المغناطيسية.')
    home=t('Home','الرئيسية')
    games=t('Games','الألعاب')
    stories=t('Articles','المقالات')
    about=t('About','عنّا')
    play=t('Play now','العب الآن')
    science=t('Explore the science','اكتشف العلوم')
    contact=t('Contact','تواصل معنا')
    privacy=t('Privacy','الخصوصية')
    signin=t('Sign in','تسجيل الدخول')
    tags=t('Puzzle adventure','مغامرة ألغاز')
    mark='<img src="/art/mark.png" width="48" height="48" alt=""><b dir="ltr">Abcareno <em>Studios</em></b>'
    brand=f'<a class="brand" href="{base}">{mark}</a>'
    def navlink(p,label):
        on=p==route or (p and route.startswith(p+'/'))
        return f'<a class="navlink {"here" if on else ""}" href="{base}{p}{"/" if p else ""}">{label}</a>'
    def page(label,body,ads=False,desc=None):
        suffix=route+'/' if route else ''
        switch=f'<a class="lang" data-language="{other}" lang="{other}" href="/{other}/{suffix}">{icon("world")}{t("العربية","English")}</a>'
        nav=''.join(navlink(p,l) for p,l in [('',home),('games',games),('articles',stories),('about',about)])
        header=f'<header><div class="wrap bar">{brand}<nav id="nav">{nav}</nav><div class="actions">{switch}<button id="signin">{icon("person")}<span>{signin}</span></button><button id="menu" aria-label="{t("Menu","القائمة")}" aria-expanded="false" aria-controls="nav">{icon("menu")}</button></div></div></header>'
        footer=f'<footer><div class="wrap foot">{brand}<a href="{base}about/">{about}</a><a href="{base}contact/">{contact}</a><a href="{base}privacy/">{privacy}</a><small dir="ltr">© 2026 Abcareno Studios</small></div></footer>'
        scripts='<script type="module" src="/app.js"></script>'
        if route=='play/abqareno':
            header=footer=''
            scripts=f'<script type="module" src="/play.js?v={play_id}"></script>'
        ad='<aside id="ad" hidden></aside>' if ads else ''
        put(lang+'/'+route,f'''<html lang="{lang}" dir="{t("ltr","rtl")}"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>{label} · Abcareno Studios</title><meta name="description" content="{escape(desc or intro)}">
<meta name="theme-color" content="#071633"><link rel="icon" href="/art/mark.png"><link rel="stylesheet" href="/style.css?v={css_id}">
</head><body class="{route.split('/')[0] or 'home'}">{header}<main>{body}{ad}</main>{footer}
<dialog id="modal" aria-labelledby="heading"></dialog><div role="status" id="toast" hidden></div>{scripts}</body></html>''')
    def launch():
        return f'<a class="primary" href="{base}play/abqareno/?from={route}">{icon("play")}{play}</a>'
    def feature(details=False):
        info='' if details else f'<a class="more" href="{base}games/abqareno/">{t("Game details","تفاصيل اللعبة")}{icon("arrow")}</a>'
        return f'''<section class="feature"><div class="wrap spotlight">
<a class="cover" href="{base}games/abqareno/"><img src="/art/magnet.png" alt="{t("Ali crosses a gap on a magnetic lift","علي بيعبر الحفرة بمساعدة المغناطيس")}"></a>
<div class="info"><div class="eyebrow">{icon("game")}{tags}</div><h1>{title} <span class="subtitle">{subtitle}</span></h1><p>{intro}</p></div>
<div class="buttons">{launch()}{info}</div><small class="guest">{t("Free to play · No sign-in needed","العب مجانًا من غير تسجيل دخول")}</small></div></section>'''
    def articles():
        cards=''
        for a in content:
            data=a[lang]
            cards+=f'''<a class="card" href="{base}articles/{a["id"]}/"><img loading="lazy" src="/art/{a["art"]}" alt=""><div><small>{data[0]}</small><h3>{data[1]} {icon("arrow")}</h3><p>{data[2]}</p></div></a>'''
        more=f'<a class="more" href="{base}articles/">{t("All articles","كل المقالات")}{icon("arrow")}</a>' if not route else ''
        return f'<section class="paper wrap"><div class="row"><h2>{icon("book")}{science}</h2>{more}</div><div class="grid">{cards}</div></section>'
    def textpage(heading,markup):
        return f'<section class="copy"><h1>{heading}</h1>{markup}</section>'
    route=''
    sky='<section class="sky" aria-label="Abcareno Studios"><img src="/art/sky.jpg" alt="Abcareno Studios" fetchpriority="high"><div class="motion" aria-hidden="true"></div></section>'
    page(t("Play and discover","العب واكتشف"),sky+feature()+articles(),True)
    route='games'
    page(games,feature()+textpage(games,t('<p>Start with TREE, our first browser adventure. Try three physics challenges in order or choose any of the three electricity puzzles. You can return to the Knowledge Tree between levels.</p>','<p>ابدأ مع الشجرة، أول مغامرة لينا في المتصفح. جرّب تحديات الفيزياء التلاتة بالترتيب أو اختار أي لغز من ألغاز الكهرباء التلاتة. تقدر ترجع لشجرة المعرفة بين المراحل.</p>')),True)
    route='games/abqareno'
    page(full_title,feature(True)+textpage(t("How to play","طريقة اللعب"),t('<p>Explore the Knowledge Tree. Solve physics puzzles in sequence or try any electricity challenge. Grandpa Hakim offers a hint when you need one.</p><h2>On a phone</h2><p>Turn your phone sideways. Swipe sideways and hold to walk. Drag diagonally upward to jump, or down to crouch. Tap Salim and then a switch to give him a task.</p><h2>With a keyboard</h2><p>Use the arrow keys to move, Space to jump and Up to climb vines. Click highlighted controls to interact. Press the map button to return to the tree.</p>','<p>اختار مرحلة من شجرة المعرفة. حلّ ألغاز الفيزياء بالترتيب أو جرّب أي تحدّي كهرباء. لو احتجت مساعدة اضغط على زر الجد حكيم.</p><h2>على الموبايل</h2><p>لف الموبايل بالعرض. اسحب يمين أو شمال وثبّت صباعك عشان تمشي. اسحب لفوق بميل عشان تنط، أو لتحت عشان توطي. المس سليم وبعدين المفتاح عشان يروح يقف عليه.</p><h2>بالكيبورد</h2><p>استخدم الأسهم للحركة والمسافة للقفز والسهم لفوق لتسلق النباتات. اضغط على الأدوات للتفاعل معاها. زر الشجرة بيرجّعك للخريطة.</p>')))
    route='articles'
    page(stories,articles(),True)
    for a in content:
        route='articles/'+a['id']
        category,heading,dek,*parts=a[lang]
        body=f'<a class="back" href="{base}articles/">{stories} / {category}</a><h1>{heading}</h1><p class="dek">{dek}</p><img src="/art/{a["art"]}" alt="">'
        for sub,paragraph in parts:body+=f'<h2>{sub}</h2><p>{paragraph}</p>'
        page(heading,f'<article class="copy">{body}{launch()}</article>',True,dek)
    for key,label in [('about',about),('contact',contact),('privacy',privacy)]:
        route=key
        page(label,textpage(label,(source/(key+'.'+lang+'.html')).read_text('utf8')))
    route='play/abqareno'
    page(full_title,f'''<div class="player"><div class="tools"><a id="back" href="{base}">{t("Exit game","اخرج من اللعبة")}</a><b>{title}</b><span id="sync"></span><button id="expand" aria-label="{t("Full screen","ملء الشاشة")}">{icon("full")}</button></div>
<div class="stage"><canvas id="canvas" tabindex="0" aria-label="{full_title}"></canvas><div id="loading"><img src="/art/mark.png" alt=""><strong>{title} <span class="subtitle">{subtitle}</span></strong><progress max="100" value="0"></progress><span role="status"></span><button hidden>{t("Retry","حاول تاني")}</button></div></div></div>''')
print(site)
