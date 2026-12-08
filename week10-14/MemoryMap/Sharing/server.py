"""Run the Memory Map invitation service with Python 3 (standard library only)."""
import argparse
import base64
import hashlib
import hmac
import json
import os
import re
import socket
import signal
import subprocess
import sqlite3
import threading
import queue
from contextlib import closing
from html import escape
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

MOODS = {"Happy": "😊", "Calm": "😌", "Excited": "🤩", "Sad": "😢", "Stressed": "😣", "Tired": "😴"}
CARD = re.compile(r"/(c|owner)/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})")
CSS = Path(__file__).with_name("postcard.css").read_text()


class Problem(Exception):
    def __init__(self, code, message):
        self.code, self.message = code, message


def words(data, key, limit, required=False):
    value = data.get(key, "")
    if not isinstance(value, str) or len(value) > limit or (required and not value.strip()):
        raise Problem(400, "Please check the " + key + " field.")
    return value.strip()


def validate_owner(data):
    owner = {k: words(data, k, size) for k, size in
             [("author", 80), ("place", 2000), ("date", 100), ("title", 8000),
              ("note", 64000), ("mood", 2000), ("cover", 600000), ("credit", 1000), ("source", 2000)]}
    if owner["cover"]:
        try:
            image = base64.b64decode(owner["cover"], validate=True)
            if not image.startswith(b"\xff\xd8\xff"):
                raise ValueError
        except ValueError:
            raise Problem(400, "The cover needs to be a JPEG image.")
    return json.dumps(owner, ensure_ascii=False)


def page(content):
    return ('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" '
            'content="width=device-width, initial-scale=1"><title>A postcard for two · Memory Map</title>'
            '<style>' + CSS + '</style><main><header>Memory Map <span>Postcard for two</span></header>'
            + content + '</main></html>')


def guest_page(row):
    owner = {k: escape(v) for k, v in json.loads(row["owner"]).items()}
    author = owner["author"] or "Your friend"
    cover = '<img class="cover" alt="Shared postcard cover" src="data:image/jpeg;base64,' + owner["cover"] + '">' if owner["cover"] else ""
    credit = owner["credit"]
    if credit and urlsplit(owner["source"]).scheme == "https":
        credit = '<a href="' + owner["source"] + '" rel="noreferrer">' + credit + '</a>'
    body = '<article>' + cover + ('<small>' + credit + '</small>' if credit else '') + '<section><small>' + owner["place"] + ' · ' + owner["date"] + '</small><h1>' + (owner["title"] or 'A postcard for two') + '</h1>'
    body += '<div class="half"><h2>' + author + '</h2><b>' + owner["mood"] + '</b><p>' + (owner["note"] or 'There’s room for a few words here.') + '</p></div>'
    if row["guest"]:
        g = json.loads(row["guest"])
        body += '<div class="half other"><h2>' + escape(g["name"]) + '</h2><b>' + MOODS[g["mood"]] + ' ' + escape(g["mood"]) + '</b><p>' + escape(g["note"]) + '</p></div><p class="status">Your half is saved on this postcard.</p>'
    else:
        choices = ''.join('<option value="' + m + '">' + e + ' ' + m + '</option>' for m, e in MOODS.items())
        body += ('<form method="post"><h2>Add your half</h2><label>Your name<input name="name" required maxlength="60" autocomplete="given-name"></label>'
                 '<label>Your mood<select required name="mood"><option value="" selected disabled>Choose a mood</option>' + choices + '</select></label>'
                 '<label>Your words<textarea name="note" required maxlength="3000" rows="4" placeholder="What will you remember?"></textarea></label>'
                 '<button type="submit">Add my half</button></form>')
    return page(body + '</section></article>')


