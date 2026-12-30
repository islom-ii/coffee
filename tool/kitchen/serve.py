"""A local kitchen dashboard on loopback and a separate HTTPS endpoint for paired phones."""
import ipaddress
import json
import os
import ssl
import subprocess
import sys
import threading
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from identity import CERT, KEY
from room import Problem, Room, require

WEB = '127.0.0.1:8789'
HTML = Path(__file__).with_name('dashboard.html')


def address():
    for device in ['en0', 'en1', 'en2', 'en3', 'bridge100']:
        result = subprocess.run(['/usr/sbin/ipconfig', 'getifaddr', device], capture_output=True, text=True)
        if result.returncode == 0:
            host = result.stdout.strip()
            if any(ipaddress.ip_address(host) in ipaddress.ip_network(net)
                   for net in ('10.0.0.0/8','172.16.0.0/12','192.168.0.0/16')):
                return host
    raise SystemExit('Подключите Mac к Wi-Fi с частным адресом и запустите кухню снова.')


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, code, body, kind='application/json'):
        try:
            buf = body if isinstance(body, bytes) else json.dumps(body, ensure_ascii=False).encode()
            self.send_response(code)
            self.send_header('Content-Type', kind+'; charset=utf-8')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('Content-Length', str(len(buf)))
            self.send_header('Referrer-Policy', 'no-referrer')
            self.send_header('Content-Security-Policy', "default-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'")
            self.end_headers()
            self.wfile.write(buf)
        except OSError:
            pass

    def do_GET(self):
        if self.server.local and self.path == '/' and self.headers.get('Host') == WEB:
            self.send(200, HTML.read_bytes(), 'text/html')
        else:
            self.send(404, {})

    def do_POST(self):
        try:
            room = self.server.room
            auth = self.headers.get('Authorization', '').removeprefix('Bearer ')
            if self.server.local:
                require(self.headers.get('Host') == WEB and self.headers.get('Origin') == 'http://'+WEB
                        and auth == room.admin and self.path in ('/watch','/act'), 'Доступ закрыт', 403)
            else:
                require(auth != room.admin and 'Origin' not in self.headers, 'Доступ закрыт', 403)
            size = int(self.headers.get('Content-Length', '0'))
            require(0 < size <= 8192 and self.headers.get_content_type() == 'application/json')
            data = json.loads(self.rfile.read(size))
            require(type(data) is dict)
            self.send(200, room.handle(self.path, auth, data, self.client_address[0]))
        except Problem as error:
            self.send(error.status, dict(error=str(error)))
        except (ValueError, TypeError, RecursionError, OverflowError, OSError):
            self.send(400, dict(error='Проверьте данные'))


class Server(ThreadingHTTPServer):
    request_queue_size = 32

    def __init__(self, host, port, room, tls=None):
        self.local = tls is None
        self.room = room
        self.tls = tls
        super().__init__((host, port), Handler)

    def process_request_thread(self, sock, client):
        sock.settimeout(20)
        try:
            if self.tls:
                sock = self.tls.wrap_socket(sock, server_side=True)
            super().process_request_thread(sock, client)
        except OSError:
            sock.close()


def make_tls():
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    ctx.load_cert_chain(CERT, KEY)
    return ctx


def main():
    room = Room(address())
    if not CERT.exists() or not KEY.exists():
        sys.exit('Нет ключей этой кухни на Mac. Используйте Mac, с которого собрана версия приложения.')
    with Server('127.0.0.1', 8789, room) as web, Server(room.host, 8790, room, make_tls()) as phones:
        threading.Thread(target=phones.serve_forever, daemon=True).start()
        print('FoodPoint · Кухня работает. Телефоны и Mac должны быть в одной сети Wi-Fi.')
        print('При запросе macOS разрешите входящие подключения Python. Для остановки нажмите Ctrl+C.')
        url = 'http://'+WEB+'/#'+room.admin
        if '--no-browser' not in sys.argv:
            webbrowser.open(url)
        try:
            web.serve_forever()
        except KeyboardInterrupt:
            print('Смена закрыта, временные данные удалены.')
        finally:
            phones.shutdown()


if __name__ == '__main__':
    main()
