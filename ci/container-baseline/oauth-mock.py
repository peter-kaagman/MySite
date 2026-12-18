"""Synthetic identity provider. Served only on the CI internal Docker network."""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

ACCOUNTS = {
    "fixture-admin": "fixture-admin@example.invalid",
    "fixture-visitor": "fixture-visitor@example.invalid",
}

class Handler(BaseHTTPRequestHandler):
    def respond(self, status, body):
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        if self.path == "/ready":
            return self.respond(200, {"ready": True})
        if self.path != "/userinfo":
            return self.respond(404, {"error": "unknown_path"})
        token = self.headers.get("Authorization", "").removeprefix("Bearer ")
        if token not in ACCOUNTS:
            return self.respond(401, {"error": "invalid_token"})
        return self.respond(200, {"email": ACCOUNTS[token], "email_verified": True})

    def do_POST(self):
        if self.path != "/token":
            return self.respond(404, {"error": "unknown_path"})
        length = int(self.headers.get("Content-Length", "0"))
        if length > 16384:
            return self.respond(400, {"error": "body_too_large"})
        params = parse_qs(self.rfile.read(length).decode())
        code = params.get("code", [""])[0]
        if (code not in ACCOUNTS or
                params.get("client_id") != ["ci-fixture-client"] or
                params.get("client_secret") != ["ci-fixture-secret"] or
                params.get("grant_type") != ["authorization_code"] or
                params.get("redirect_uri") != ["http://127.0.0.1:5000/auth/callback/google"]):
            return self.respond(400, {"error": "invalid_grant"})
        return self.respond(200, {"access_token": code, "token_type": "Bearer"})

ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
