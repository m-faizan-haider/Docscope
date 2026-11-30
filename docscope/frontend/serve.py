import os
import sys
import http.server
import socketserver
import http.client
import urllib.parse

PORT = 3000
BACKEND_HOST = "127.0.0.1"
BACKEND_PORT = 8080
DIRECTORY = os.path.dirname(os.path.abspath(__file__))

API_PREFIXES = (
    "/auth",
    "/admin",
    "/owner",
    "/query",
    "/chat",
    "/register",
    "/health",
    "/docs",
    "/openapi.json",
)

class ProxyAndStaticHandler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=DIRECTORY, **kwargs)

    def is_api_request(self):
        path = urllib.parse.urlparse(self.path).path
        for prefix in API_PREFIXES:
            if path == prefix or path.startswith(prefix + "/"):
                return True
        return False

    def do_OPTIONS(self):
        self.send_response(200)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, PATCH, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization, Accept, X-Requested-With")
        self.send_header("Access-Control-Max-Age", "86400")
        self.end_headers()

    def do_GET(self):
        if self.is_api_request():
            self.proxy_request("GET")
        else:
            # SPA fallback: if file does not exist, serve index.html
            parsed_path = urllib.parse.urlparse(self.path).path.lstrip("/")
            local_file = os.path.join(DIRECTORY, parsed_path)
            if not os.path.exists(local_file) or (os.path.isdir(local_file) and not os.path.exists(os.path.join(local_file, "index.html"))):
                self.path = "/index.html"
            super().do_GET()

    def do_POST(self):
        if self.is_api_request():
            self.proxy_request("POST")
        else:
            self.send_error(405, "Method Not Allowed")

    def do_PUT(self):
        if self.is_api_request():
            self.proxy_request("PUT")
        else:
            self.send_error(405, "Method Not Allowed")

    def do_PATCH(self):
        if self.is_api_request():
            self.proxy_request("PATCH")
        else:
            self.send_error(405, "Method Not Allowed")

    def do_DELETE(self):
        if self.is_api_request():
            self.proxy_request("DELETE")
        else:
            self.send_error(405, "Method Not Allowed")

    def proxy_request(self, method):
        try:
            content_length = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(content_length) if content_length > 0 else None

            conn = http.client.HTTPConnection(BACKEND_HOST, BACKEND_PORT, timeout=150)
            
            # Forward headers, excluding hop-by-hop
            req_headers = {}
            for key, val in self.headers.items():
                if key.lower() not in ("host", "connection"):
                    req_headers[key] = val
            req_headers["Host"] = f"{BACKEND_HOST}:{BACKEND_PORT}"

            conn.request(method, self.path, body=body, headers=req_headers)
            res = conn.getresponse()

            self.send_response(res.status)
            for header, val in res.getheaders():
                # Don't forward hop-by-hop headers
                if header.lower() not in ("transfer-encoding", "connection"):
                    self.send_header(header, val)
            
            # Ensure CORS
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, PATCH, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization, Accept, X-Requested-With")
            self.end_headers()

            # Stream response body to client
            while True:
                chunk = res.read1(8192) if hasattr(res, "read1") else res.read(1024)
                if not chunk:
                    break
                self.wfile.write(chunk)
                self.wfile.flush()

            conn.close()
        except Exception as e:
            err_msg = f'{{"detail": "Proxy error to backend: {str(e)}"}}'.encode("utf-8")
            try:
                self.send_response(502)
                self.send_header("Content-Type", "application/json")
                self.send_header("Access-Control-Allow-Origin", "*")
                self.send_header("Content-Length", str(len(err_msg)))
                self.end_headers()
                self.wfile.write(err_msg)
            except Exception:
                pass

    def end_headers(self):
        # Add CORS and manifest headers for web
        if not self.headers_sent if hasattr(self, 'headers_sent') else True:
            pass
        super().end_headers()

if __name__ == "__main__":
    os.chdir(DIRECTORY)
    socketserver.TCPServer.allow_reuse_address = True
    try:
        import socket
        hostname = socket.gethostname()
        ips = [ip for ip in socket.gethostbyname_ex(hostname)[2] if not ip.startswith("127.") and not ip.startswith("169.254")]

        print("=" * 66, flush=True)
        print("   DocScope - Sovereign AI Document Intelligence Platform", flush=True)
        print("   Khwaja Fareed UEIT • Final Year Project (100% Offline Ready)", flush=True)
        print("=" * 66, flush=True)
        print(" [OK] Unified Web & Reverse Proxy Server active.", flush=True)
        print(flush=True)
        print(f" >>> ACCESS ON YOUR LAPTOP:", flush=True)
        print(f"     http://localhost:{PORT}", flush=True)
        print(flush=True)
        print(f" >>> ACCESS ON YOUR MOBILE PHONE (NO INTERNET NEEDED):", flush=True)
        for ip in ips:
            print(f"     http://{ip}:{PORT}", flush=True)
        print("     (Connect laptop & phone to same Wi-Fi or Phone Hotspot)", flush=True)
        print("=" * 66, flush=True)
        print(flush=True)

        with socketserver.TCPServer(("", PORT), ProxyAndStaticHandler) as httpd:
            httpd.serve_forever()
    except Exception as e:
        print(f"[!] Server error: {e}")
        sys.exit(1)
