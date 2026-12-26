import os
import threading
import urllib.error
import urllib.request
from pathlib import Path

import pytest

from service import serve


def test_health_address() -> None:
    server = serve("backend", 0)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = f"http://127.0.0.1:{server.server_address[1]}"
    try:
        with urllib.request.urlopen(f"{url}/healthz", timeout=5) as answer:
            assert answer.read() == b"backend ok\n"
        with pytest.raises(urllib.error.HTTPError):
            urllib.request.urlopen(f"{url}/other", timeout=5)
    finally:
        server.shutdown()
        server.server_close()
    # Trial step c (trial.md): with this marker file the first attempt of a run fails on purpose.
    if Path(__file__).with_name("fail-first-attempt").exists():
        assert os.environ.get("GITHUB_RUN_ATTEMPT") != "1", "failing on purpose (trial step c)"
