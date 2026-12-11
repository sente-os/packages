"""Serves the current folder to the guest on port 8000, and keeps what it puts."""
import http.server, os

class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_PUT(self):
        path = self.translate_path(self.path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path + ".part", "wb") as f:
            if self.headers.get("Transfer-Encoding") == "chunked":
                while size := int(self.rfile.readline().split(b";")[0], 16):
                    f.write(self.rfile.read(size))
                    self.rfile.readline()
                self.rfile.readline()
            else:
                left = int(self.headers.get("Content-Length", 0))
                while left and (data := self.rfile.read(min(left, 1 << 20))):
                    f.write(data)
                    left -= len(data)
        os.rename(path + ".part", path)
        self.send_response(201)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def handle_expect_100(self):
        self.send_response_only(100)
        self.end_headers()
        return True

http.server.ThreadingHTTPServer(("127.0.0.1", 8000), Handler).serve_forever()
