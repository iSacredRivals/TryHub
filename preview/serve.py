#!/usr/bin/env python3
"""Local preview of the actual Lua GUI. No runtime dependencies beyond Lune."""
import argparse
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
from pathlib import Path
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parent.parent
LUNE = os.environ.get('LUNE') or shutil.which('lune')
if not LUNE:
    raise SystemExit('Install Lune 0.10.5 or set LUNE to its executable path.')
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path not in ('/', '/index.html'):
            self.send_error(404); return
        data = (ROOT / 'preview/index.html').read_bytes()
        self.send_response(200); self.send_header('Content-Type', 'text/html; charset=utf-8'); self.end_headers(); self.wfile.write(data)
    def do_POST(self):
        if self.path != '/render' or self.headers.get('Content-Type') != 'application/json':
            self.send_error(400); return
        origin = self.headers.get('Origin')
        if origin and origin != 'http://' + self.headers.get('Host', ''):
            self.send_error(403); return
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if length > 256000: raise ValueError('Request is too large')
            request = json.loads(self.rfile.read(length))
            if len(request.get('actions', [])) > 250: raise ValueError('Reset the preview after 250 actions')
            request['width'] = min(2200, max(280, int(request.get('width', 1440))))
            request['height'] = min(1800, max(240, int(request.get('height', 960))))
            result = subprocess.run([LUNE, 'run', 'preview/render.luau', json.dumps(request)], cwd=ROOT, capture_output=True, text=True, timeout=15)
            if result.returncode: raise ValueError(result.stderr or result.stdout)
            line = next(line for line in result.stdout.splitlines() if line.startswith('SWEETUI_SNAPSHOT:'))
            data = line.removeprefix('SWEETUI_SNAPSHOT:').encode()
            self.send_response(200); self.send_header('Content-Type', 'application/json'); self.end_headers(); self.wfile.write(data)
        except Exception as error:
            self.send_response(400); self.send_header('Content-Type', 'application/json'); self.end_headers(); self.wfile.write(json.dumps({'error': str(error)}).encode())
    def log_message(self, *_): pass
if __name__ == '__main__':
    parser = argparse.ArgumentParser(); parser.add_argument('--port', type=int, default=8766); args = parser.parse_args()
    print(f'SweetUI preview: http://127.0.0.1:{args.port}', flush=True)
    ThreadingHTTPServer(('127.0.0.1', args.port), Handler).serve_forever()
