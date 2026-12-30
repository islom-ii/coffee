"""Local demo order queue. Run on the same computer as the desktop app."""
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
import re
import sqlite3
from pathlib import Path

def merge(db, batch):
    # Stable IDs make reconnects idempotent. Ignore guest contact details.
    clean = []
    for row in batch:
        key = row['key']
        if not re.fullmatch('[0-9a-f]{32}', key) or type(row['pickup']) is not bool:
            raise ValueError
        stage = row['stage']
        if type(stage) is not int or not 0 <= stage <= 4 or (stage == 3 and row['pickup']):
            raise ValueError
        if type(row['total']) is not int or not 0 < row['total'] <= 100000000:
            raise ValueError
        lines = row['lines']
        if not isinstance(lines,list) or not 1 <= len(lines) <= 300:
            raise ValueError
        for line in lines:
            if not isinstance(line['name'],str) or len(line['name'])>256 or type(line['count']) is not int or not 1<=line['count']<=10000:
                raise ValueError
        dispatch = row.get('dispatch') or 0
        seat = row.get('seat')
        if type(dispatch) is not int or not 0 <= dispatch <= 4 or (dispatch == 4 and stage < 3):
            raise ValueError
        if seat is not None:
            if not isinstance(seat,dict) or row['pickup'] or stage == 3 or (seat.get('floor') or 1) not in (1,2) or not re.fullmatch('T[1-6]_S[1-6]',seat['seat']):
                raise ValueError
            seat = dict(floor=seat.get('floor') or 1,seat=seat['seat'],date=seat['date'],slot=seat['slot'])
        if dispatch and (seat or row['pickup'] or stage<2):
            raise ValueError
        clean.append((key,stage,dispatch,json.dumps(dict(seat=seat,pickup=row['pickup'],total=row['total'],date=row['date'],
            lines=[dict(name=x['name'],count=x['count']) for x in lines]),ensure_ascii=False)))
    with db:
        db.execute('CREATE TABLE IF NOT EXISTS orders (id TEXT PRIMARY KEY, stage INTEGER, body TEXT)')
        if 'dispatch' not in {r[1] for r in db.execute('PRAGMA table_info(orders)')}:
            db.execute('ALTER TABLE orders ADD COLUMN dispatch INTEGER NOT NULL DEFAULT 0')
        db.executemany('''INSERT INTO orders(id,stage,dispatch,body) VALUES (?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET stage=max(stage,excluded.stage),
            dispatch=max(dispatch,excluded.dispatch)''',clean)
    return [dict(json.loads(body),key=key,stage=stage,number=num,dispatch=dispatch)
            for num,key,stage,dispatch,body in db.execute(
        'SELECT rowid,id,stage,dispatch,body FROM orders ORDER BY rowid DESC LIMIT 200')]

class Queue(BaseHTTPRequestHandler):
    def do_POST(self):
        if self.path!='/orders' or self.headers.get('Host')!='127.0.0.1:8787' or self.headers.get('Origin') or self.headers.get('Content-Type')!='application/json':
            return self.send_error(403)
        try:
            length=int(self.headers.get('Content-Length','0'))
            if not 0<length<=2000000:
                return self.send_error(413)
            data=json.loads(self.rfile.read(length))
            if not isinstance(data,list) or len(data)>200:
                raise ValueError
            output=json.dumps(merge(self.server.db,data)).encode()
        except (ValueError,KeyError,TypeError):
            return self.send_error(400)
        self.send_response(200)
        self.send_header('Content-Type','application/json')
        self.send_header('Content-Length',str(len(output)))
        self.end_headers()
        self.wfile.write(output)

if __name__=='__main__':
    with HTTPServer(('127.0.0.1',8787),Queue) as server:
        server.db=sqlite3.connect(Path(__file__).with_name('orders.sqlite3'))
        server.serve_forever()
