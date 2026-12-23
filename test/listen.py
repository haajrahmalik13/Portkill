"""Tiny test server: listens on a port until it's killed.

Usage: python3 test/listen.py <port>

The tests use this instead of `python3 -m http.server`, which looks up the
machine's hostname before it starts listening. On GitHub's macOS machines
that lookup can hang, so the server never comes up.
"""

import socket
import sys
import time

server = socket.socket()
server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
server.bind(("127.0.0.1", int(sys.argv[1])))
server.listen()

while True:
    time.sleep(3600)
