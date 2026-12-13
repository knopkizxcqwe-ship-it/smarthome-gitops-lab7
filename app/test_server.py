import http.client
import json
import threading
import unittest
from http.server import ThreadingHTTPServer

from server import Handler, MESSAGE, THRESHOLD, VERSION


class ReadingsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        cls.addClassCleanup(cls.server.server_close)
        cls.thread = threading.Thread(target=cls.server.serve_forever)
        cls.thread.start()
        cls.addClassCleanup(cls.thread.join)
        cls.addClassCleanup(cls.server.shutdown)

    def get(self, path):
        connection = http.client.HTTPConnection(*self.server.server_address, timeout=3)
        try:
            connection.request("GET", path)
            response = connection.getresponse()
            return response.status, json.load(response)
        finally:
            connection.close()

    def test_root(self):
        self.assertEqual(self.get("/"), (200, {
            "service": "readings", "version": VERSION, "message": MESSAGE,
            "alert_threshold_c": THRESHOLD,
        }))

    def test_health(self):
        for path in ("/health/live", "/health/ready"):
            with self.subTest(path=path):
                self.assertEqual(self.get(path), (200, {"status": "ok"}))

    def test_unknown_path(self):
        self.assertEqual(self.get("/missing"), (404, {"error": "not_found"}))