class Invitations(BaseHTTPRequestHandler):
    # An invitation is a private bearer link. Keep URLs and postcard contents out of access logs.
    def log_message(self, *args):
        pass

    def reply(self, code, body, kind="application/json", **headers):
        payload = (json.dumps(body) if kind == "application/json" else body).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind + "; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Referrer-Policy", "same-origin")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy", "default-src 'none'; img-src data:; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'")
        for k, v in headers.items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(payload)

    def body(self, content_type):
        if self.headers.get_content_type() != content_type:
            raise Problem(415, "Unsupported content type.")
        try:
            n = int(self.headers.get("Content-Length", "-1"))
            if not 0 <= n <= 800000:
                raise Problem(413, "The postcard is too large.")
            raw = self.rfile.read(n).decode()
            data = json.loads(raw) if content_type == "application/json" else {k: v[0] for k, v in parse_qs(raw, max_num_fields=6).items()}
            if not isinstance(data, dict):
                raise ValueError
            return data
        except (ValueError, UnicodeError):
            raise Problem(400, "The postcard could not be read.")

    def route(self):
        match = CARD.fullmatch(urlsplit(self.path).path)
        if not match or match[1] != self.server.audience:
            raise Problem(404, "This invitation is unavailable.")
        kind, ident = match.groups()
        with closing(sqlite3.connect(self.server.db_path, timeout=10)) as db, db:
            db.row_factory = sqlite3.Row
            db.execute("BEGIN IMMEDIATE" if self.command != "GET" else "BEGIN")
            row = db.execute("SELECT * FROM cards WHERE id=?", (ident,)).fetchone()
            if kind == "owner":
                key = self.headers.get("Authorization", "")
                if not re.fullmatch(r"Bearer [a-f0-9-]{36}", key):
                    raise Problem(403, "Missing owner key.")
                digest = hashlib.sha256(key.encode()).hexdigest()
                if row and not hmac.compare_digest(row["keyhash"], digest):
                    raise Problem(403, "This postcard belongs to a different writer.")
                if self.command == "DELETE":
                    # A tombstone also blocks a delayed upload from recreating a deleted invitation.
                    db.execute("INSERT INTO cards (id,keyhash,owner) VALUES (?,?,NULL) ON CONFLICT(id) DO UPDATE SET owner=NULL,guest=NULL", (ident,digest))
                    db.commit()
                    return self.reply(200, {})
                if row and row["owner"] is None:
                    raise Problem(410, "This invitation has been closed.")
                if self.command == "PUT":
                    data = self.body("application/json")
                    revision = data.get("revision")
                    if type(revision) is not int or not 1 <= revision < 2**53:
                        raise Problem(400, "Invalid postcard revision.")
                    owner = validate_owner(data)
                    db.execute("INSERT INTO cards (id,keyhash,revision,owner) VALUES (?,?,?,?) ON CONFLICT(id) DO UPDATE SET revision=excluded.revision,owner=excluded.owner WHERE excluded.revision>cards.revision", (ident,digest,revision,owner))
                    db.commit()
                    row = db.execute("SELECT * FROM cards WHERE id=?", (ident,)).fetchone()
                elif self.command != "GET":
                    raise Problem(405, "Unsupported action.")
                if not row:
                    raise Problem(404, "This invitation could not be found.")
                return self.reply(200, {"link":self.server.guest_origin+"/c/"+ident, "revision":row["revision"], "guest":json.loads(row["guest"]) if row["guest"] else None})
            if not row or row["owner"] is None:
                raise Problem(404, "This invitation is no longer available.")
            if self.command == "GET":
                return self.reply(200, guest_page(row), "text/html")
            if self.command != "POST":
                raise Problem(405, "Unsupported action.")
            origin = self.headers.get("Origin")
            # Some browsers suppress Origin on a POST. Fetch Metadata can still attest to a same-origin form.
            local_form = self.headers.get("Sec-Fetch-Site") == "same-origin"
            if origin and not (origin == "null" and local_form) and urlsplit(origin).netloc.lower() != self.headers.get("Host", "").lower():
                raise Problem(403, "Please submit from the invitation page.")
            data = self.body("application/x-www-form-urlencoded")
            guest = {k: words(data, k, size, True) for k, size in [("name", 60), ("mood", 30), ("note", 3000)]}
            if guest["mood"] not in MOODS:
                raise Problem(400, "Please choose a mood.")
            if row["guest"] and json.loads(row["guest"]) != guest:
                raise Problem(409, "A friend has already filled this half. Reopen the invitation to read it.")
            db.execute("UPDATE cards SET guest=? WHERE id=?", (json.dumps(guest),ident))
            db.commit()
            self.reply(303, "", "text/html", Location="/c/"+ident)

    def handle_card(self):
        try:
            self.route()
        except Problem as error:
            if self.server.audience == "c":
                self.reply(error.code, page('<article><section><p>' + escape(error.message) + '</p></section></article>'), "text/html")
            else:
                self.reply(error.code, {"message":error.message})
        except sqlite3.Error:
            self.reply(503, {"message":"Storage is busy. Please try again."})
    do_GET = do_POST = do_PUT = do_DELETE = handle_card


def initialize_database(path):
    with closing(sqlite3.connect(path)) as db:
        db.execute("CREATE TABLE IF NOT EXISTS cards (id TEXT PRIMARY KEY,keyhash TEXT NOT NULL,revision INTEGER NOT NULL DEFAULT 0,owner TEXT,guest TEXT)")
        db.commit()


