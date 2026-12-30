import sqlite3
import unittest
from cafe import merge

class QueueTests(unittest.TestCase):
    def test_merge(self):
        db=sqlite3.connect(':memory:')
        o=dict(key='a'*32,pickup=False,total=220,stage=0,date='2026-12-25',address='private',lines=[dict(count=1,name='Чай')])
        self.assertNotIn('address',merge(db,[o])[0])
        merge(db,[dict(o,stage=2)])
        rows=merge(db,[o])
        self.assertEqual(len(rows),1)
        self.assertEqual(rows[0]['stage'],2)
        with self.assertRaises(ValueError):
            merge(db,[dict(o,stage=3,pickup=True)])
        db.close()

    def test_upgrade_table_and_dispatch(self):
        db=sqlite3.connect(':memory:')
        db.execute('CREATE TABLE orders (id TEXT PRIMARY KEY, stage INTEGER, body TEXT)')
        o=dict(key='f'*32,pickup=False,total=450,stage=2,date='2026-12-25',dispatch=2,lines=[dict(count=1,name='Чай')])
        merge(db,[o])
        self.assertEqual(merge(db,[dict(o,dispatch=1)])[0]['dispatch'],2)
        seat=dict(floor=2,slot='18:00–20:00',date='2026-12-25',seat='T5_S4')
        self.assertEqual(merge(db,[dict(o,key='b'*32,seat=seat,dispatch=0)])[0]['seat'],seat)
        with self.assertRaises(ValueError):
            merge(db,[dict(o,seat=seat)])
        db.close()

    def test_local_http(self):
        from cafe import Queue, HTTPServer
        from threading import Thread
        from http.client import HTTPConnection
        import json
        with HTTPServer(('127.0.0.1',0),Queue) as server:
            server.db=sqlite3.connect(':memory:',check_same_thread=False)
            thread=Thread(target=server.handle_request,daemon=True)
            thread.start()
            c=HTTPConnection(*server.server_address,timeout=3)
            data=[dict(key='c'*32,pickup=True,total=120,stage=0,date='2026-12-25',lines=[dict(count=1,name='Чай')])]
            c.request('POST','/orders',json.dumps(data).encode(),{'Content-Type':'application/json','Host':'127.0.0.1:8787'})
            r=c.getresponse()
            self.assertEqual(r.status,200)
            self.assertEqual(json.loads(r.read())[0]['lines'][0]['name'],'Чай')
            thread.join(2)
            c.close()
            server.db.close()
