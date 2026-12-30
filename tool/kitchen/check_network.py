"""Local integration test with three Dart clients. Run before starting a real shift."""
import json
import subprocess
import threading
from pathlib import Path
from serve import Room, Server, make_tls, address


if __name__ == '__main__':
    room = Room(address())
    with Server(room.host, 8790, room, make_tls()) as server:
        threading.Thread(target=server.serve_forever,daemon=True).start()
        try:
            subprocess.run(['dart',str(Path(__file__).with_name('check_clients.dart'))],
                            input=json.dumps(dict(room.codes, host=room.host)), text=True,
                            timeout=45,check=True)
        finally:
            server.shutdown()
