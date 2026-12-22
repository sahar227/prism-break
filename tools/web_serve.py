# Serves the browser build from this computer only: python tools/web_serve.py [port] [--open]
import http.server, os, sys, webbrowser
port = int(next((a for a in sys.argv[1:] if a.isdigit()), 8060))
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'web'))
class H(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, '.wasm': 'application/wasm', '.js': 'text/javascript'}
    def end_headers(self): self.send_header('Cache-Control', 'no-cache'); super().end_headers()
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(('127.0.0.1', port), H)
print(f'PRISM BREAK is at http://localhost:{port}   (close this window to stop)')
if '--open' in sys.argv: webbrowser.open(f'http://localhost:{port}')
s.serve_forever()
