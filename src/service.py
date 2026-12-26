"""A health address and nothing else. The argument names the role: backend or worker."""

import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def handler(role: str) -> type[BaseHTTPRequestHandler]:
    class Health(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path != "/healthz":
                self.send_error(404)
                return
            body = f"{role} ok\n".encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    return Health


def serve(role: str, port: int = 8000) -> ThreadingHTTPServer:
    return ThreadingHTTPServer(("0.0.0.0", port), handler(role))


if __name__ == "__main__":  # pragma: no cover
    serve(sys.argv[1]).serve_forever()
