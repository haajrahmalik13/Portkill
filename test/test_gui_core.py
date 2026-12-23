"""Tests for gui/portkill_core.py. Run with: make test

These don't open a window, so they also run on CI machines with no screen.
"""

import os
import random
import socket
import subprocess
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "gui"))
import portkill_core as core  # noqa: E402


def port_is_free(port):
    with socket.socket() as s:
        return s.connect_ex(("127.0.0.1", port)) != 0


def free_random_port():
    while True:
        port = random.randint(20000, 40000)
        if port_is_free(port):
            return port


class ParsePlainTests(unittest.TestCase):
    def test_reads_rows(self):
        rows = core.parse_plain("3000\t123\tnode\t2h 14m\t/Users/me/shop\n")
        self.assertEqual(rows, [core.Port(3000, 123, "node", "2h 14m", "/Users/me/shop")])

    def test_dash_means_unknown(self):
        (row,) = core.parse_plain("5000\t9\t-\t-\t-")
        self.assertEqual((row.program, row.uptime, row.folder), ("", "", ""))

    def test_dev_vs_system(self):
        dev, system, unknown = core.parse_plain(
            "3000\t1\tnode\t1s\t/code/app\n5000\t2\tControlCenter\t1d 2h\t/\n6000\t3\tx\t1s\t-\n")
        self.assertTrue(dev.is_dev)
        self.assertFalse(system.is_dev)
        self.assertFalse(unknown.is_dev)

    def test_skips_junk_lines(self):
        self.assertEqual(core.parse_plain("\nno ports in use\nabc\t1\tx\ty\tz\n"), [])


class PortkillTests(unittest.TestCase):
    """Run the real script against a real test server."""

    def setUp(self):
        self.portkill = core.find_portkill()
        self.assertIsNotNone(self.portkill, "portkill script not found")
        self.server = None

    def tearDown(self):
        if self.server and self.server.poll() is None:
            self.server.kill()
        if self.server:
            self.server.wait()

    def start_server(self, folder):
        port = free_random_port()
        self.server = subprocess.Popen(
            [sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), "listen.py"), str(port)],
            cwd=folder, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):  # up to 10s: a cold Python start can be slow
            if not port_is_free(port):
                return port
            time.sleep(0.1)
        self.fail("test server never started")

    def test_list_and_free(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = os.path.join(tmp, "gui-test-app")
            os.mkdir(folder)
            port = self.start_server(folder)

            mine = [p for p in core.list_ports(self.portkill) if p.port == port]
            self.assertEqual(len(mine), 1)
            self.assertTrue(mine[0].folder.endswith("/gui-test-app"))
            self.assertTrue(mine[0].is_dev)

            ok, message = core.free_port(self.portkill, port)
            self.assertTrue(ok, message)
            self.assertIn("is free", message)
            self.assertTrue(port_is_free(port))

    def test_free_port_that_is_already_free(self):
        port = free_random_port()
        ok, message = core.free_port(self.portkill, port)
        self.assertTrue(ok)
        self.assertIn("nothing running", message)


if __name__ == "__main__":
    unittest.main()
