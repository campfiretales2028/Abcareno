"""Serve only the generated website on this machine."""
from pathlib import Path
from http.server import SimpleHTTPRequestHandler,ThreadingHTTPServer
from functools import partial
web=Path(__file__).resolve().parents[2]/'builds/studio/campaign-public'
assert (web/'index.html').exists()
class Preview(SimpleHTTPRequestHandler):
    extensions_map={**SimpleHTTPRequestHandler.extensions_map,'.js':'application/javascript','.chunk':'application/octet-stream'}
    def end_headers(self):
        self.send_header('Cache-Control','no-cache')
        super().end_headers()
print('http://127.0.0.1:8792/',flush=True)
ThreadingHTTPServer(('127.0.0.1',8792),partial(Preview,directory=str(web))).serve_forever()
