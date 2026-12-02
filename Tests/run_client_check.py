"""Start a temporary API for the compiled Swift contract check."""
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Backend"))
from server import PantryServer

with TemporaryDirectory() as directory:
    with PantryServer(("127.0.0.1", 0), Path(directory) / "check.sqlite3") as server:
        thread = Thread(target=server.serve_forever)
        thread.start()
        try:
            subprocess.run([sys.argv[1], f"http://127.0.0.1:{server.server_port}"], check=True)
        finally:
            server.shutdown()
            thread.join()