def serve_online(owner, guest):
    """Publish just the guest listener. The app still talks to the Mac directly."""
    # Use anonymous SSH with a dedicated known-hosts file. The Mac's own SSH keys stay unused.
    command = [
        "/usr/bin/ssh", "-F", "/dev/null", "-T", "-o", "BatchMode=yes", "-o", "IdentityAgent=none",
        "-o", "IdentityFile=none", "-o", "ExitOnForwardFailure=yes", "-o", "ConnectTimeout=12",
        "-o", "ServerAliveInterval=30", "-o", "ServerAliveCountMax=3",
        "-o", "StrictHostKeyChecking=accept-new", "-o", "UserKnownHostsFile=guest-service.known_hosts",
        "-R", f"80:127.0.0.1:{guest.server_port}", "nokey@localhost.run", "--", "--output", "json",
    ]
    tunnel = subprocess.Popen(command, cwd=owner.db_path.resolve().parent, stdout=subprocess.PIPE,
                              stderr=None, text=True, stdin=subprocess.DEVNULL)
    addresses = queue.Queue()

    def read_addresses():
        try:
            for line in tunnel.stdout:
                try:
                    event = json.loads(line)
                except ValueError:
                    continue
                if event.get("type") == "run.localhost.tunnel.registered":
                    host = event.get("subject", "")
                    if re.fullmatch(r"[A-Za-z0-9.-]+", host):
                        addresses.put("https://" + host)
        finally:
            addresses.put(None)

    try:
        threading.Thread(target=read_addresses, daemon=True).start()
        print("Connecting the guest page to the internet…", flush=True)
        try:
            origin = addresses.get(timeout=40)
        except queue.Empty:
            origin = None
        if not origin:
            raise SystemExit("Could not connect to localhost.run. Check the Mac’s internet connection, then reopen Start Sharing.command.")
        owner.guest_origin = guest.guest_origin = origin
        for service in (owner, guest):
            threading.Thread(target=service.serve_forever, daemon=True).start()
        print("Ready. In the iPhone simulator, tap Invite, then Create invitation link.", flush=True)
        print("Keep this window open and the Mac awake until your friend replies.", flush=True)
        # The free service can rotate its address while it is running.
        while True:
            origin = addresses.get()
            if origin is None:
                raise SystemExit("Sharing stopped. Reopen the launcher and share the card’s latest link.")
            owner.guest_origin = guest.guest_origin = origin
    finally:
        tunnel.terminate()
        try:
            tunnel.wait(timeout=5)
        except subprocess.TimeoutExpired:
            tunnel.kill()
            tunnel.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lan", action="store_true", help="Make the guest page and phone app endpoint available on this Wi-Fi")
    parser.add_argument("--address", help="Guest-facing hostname, e.g. My-Mac.local")
    online = parser.add_mutually_exclusive_group()
    online.add_argument("--internet", action="store_true", help="Start a temporary public HTTPS guest page")
    online.add_argument("--public-url", help="Optional HTTPS origin forwarded to the guest port only")
    parser.add_argument("--port", type=int, help="Owner API port (local 8769, internet demo 8781; guest uses the next port)")
    parser.add_argument("--db", type=Path)
    args = parser.parse_args()
    if args.port is None:
        args.port = 8781 if args.internet else 8769
    host = args.address or (socket.gethostname().rstrip(".") if args.lan else "localhost")
    origin = (args.public_url or ("http://"+host+":"+str(args.port+1))).rstrip("/")
    bind = "0.0.0.0" if args.lan else "127.0.0.1"
    if args.db is None:
        storage = Path.home() / "Library" / "Application Support" / "Memory Map Sharing"
        args.db = storage / ("online-cards.sqlite3" if args.internet else "cards.sqlite3")
    args.db.parent.mkdir(parents=True, exist_ok=True)
    os.umask(0o077)
    initialize_database(args.db)
    # Reserve both ports before opening the tunnel so it always targets this guest service.
    guest_bind = "127.0.0.1" if args.internet else bind
    try:
        with ThreadingHTTPServer((bind, args.port), Invitations) as owner, \
             ThreadingHTTPServer((guest_bind, args.port + 1), Invitations) as guest:
            for service, audience in [(owner, "owner"), (guest, "c")]:
                service.audience, service.db_path, service.guest_origin = audience, args.db, origin
            if args.internet:
                def stop(signum, frame):
                    raise SystemExit(0)
                signal.signal(signal.SIGTERM, stop)
                signal.signal(signal.SIGHUP, stop)
                if args.lan:
                    print(f"Author iPhone endpoint: http://{host}:{args.port}", flush=True)
                serve_online(owner, guest)
            else:
                print("App endpoint: http://"+host+":"+str(args.port)+" | Guest page: "+origin, flush=True)
                threading.Thread(target=owner.serve_forever, daemon=True).start()
                guest.serve_forever()
    except KeyboardInterrupt:
        pass
    except OSError as error:
        raise SystemExit(f"Could not start sharing: {error}. Close any previous sharing window and try again.")


if __name__ == "__main__":
    main()
