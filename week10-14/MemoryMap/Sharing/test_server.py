"""Exercise both writing orders, duplicate sends and a closed invitation."""
import json
import tempfile
import threading
import unittest
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlencode
from uuid import uuid4

from server import Invitations, initialize_database


class PostcardTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        path = Path(temp.name) / "cards.db"
        initialize_database(path)
        self.id = str(uuid4())
        self.key = str(uuid4())
        self.ports = {}
        for audience in ["c", "owner"]:
            service = ThreadingHTTPServer(("127.0.0.1", 0), Invitations)
            service.db_path, service.audience = path, audience
            self.ports[audience] = service.server_port
            service.guest_origin = "http://localhost:" + str(self.ports["c"])
            threading.Thread(target=service.serve_forever, daemon=True).start()
            self.addCleanup(service.server_close)
            self.addCleanup(service.shutdown)

    def request(self, side, method, body=None, key=None):
        headers = {}
        if side == "owner":
            headers["Authorization"] = "Bearer " + (key or self.key)
            headers["Content-Type"] = "application/json"
            body = json.dumps(body) if body is not None else None
        elif body is not None:
            headers["Content-Type"] = "application/x-www-form-urlencoded"
            body = urlencode(body)
        conn = HTTPConnection("127.0.0.1", self.ports[side], timeout=3)
        try:
            conn.request(method, "/" + side + "/" + self.id, body, headers)
            resp = conn.getresponse()
            return resp.status, resp.read().decode()
        finally:
            conn.close()

    def test_host_first_and_closing(self):
        self.assertEqual(self.request("owner", "PUT", {"revision":1, "note":"We shared lunch."})[0], 200)
        self.assertIn("We shared lunch.", self.request("c","GET")[1])
        guest = {"name":"Guest","mood":"Happy","note":"The last dumpling."}
        self.assertEqual(self.request("c","POST",guest)[0],303)
        self.assertEqual(self.request("c","POST",guest)[0],303)
        self.assertEqual(json.loads(self.request("owner","GET")[1])["guest"],guest)
        self.assertEqual(self.request("owner","GET",key=str(uuid4()))[0],403)
        self.assertEqual(self.request("owner","DELETE")[0],200)
        self.assertEqual(self.request("c","GET")[0],404)
        self.assertEqual(self.request("owner","PUT",{"revision":2, "note":"A delayed save"})[0],410)

    def test_invite_first_and_concurrent_replies(self):
        self.assertEqual(self.request("owner","PUT",{"revision":1,"place":"Chinatown"})[0],200)
        def submit(name):
            return self.request("c","POST",{"name":name,"note":"Good company.","mood":"Calm"})[0]
        with ThreadPoolExecutor(max_workers=2) as pool:
            self.assertEqual(sorted(pool.map(submit,["One","Two"])),[303,409])
        self.request("owner","PUT",{"revision":2,"note":"My half, afterwards."})
        self.request("owner","PUT",{"revision":1,"note":"Old draft"})
        html = self.request("c","GET")[1]
        self.assertIn("Good company.",html)
        self.assertIn("My half, afterwards.",html)
        self.assertNotIn("Old draft",html)


if __name__ == "__main__":
    unittest.main()
