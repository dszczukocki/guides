# Python 3 Networking and Protocols

Dec 24, 2026

Sockets, framing, event loops, TLS, HTTP clients, WebSockets, SSE, binary wire formats and network testing for application developers on Python 3.15. Defensive/engineering focus; the "Python 3 for Ethical Pentesters" series covers offensive tooling.

Most examples use `socket.socketpair()` (two connected sockets, no ports, no network), so they run anywhere. The same code works unchanged on TCP sockets.

## Contents

- [1. Mental model](#1-mental-model)
- [2. TCP client and server with `socket`](#2-tcp-client-and-server-with-socket)
- [3. Framing: why `recv` returns partial data](#3-framing-why-recv-returns-partial-data)
- [4. DNS and addresses](#4-dns-and-addresses)
- [5. `selectors`: an event loop by hand](#5-selectors-an-event-loop-by-hand)
- [6. asyncio: streams vs protocols/transports](#6-asyncio-streams-vs-protocolstransports)
- [7. UDP: a StatsD client and collector](#7-udp-a-statsd-client-and-collector)
- [8. TLS with `ssl`](#8-tls-with-ssl)
- [9. HTTP clients with httpx](#9-http-clients-with-httpx)
  - [Retries: backoff, jitter, idempotency](#retries-backoff-jitter-idempotency)
  - [Streaming download with resume](#streaming-download-with-resume)
  - [HTTP/2, proxies, async](#http2-proxies-async)
- [10. Standard library HTTP: `urllib.request` and `http.server`](#10-standard-library-http-urllibrequest-and-httpserver)
- [11. WebSockets with `websockets`](#11-websockets-with-websockets)
- [12. Server-Sent Events client](#12-server-sent-events-client)
- [13. gRPC pointer](#13-grpc-pointer)
- [14. Serialization on the wire](#14-serialization-on-the-wire)
- [15. `ipaddress`](#15-ipaddress)
- [16. Diagnostics from Python](#16-diagnostics-from-python)
- [17. Failure modes and socket options](#17-failure-modes-and-socket-options)
- [18. Testing network code](#18-testing-network-code)
- [19. Cheat sheet](#19-cheat-sheet)

## 1. Mental model

| Layer | What you get | Python API |
|---|---|---|
| TCP | ordered, reliable **byte stream**, no message boundaries | `socket`, asyncio streams/protocols |
| UDP | unreliable, unordered **datagrams**, boundaries preserved | `SOCK_DGRAM`, `DatagramProtocol` |
| TLS | encrypted, authenticated stream over TCP | `ssl.SSLContext`, `ssl=` in asyncio |
| HTTP/1.1, HTTP/2 | request/response over pooled connections | `httpx`, `urllib.request` |
| WebSocket | full-duplex messages over one upgraded HTTP connection | `websockets` |
| SSE | server → client text events over a long HTTP response | `httpx` streaming + parser |
| gRPC | protobuf RPC over HTTP/2 | `grpcio` |

- `recv(n)` returns **1 to n** bytes, or `b""` when the peer closed. One `send` is not one `recv`.
- Every network call needs a timeout. The default is "wait forever".
- Every protocol needs framing (length prefix or delimiter) and a maximum message size.
- A connection can die silently (half-open). Detect it with read timeouts, heartbeats or keepalive.

## 2. TCP client and server with `socket`

```python
import socket
import threading

def handle(conn: socket.socket) -> None:
    with conn:
        conn.settimeout(30)                    # idle clients must not pin a thread forever
        while chunk := conn.recv(65536):       # b"" = peer finished sending
            conn.sendall(chunk)                # send() may write only part; sendall() loops

def serve(srv: socket.socket) -> None:
    while True:
        try:
            conn, _addr = srv.accept()
        except OSError:                        # listening socket closed -> stop
            return
        threading.Thread(target=handle, args=(conn,), daemon=True).start()

# One socket for IPv4 + IPv6; port 0 = kernel picks a free port.
# create_server() sets SO_REUSEADDR on POSIX (restart without "Address already in use").
if socket.has_dualstack_ipv6():
    srv = socket.create_server(("", 0), family=socket.AF_INET6, dualstack_ipv6=True)
else:
    srv = socket.create_server(("", 0))
port = srv.getsockname()[1]
threading.Thread(target=serve, args=(srv,), daemon=True).start()

# create_connection(): resolves, tries every address (::1, then 127.0.0.1), applies the timeout
with socket.create_connection(("localhost", port), timeout=5) as c:
    c.sendall(b"hello\n")
    c.shutdown(socket.SHUT_WR)                 # half-close: "done sending", still readable
    reply = b"".join(iter(lambda: c.recv(4096), b""))
print(reply)                                   # b'hello\n'
srv.close()
```

`settimeout(5)` applies per operation, not in total; `settimeout(0)` means non-blocking (`BlockingIOError`). Closing with unread input can send RST instead of FIN, so the peer sees `ECONNRESET`. `create_server(..., reuse_port=True)` lets several processes accept on one port.

## 3. Framing: why `recv` returns partial data

TCP segmentation, Nagle and receive buffers split and merge your writes arbitrarily. Fix it with a length prefix or a delimiter.

```python
import socket
import struct
import threading
import time

HEADER = struct.Struct("!I")        # 4-byte unsigned length, network byte order (big-endian)
MAX_FRAME = 16 * 1024 * 1024        # reject absurd lengths before allocating

def recv_exactly(sock: socket.socket, n: int) -> bytes:
    buf = bytearray(n)
    view = memoryview(buf)
    while view:
        got = sock.recv_into(view)  # fills in place, no intermediate bytes objects
        if got == 0:
            raise ConnectionError(f"peer closed with {len(view)} of {n} bytes missing")
        view = view[got:]
    return bytes(buf)

def send_frame(sock: socket.socket, payload: bytes) -> None:
    sock.sendall(HEADER.pack(len(payload)) + payload)

def recv_frame(sock: socket.socket) -> bytes:
    (size,) = HEADER.unpack(recv_exactly(sock, HEADER.size))
    if size > MAX_FRAME:
        raise ValueError(f"frame too large: {size}")
    return recv_exactly(sock, size)

a, b = socket.socketpair()

def dribble() -> None:              # simulate a slow network: 3 bytes per write
    wire = b"".join(HEADER.pack(len(m)) + m for m in (b"first", b"second message"))
    for i in range(0, len(wire), 3):
        a.sendall(wire[i:i + 3])
        time.sleep(0.001)

t = threading.Thread(target=dribble)
t.start()
print(recv_frame(b), recv_frame(b))     # b'first' b'second message', despite 3-byte fragments
t.join()                                # a bare b.recv(1024) would return any slice, e.g. b'\x00\x00\x00\x05fi'
```

Never mix ad-hoc `recv` calls with a framed reader on one socket: stolen bytes misalign every later frame. `sock.recv(n, socket.MSG_WAITALL)` is a POSIX shortcut for `recv_exactly`, but can still return short on EOF or a signal, so check the length.

Newline-delimited (Redis inline, SMTP, JSON Lines) needs a buffer and a line-length limit:

```python
import socket

class LineReader:
    def __init__(self, sock: socket.socket, max_line: int = 64 * 1024) -> None:
        self._sock, self._max, self._buf = sock, max_line, bytearray()

    def readline(self) -> bytes | None:
        """Return one line without the terminator, or None on clean EOF."""
        while (i := self._buf.find(b"\n")) < 0:
            if len(self._buf) > self._max:
                raise ValueError("line too long")      # a peer can't exhaust your memory
            chunk = self._sock.recv(4096)
            if not chunk:
                if self._buf:
                    raise ConnectionError("EOF in the middle of a line")
                return None
            self._buf += chunk
        line = bytes(self._buf[:i])
        del self._buf[: i + 1]
        return line.removesuffix(b"\r")

a, b = socket.socketpair()
a.sendall(b"PING\r\nSET user:1 ada\nGE")
a.sendall(b"T user:1\n")
a.close()
reader = LineReader(b)
while (line := reader.readline()) is not None:
    print(line)                     # b'PING', b'SET user:1 ada', b'GET user:1'
```

Length prefix (Kafka, Postgres, gRPC) is binary-safe with O(1) boundaries. Delimiters (Redis inline, SMTP, JSON Lines) are readable and debuggable with `nc`. For blocking clients, `sock.makefile("rb").readline(limit)` is a fine shortcut; always pass `limit`.

## 4. DNS and addresses

```python
import socket

# getaddrinfo is the only resolver call you need: IPv4 + IPv6, service names, socket params
for family, type_, proto, _canon, sockaddr in socket.getaddrinfo(
    "localhost", 443, type=socket.SOCK_STREAM, flags=socket.AI_ADDRCONFIG,
):
    print(family.name, sockaddr)     # AF_INET6 ('::1', 443, 0, 0) / AF_INET ('127.0.0.1', 443)

def fmt(sockaddr: tuple) -> str:     # IPv6 sockaddr is a 4-tuple and needs brackets
    host, port = sockaddr[:2]
    return f"[{host}]:{port}" if ":" in host else f"{host}:{port}"

print(fmt(("::1", 443, 0, 0)), fmt(("127.0.0.1", 80)))   # [::1]:443 127.0.0.1:80

# all_errors=True (3.11+): see why *every* address failed, not just the last one
try:
    socket.create_connection(("localhost", 9), timeout=1, all_errors=True)
except* ConnectionRefusedError as eg:
    print("refused:", len(eg.exceptions), "addresses")
except* OSError as eg:
    print("other:", [type(e).__name__ for e in eg.exceptions])
```

- `getaddrinfo` blocks in the system resolver; asyncio runs it in a thread pool (`loop.getaddrinfo`).
- Happy Eyeballs (RFC 8305): try IPv6, start IPv4 250 ms later, keep the winner. Sync `create_connection` tries addresses one by one; asyncio races them with `open_connection(host, port, happy_eyeballs_delay=0.25)`.
- Long-lived pools keep stale IPs after DNS changes. Recycle connections (httpx `keepalive_expiry`) instead of caching resolutions yourself.

## 5. `selectors`: an event loop by hand

What asyncio does underneath: one thread, non-blocking sockets, `kqueue`/`epoll` readiness. A line-based KV server that handles partial writes and half-close (flush replies, then close):

```python
import selectors
import socket
import threading
from dataclasses import dataclass, field

@dataclass(slots=True)
class Conn:
    sock: socket.socket
    inbuf: bytearray = field(default_factory=bytearray)
    outbuf: bytearray = field(default_factory=bytearray)
    eof: bool = False

def execute(store: dict[str, str], line: str) -> str:
    match line.split(maxsplit=2):
        case ["SET", key, value]:
            store[key] = value
            return "OK"
        case ["GET", key]:
            return store.get(key, "(nil)")
        case _:
            return "ERR unknown command"

def register(sel: selectors.BaseSelector, sock: socket.socket) -> None:
    sock.setblocking(False)
    sel.register(sock, selectors.EVENT_READ, Conn(sock))

def run(sel: selectors.BaseSelector, stop: threading.Event) -> None:
    store: dict[str, str] = {}
    while not stop.is_set():
        for key, mask in sel.select(timeout=0.1):
            if key.data is None:                       # listening socket: registered with data=None
                register(sel, key.fileobj.accept()[0])
                continue
            c: Conn = key.data
            if mask & selectors.EVENT_READ:
                try:
                    chunk = c.sock.recv(65536)
                except ConnectionResetError:
                    chunk, c.outbuf = b"", bytearray()  # peer is gone: nothing left to flush
                if not chunk:
                    c.eof = True                       # half-closed: stop reading, keep writing
                c.inbuf += chunk
                while (i := c.inbuf.find(b"\n")) >= 0:
                    line = c.inbuf[:i].decode(errors="replace")
                    del c.inbuf[: i + 1]
                    c.outbuf += f"{execute(store, line)}\n".encode()
            if c.outbuf:
                try:
                    del c.outbuf[: c.sock.send(c.outbuf)]   # may send only part
                except BlockingIOError:
                    pass
            if c.eof and not c.outbuf:
                sel.unregister(c.sock)
                c.sock.close()
                continue
            events = (0 if c.eof else selectors.EVENT_READ) | (selectors.EVENT_WRITE if c.outbuf else 0)
            if events != key.events:
                sel.modify(c.sock, events, c)          # watch WRITE only while there's a backlog

sel, stop = selectors.DefaultSelector(), threading.Event()   # kqueue on macOS, epoll on Linux
# prod: listener = socket.create_server(("", 6380)); listener.setblocking(False)
#       sel.register(listener, selectors.EVENT_READ, data=None)
server_end, client = socket.socketpair()
register(sel, server_end)
loop = threading.Thread(target=run, args=(sel, stop))
loop.start()

client.sendall(b"SET lang python\nGET lang\nGET nope\nFLY\n")
client.shutdown(socket.SHUT_WR)
print(b"".join(iter(lambda: client.recv(4096), b"")).decode().splitlines())
# ['OK', 'python', '(nil)', 'ERR unknown command']
stop.set()
loop.join()
```

Never watch `EVENT_WRITE` permanently: a socket is almost always writable, so the loop spins at 100% CPU.

## 6. asyncio: streams vs protocols/transports

Streams (`open_connection`, `readexactly`, `write` + `drain`) suit clients and most servers. Protocols (callbacks: `data_received`, `pause_writing`) have no task per connection and suit proxies, custom parsers and very high connection counts. Streams servers and graceful shutdown are in "Python 3 Async and Concurrency". Below: a length-prefixed JSON KV server as a `Protocol`, plus a streams client.

```python
import asyncio
import json
import socket
import struct

HEADER = struct.Struct("!I")
MAX_FRAME = 1 << 20

class FramedKV(asyncio.Protocol):
    def __init__(self, store: dict[str, object]) -> None:
        self.store = store
        self.buf = bytearray()
        self.transport: asyncio.Transport | None = None

    def connection_made(self, transport: asyncio.BaseTransport) -> None:
        assert isinstance(transport, asyncio.Transport)
        self.transport = transport
        transport.set_write_buffer_limits(high=256 * 1024)  # pause_writing() fires above this

    def data_received(self, data: bytes) -> None:
        self.buf += data
        while len(self.buf) >= HEADER.size:
            (size,) = HEADER.unpack_from(self.buf)
            if size > MAX_FRAME:
                self.transport.abort()                      # hostile/broken peer: drop now (RST)
                return
            end = HEADER.size + size
            if len(self.buf) < end:
                break                                       # wait for the rest of the frame
            frame = bytes(self.buf[HEADER.size:end])
            del self.buf[:end]
            self.reply(self.handle(json.loads(frame)))

    def handle(self, req: object) -> dict[str, object]:
        match req:
            case {"op": "set", "key": str(key), "value": value}:
                self.store[key] = value
                return {"ok": True}
            case {"op": "get", "key": str(key)}:
                return {"ok": True, "value": self.store.get(key)}
            case _:
                return {"ok": False, "error": "bad request"}

    def reply(self, obj: dict[str, object]) -> None:
        payload = json.dumps(obj, separators=(",", ":")).encode()
        self.transport.write(HEADER.pack(len(payload)) + payload)   # never blocks; buffers

    # Backpressure: the client isn't reading replies -> stop reading its requests
    def pause_writing(self) -> None:
        self.transport.pause_reading()

    def resume_writing(self) -> None:
        self.transport.resume_reading()

class KVClient:
    def __init__(self, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
        self.reader, self.writer = reader, writer
        self._lock = asyncio.Lock()            # one request/response in flight per connection

    async def call(self, **req: object) -> dict[str, object]:
        payload = json.dumps(req).encode()
        async with self._lock:
            self.writer.write(HEADER.pack(len(payload)) + payload)
            await self.writer.drain()          # waits while the send buffer is above high-water
            (size,) = HEADER.unpack(await self.reader.readexactly(HEADER.size))
            return json.loads(await self.reader.readexactly(size))

    async def aclose(self) -> None:
        self.writer.close()
        await self.writer.wait_closed()

async def main() -> None:
    loop = asyncio.get_running_loop()
    store: dict[str, object] = {}
    server_end, client_end = socket.socketpair()
    # prod: server = await loop.create_server(lambda: FramedKV(store), "", 7000)
    #       async with server: await server.serve_forever()
    await loop.connect_accepted_socket(lambda: FramedKV(store), server_end)
    # prod: reader, writer = await asyncio.open_connection("kv.internal", 7000)
    client = KVClient(*await asyncio.open_connection(sock=client_end))

    print(await client.call(op="set", key="user:1", value={"name": "Ada"}))  # {'ok': True}
    results = await asyncio.gather(*(client.call(op="get", key="user:1") for _ in range(3)))
    print(results[0])                          # {'ok': True, 'value': {'name': 'Ada'}}
    print(await client.call(op="nope"))        # {'ok': False, 'error': 'bad request'}
    await client.aclose()

asyncio.run(main())
```

- Streams: `write()` only buffers. Without `await drain()` a fast producer grows memory without bound.
- `open_connection(limit=...)` caps `readline`/`readuntil` buffering (default 64 KiB, then `LimitOverrunError`).
- `transport.get_write_buffer_size()` is the number to log when chasing memory growth.

## 7. UDP: a StatsD client and collector

UDP fits metrics, discovery and game state: losing a packet is fine, blocking the app is not.

```python
import asyncio
import random
import socket
import time
from collections import Counter
from collections.abc import Iterator
from contextlib import contextmanager
from dataclasses import dataclass

@dataclass(slots=True)
class StatsD:
    sock: socket.socket
    prefix: str = ""

    @classmethod
    def udp(cls, host: str = "127.0.0.1", port: int = 8125, prefix: str = "") -> StatsD:
        family, type_, proto, _, addr = socket.getaddrinfo(host, port, type=socket.SOCK_DGRAM)[0]
        sock = socket.socket(family, type_, proto)
        sock.setblocking(False)                 # never stall the request path on metrics
        sock.connect(addr)                      # fixes destination; send() instead of sendto()
        return cls(sock, prefix)

    def _send(self, name: str, value: float, kind: str, rate: float = 1.0,
              tags: dict[str, str] | None = None) -> None:
        if rate < 1.0 and random.random() >= rate:
            return
        line = f"{self.prefix}{name}:{value:g}|{kind}"
        if rate < 1.0:
            line += f"|@{rate}"
        if tags:                                # DogStatsD-style tags
            line += "|#" + ",".join(f"{k}:{v}" for k, v in tags.items())
        try:
            self.sock.send(line.encode())       # keep datagrams < ~1400 B (no IP fragmentation)
        except OSError:                         # buffer full, ECONNREFUSED via ICMP: drop it
            pass

    def incr(self, name: str, n: int = 1, **kw) -> None:
        self._send(name, n, "c", **kw)

    @contextmanager
    def timer(self, name: str, **kw) -> Iterator[None]:
        t0 = time.perf_counter()
        try:
            yield
        finally:
            self._send(name, round((time.perf_counter() - t0) * 1000, 3), "ms", **kw)

class Collector(asyncio.DatagramProtocol):
    def __init__(self) -> None:
        self.counters: Counter[str] = Counter()
        self.timings: dict[str, list[float]] = {}

    def datagram_received(self, data: bytes, addr: object) -> None:
        for line in data.decode(errors="replace").splitlines():   # several metrics per datagram
            name, _, rest = line.partition(":")
            value, kind, *extra = rest.split("|")
            rate = next((float(e[1:]) for e in extra if e.startswith("@")), 1.0)
            if kind == "c":
                self.counters[name] += float(value) / rate        # scale sampled counters back up
            elif kind == "ms":
                self.timings.setdefault(name, []).append(float(value))

    def error_received(self, exc: Exception) -> None:   # ICMP errors land here, not in a raise
        print("udp error:", exc)

async def main() -> None:
    loop = asyncio.get_running_loop()
    rx, tx = socket.socketpair(socket.AF_UNIX, socket.SOCK_DGRAM)
    # prod: create_datagram_endpoint(Collector, local_addr=("0.0.0.0", 8125))
    transport, collector = await loop.create_datagram_endpoint(Collector, sock=rx)
    stats = StatsD(tx, prefix="api.")            # prod: StatsD.udp("statsd.internal", prefix="api.")
    for _ in range(5):
        stats.incr("requests", tags={"route": "/orders"})
    with stats.timer("db.query"):
        await asyncio.sleep(0.01)
    await asyncio.sleep(0.05)                    # let datagrams arrive
    print(collector.counters)                    # Counter({'api.requests': 5.0})
    print({k: len(v) for k, v in collector.timings.items()})   # {'api.db.query': 1}
    transport.close()

asyncio.run(main())
```

One `sendto` = one datagram = one `recvfrom`. No retransmit, ordering or flow control. Batch metrics into one datagram with `\n` to cut syscalls.

## 8. TLS with `ssl`

The verification rules (never `CERT_NONE`, never `verify=False`) are in "Python 3 Secure Coding". This section covers the mechanics.

Throwaway cert for local testing. It needs a SAN: modern clients ignore CN.

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 7 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
  -keyout localhost-key.pem -out localhost.pem
openssl x509 -in localhost.pem -noout -subject -ext subjectAltName -enddate
```

Client:

```python
import socket
import ssl
import time

ctx = ssl.create_default_context()        # CERT_REQUIRED + check_hostname + system CAs + TLS 1.2+
ctx.set_alpn_protocols(["h2", "http/1.1"])

def cert_days_left(host: str, port: int = 443, timeout: float = 5.0) -> int:
    with (
        socket.create_connection((host, port), timeout=timeout) as raw,
        ctx.wrap_socket(raw, server_hostname=host) as tls,   # SNI + hostname verification
    ):
        print(tls.version(), tls.cipher()[0], tls.selected_alpn_protocol())  # TLSv1.3 ... h2
        not_after = ssl.cert_time_to_seconds(tls.getpeercert()["notAfter"])
        return int((not_after - time.time()) // 86400)

# cert_days_left("example.com")   # cron it; alert below 14
```

For a private CA or self-signed peer use `ssl.create_default_context(cafile="ca.pem")`. If your Python build can't see the OS trust store (python.org macOS builds), call `truststore.inject_into_ssl()` or pass `cafile=certifi.where()`.

Server context, mTLS, ALPN and peer inspection, end to end (generates its own certs with the `openssl` CLI):

```python
import socket
import ssl
import subprocess
import tempfile
import threading
from pathlib import Path

def make_cert(d: Path, cn: str) -> tuple[Path, Path]:
    crt, key = d / f"{cn}.pem", d / f"{cn}-key.pem"
    subprocess.run(
        ["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256",
         "-nodes", "-days", "1", "-subj", f"/CN={cn}", "-addext", f"subjectAltName=DNS:{cn}",
         "-keyout", key, "-out", crt],
        check=True, capture_output=True,
    )
    return crt, key

with tempfile.TemporaryDirectory() as tmp:
    srv_crt, srv_key = make_cert(Path(tmp), "kv.internal")
    cli_crt, cli_key = make_cert(Path(tmp), "billing-service")

    server_ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server_ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    server_ctx.load_cert_chain(srv_crt, srv_key)       # leaf first, then intermediates, in one file
    server_ctx.verify_mode = ssl.CERT_REQUIRED          # mTLS: client must present a cert
    server_ctx.load_verify_locations(cli_crt)           # ...signed by this CA (here: self-signed)
    server_ctx.set_alpn_protocols(["kv/1", "http/1.1"])

    client_ctx = ssl.create_default_context(cafile=srv_crt)
    client_ctx.load_cert_chain(cli_crt, cli_key)        # client identity for mTLS
    client_ctx.set_alpn_protocols(["kv/1"])

    a, b = socket.socketpair()                          # same code works on a TCP socket

    def serve() -> None:
        with server_ctx.wrap_socket(b, server_side=True) as tls:
            peer = dict(x[0] for x in tls.getpeercert()["subject"])
            tls.sendall(f"hello {peer['commonName']} via {tls.selected_alpn_protocol()}".encode())

    t = threading.Thread(target=serve)
    t.start()
    with client_ctx.wrap_socket(a, server_hostname="kv.internal") as tls:
        print(tls.version(), tls.recv(100).decode())    # TLSv1.3 hello billing-service via kv/1
        print(tls.getpeercert()["subjectAltName"])      # (('DNS', 'kv.internal'),)
    t.join()
```

A wrong `server_hostname` raises `ssl.SSLCertVerificationError` with `verify_message` `"Hostname mismatch, certificate is not valid for 'db.internal'."`. asyncio takes the same contexts: `open_connection(host, port, ssl=client_ctx)` (SNI defaults to `host`), `start_server(handler, host, port, ssl=server_ctx)`, and `await writer.start_tls(ctx)` for STARTTLS-style upgrades.

| Need | API |
|---|---|
| Peer cert as dict / DER | `getpeercert()` / `getpeercert(binary_form=True)` (dict is `{}` unless verified) |
| Pin a cert | compare `hashlib.sha256(getpeercert(True)).hexdigest()` with a known value |
| Key log for Wireshark | `ctx.keylog_filename = "keys.log"` (debug only) |
| Rotate certs | build a new context for new connections; existing ones keep the old cert |

## 9. HTTP clients with httpx

Basics (one-off `httpx.get`, JSON) are in "Python 3 Scripting Guide" §13. For services: one long-lived client per upstream, explicit limits, per-phase timeouts.

```python
import logging

import httpx

log = logging.getLogger("http")

def log_request(request: httpx.Request) -> None:          # event hooks: observe, don't mutate
    log.debug("-> %s %s", request.method, request.url)

def log_response(response: httpx.Response) -> None:
    req = response.request                                 # body not read yet inside hooks
    level = logging.WARNING if response.is_error else logging.INFO
    log.log(level, "<- %s %s %d %s", req.method, req.url, response.status_code, response.http_version)

def make_client(base_url: str, token: str) -> httpx.Client:
    return httpx.Client(
        base_url=base_url,
        headers={"Authorization": f"Bearer {token}", "User-Agent": "orders-svc/2.3"},
        timeout=httpx.Timeout(connect=3.0, read=10.0, write=10.0, pool=2.0),
        limits=httpx.Limits(max_connections=50, max_keepalive_connections=10, keepalive_expiry=30),
        transport=httpx.HTTPTransport(http2=True, retries=2),  # retries= covers connect failures only
        event_hooks={"request": [log_request], "response": [log_response]},
    )
```

`read` is the maximum gap between chunks, not total time. `pool` is the wait for a free connection (`PoolTimeout`). There is no total deadline: with `AsyncClient` wrap the call in `asyncio.timeout()`; with the sync `Client` stream the response and check a `time.monotonic()` deadline between chunks.

### Retries: backoff, jitter, idempotency

```python
import email.utils
import random
import time

import httpx

IDEMPOTENT = frozenset({"GET", "HEAD", "OPTIONS", "PUT", "DELETE"})
RETRY_STATUS = frozenset({408, 425, 429, 500, 502, 503, 504})
NOT_SENT = (httpx.ConnectError, httpx.ConnectTimeout, httpx.PoolTimeout)   # server never saw it

def backoff(attempt: int, base: float = 0.25, cap: float = 10.0) -> float:
    return random.uniform(0, min(cap, base * 2**attempt))   # "full jitter": no thundering herd

def retry_after(resp: httpx.Response) -> float | None:
    value = resp.headers.get("Retry-After")
    if value is None:
        return None
    if value.isdigit():
        return float(value)
    try:                                                     # HTTP-date form
        return max(0.0, email.utils.parsedate_to_datetime(value).timestamp() - time.time())
    except (TypeError, ValueError):
        return None

def request(client: httpx.Client, method: str, url: str, *, attempts: int = 4,
            idempotency_key: str | None = None, **kw) -> httpx.Response:
    headers = dict(kw.pop("headers", {}))
    if idempotency_key:                                      # server dedupes retried POSTs
        headers["Idempotency-Key"] = idempotency_key
    safe = method.upper() in IDEMPOTENT or idempotency_key is not None
    for attempt in range(attempts):
        last = attempt == attempts - 1
        try:
            resp = client.request(method, url, headers=headers, **kw)
        except NOT_SENT:
            if last:
                raise
        except (httpx.ReadTimeout, httpx.RemoteProtocolError, httpx.ReadError):
            if last or not safe:                             # POST may have been applied: don't replay
                raise
        else:
            if resp.status_code not in RETRY_STATUS or last or not safe:
                return resp
            delay = retry_after(resp)
            resp.close()
            time.sleep(min(delay, 30.0) if delay is not None else backoff(attempt))
            continue
        time.sleep(backoff(attempt))
    raise AssertionError("unreachable")

# request(client, "POST", "/payments", json=order, idempotency_key=str(uuid.uuid4()))
```

Test it with scripted failures in `httpx.MockTransport` (pattern in "Python 3 Testing Guide" §6):

```python
import httpx  # continuation: request() from the previous block

script = iter([httpx.Response(503), httpx.Response(429, headers={"Retry-After": "0"}),
               httpx.Response(200, json={"ok": True})])
transport = httpx.MockTransport(lambda req: next(script))
with httpx.Client(transport=transport, base_url="https://api.test") as client:
    print(request(client, "GET", "/orders/1").json())          # {'ok': True} after 2 retries
    script = iter([httpx.Response(503), httpx.Response(200)])
    print(request(client, "POST", "/payments").status_code)    # 503: POST without key isn't retried
```

### Streaming download with resume

```python
from pathlib import Path

import httpx

def download(client: httpx.Client, url: str, dest: Path, chunk: int = 1 << 16) -> Path:
    part = dest.with_name(dest.name + ".part")
    offset = part.stat().st_size if part.exists() else 0
    headers = {"Range": f"bytes={offset}-"} if offset else {}
    with client.stream("GET", url, headers=headers, timeout=httpx.Timeout(10.0, read=60.0)) as resp:
        if resp.status_code == 416:                  # Range beyond end: .part is already complete
            return part.replace(dest)
        resp.raise_for_status()
        if resp.status_code != 206:                  # server ignored Range: restart from zero
            offset = 0
        with part.open("ab" if offset else "wb") as f:
            for data in resp.iter_bytes(chunk):      # constant memory, any file size
                f.write(data)
    return part.replace(dest)                        # atomic rename on the same filesystem
```

If the file can change, send `If-Range: <etag>` with the resumed request so the server returns a full 200 instead of mixing versions.

### HTTP/2, proxies, async

```python
import httpx

# pip install 'httpx[http2]': concurrent AsyncClient requests share ONE connection per host;
# r.http_version == "HTTP/2" when the server negotiated h2 via ALPN, else falls back to HTTP/1.1
async_client = httpx.AsyncClient(http2=True, timeout=10.0)

proxied = httpx.Client(proxy="http://proxy.corp:3128")              # httpx >= 0.26; proxies= is gone
split = httpx.Client(mounts={
    "https://internal.corp": httpx.HTTPTransport(),                   # direct
    "all://": httpx.HTTPTransport(proxy="socks5://127.0.0.1:1080"),   # needs 'httpx[socks]'
})
# trust_env=True (default) honors HTTP_PROXY / HTTPS_PROXY / NO_PROXY / SSL_CERT_FILE
```

## 10. Standard library HTTP: `urllib.request` and `http.server`

No-dependency fallback for scripts and bootstrap code:

```python
import json
import ssl
import urllib.error
import urllib.request

CTX = ssl.create_default_context()

def call_json(url: str, payload: object | None = None, *, method: str | None = None,
              headers: dict[str, str] | None = None, timeout: float = 10.0) -> object:
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Accept": "application/json", "Content-Type": "application/json",
        "User-Agent": "deploy-hook/1.0", **(headers or {}),
    })
    try:
        with urllib.request.urlopen(req, timeout=timeout, context=CTX) as resp:
            return json.load(resp)
    except urllib.error.HTTPError as e:              # 4xx/5xx; also a file-like response
        raise RuntimeError(f"{e.code} {e.reason}: {e.read(500)!r}") from e
    except urllib.error.URLError as e:               # DNS, refused, TLS, timeout
        raise ConnectionError(f"{url}: {e.reason}") from e

try:
    call_json("https://localhost:1/health", timeout=1)
except ConnectionError as e:
    print(e)                                         # https://localhost:1/health: [Errno 61] Connection refused (111 on Linux)
```

Compared with httpx: no connection reuse (new TCP+TLS per call), no HTTP/2 or async, one timeout value, and 4xx/5xx raise `HTTPError`. Fine for stdlib-only scripts and installers.

`http.server` for quick local work (options from 3.15's `--help`):

```bash
python3 -m http.server 8000 --bind 127.0.0.1 --directory dist/     # default binds ALL interfaces
python3 -m http.server 8443 --bind 127.0.0.1 --tls-cert localhost.pem --tls-key localhost-key.pem
python3 -m http.server --bind 127.0.0.1 -H Cache-Control no-store  # extra response header
```

Not for production: no request size limits, minimal parser hardening, directory listings, unbounded threads, no graceful shutdown. Use it as a fake upstream in tests (§18).

## 11. WebSockets with `websockets`

FastAPI's WebSocket endpoint is in "Python 3 Web APIs with FastAPI". Below: a standalone chat server and a resilient client, using the `websockets` asyncio API (v13+).

```python
import asyncio
import json

from websockets.asyncio.server import ServerConnection, broadcast, serve

ROOMS: dict[str, set[ServerConnection]] = {}

async def chat(ws: ServerConnection) -> None:
    room = ws.request.path.removeprefix("/rooms/") or "lobby"
    members = ROOMS.setdefault(room, set())
    members.add(ws)
    try:
        async for raw in ws:                           # ends when the client closes
            msg = json.loads(raw)
            broadcast(members, json.dumps({"room": room, "from": msg["user"], "text": msg["text"]}))
    finally:
        members.discard(ws)

async def main() -> None:
    async with serve(chat, "127.0.0.1", 8765,
                     ping_interval=20, ping_timeout=20,  # detect dead peers (half-open TCP)
                     max_size=64 * 1024) as server:      # cap message size
        await server.serve_forever()

# asyncio.run(main())
```

`broadcast` doesn't wait for slow clients: it skips connections whose write buffer is full, so one slow reader can't stall the room.

Client reconnect loop: jittered exponential backoff, reset after a healthy connect, re-subscribe each time, give up on permanent errors:

```python
import asyncio
import json
import random
from collections.abc import Awaitable, Callable

from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed, InvalidStatus

async def consume(uri: str, handle: Callable[[dict], Awaitable[None]], token: str) -> None:
    attempt = 0
    while True:
        try:
            async with connect(uri, additional_headers={"Authorization": f"Bearer {token}"},
                               open_timeout=10, ping_interval=20, ping_timeout=20) as ws:
                attempt = 0                                  # healthy again: reset backoff
                await ws.send(json.dumps({"op": "subscribe", "channels": ["orders"]}))
                async for raw in ws:
                    await handle(json.loads(raw))
        except InvalidStatus as e:
            if e.response.status_code in (401, 403, 404):    # retrying won't help
                raise
        except (OSError, TimeoutError, ConnectionClosed):
            pass                                             # network blip, server restart, ping timeout
        delay = random.uniform(0, min(30.0, 0.5 * 2**attempt))
        attempt += 1
        await asyncio.sleep(delay)
```

`async for ws in connect(uri): ...` reconnects with backoff automatically. The explicit loop makes the policy visible, and the same pattern applies to SSE and raw TCP.

## 12. Server-Sent Events client

SSE is plain HTTP: `text/event-stream`, `field: value` lines, and a blank line ends each event. The server side is in "Python 3 Web APIs with FastAPI". A spec-compliant parser:

```python
from collections.abc import Iterable, Iterator
from dataclasses import dataclass

@dataclass(slots=True, frozen=True)
class Event:
    data: str
    event: str = "message"
    id: str | None = None

class SSEParser:
    def __init__(self) -> None:
        self.last_id: str | None = None    # send back as Last-Event-ID on reconnect
        self.retry_ms: int | None = None   # server-suggested reconnect delay
        self._data: list[str] = []
        self._event = ""

    def feed(self, line: str) -> Event | None:
        if not line:                                       # blank line: dispatch
            data, event, self._data, self._event = self._data, self._event, [], ""
            return Event("\n".join(data), event or "message", self.last_id) if data else None
        if line.startswith(":"):                           # comment / heartbeat
            return None
        name, _, value = line.partition(":")
        value = value.removeprefix(" ")
        match name:
            case "data":
                self._data.append(value)
            case "event":
                self._event = value
            case "id" if "\0" not in value:
                self.last_id = value
            case "retry" if value.isdigit():
                self.retry_ms = int(value)
        return None

    def parse(self, lines: Iterable[str]) -> Iterator[Event]:
        for line in lines:
            if (ev := self.feed(line)) is not None:
                yield ev

stream = [": keepalive", "retry: 5000", "", "id: 41", "event: order.created",
          'data: {"id": 41,', 'data:  "total": 99.5}', "", "id: 42", "data: plain", ""]
p = SSEParser()
for ev in p.parse(stream):
    print(ev)     # Event(data='{"id": 41,\n "total": 99.5}', event='order.created', id='41') ...
print(p.last_id, p.retry_ms)   # 42 5000
```

Consuming with httpx and resuming from the last seen ID:

```python
import time
from collections.abc import Iterator

import httpx

def follow(client: httpx.Client, url: str) -> Iterator[Event]:   # SSEParser/Event from above
    parser = SSEParser()
    while True:
        headers = {"Accept": "text/event-stream", "Cache-Control": "no-cache"}
        if parser.last_id is not None:
            headers["Last-Event-ID"] = parser.last_id
        try:
            # read timeout > server heartbeat interval, so silence means a dead connection
            with client.stream("GET", url, headers=headers, timeout=httpx.Timeout(10.0, read=45.0)) as r:
                r.raise_for_status()
                yield from parser.parse(r.iter_lines())
        except httpx.TransportError:                       # drop/timeout: reconnect; 4xx/5xx propagate
            pass
        time.sleep((parser.retry_ms or 3000) / 1000)
```

## 13. gRPC pointer

gRPC fits internal service-to-service RPC with a schema, streaming and deadlines. Public APIs and browsers get HTTP/JSON.

```protobuf
// kv.proto -> python -m grpc_tools.protoc -I. --python_out=. --pyi_out=. --grpc_python_out=. kv.proto
syntax = "proto3";
package kv.v1;
service KV { rpc Get(GetRequest) returns (GetReply); }
message GetRequest { string key = 1; }
message GetReply   { string value = 1; bool found = 2; }
```

```python
import grpc                     # pip install grpcio grpcio-tools
import kv_pb2
import kv_pb2_grpc

channel = grpc.aio.insecure_channel("kv.internal:50051")   # one per target, reused; secure_channel in prod
stub = kv_pb2_grpc.KVStub(channel)                         # calls multiplex over one HTTP/2 connection

async def get(key: str) -> str | None:
    try:
        reply = await stub.Get(kv_pb2.GetRequest(key=key), timeout=2.0)   # always set a deadline
    except grpc.aio.AioRpcError as e:
        if e.code() in (grpc.StatusCode.UNAVAILABLE, grpc.StatusCode.DEADLINE_EXCEEDED):
            raise ConnectionError(e.details()) from e      # retryable
        raise
    return reply.value if reply.found else None
```

## 14. Serialization on the wire

| Format | Schema | Size | Human-readable | Notes |
|---|---|---|---|---|
| JSON | none / JSON Schema | large | yes | universal; no bytes; ints > 2^53 unsafe in JS |
| MessagePack | none | ~50-70% of JSON | no | JSON-shaped data plus bytes; fast |
| Protobuf | `.proto`, required | smallest | no | evolves via field numbers; gRPC |
| CBOR | none | like msgpack | no | IETF standard (COSE, WebAuthn) |
| `struct` | your spec | minimal | no | fixed binary headers, devices, game netcode |

A binary header with `struct`: fixed layout, explicit endianness, versioned, checksummed.

```python
import struct
import time
import zlib
from dataclasses import dataclass

# ! = network byte order (big-endian), no padding.
# magic(2s) version(B) type(B) flags(H) seq(I) timestamp_ms(Q) length(I) crc32(I) = 26 bytes
HDR = struct.Struct("!2sBBHIQII")
MAGIC, VERSION = b"TL", 1

@dataclass(slots=True, frozen=True)
class Packet:
    type: int
    seq: int
    payload: bytes
    flags: int = 0
    ts_ms: int = 0

    def encode(self) -> bytes:
        ts = self.ts_ms or time.time_ns() // 1_000_000
        return HDR.pack(MAGIC, VERSION, self.type, self.flags, self.seq, ts,
                        len(self.payload), zlib.crc32(self.payload)) + self.payload

    @classmethod
    def decode(cls, buf: bytes) -> Packet:
        magic, ver, type_, flags, seq, ts, length, crc = HDR.unpack_from(buf)
        if magic != MAGIC or ver != VERSION:
            raise ValueError(f"bad magic/version: {magic!r} v{ver}")
        payload = buf[HDR.size:HDR.size + length]
        if len(payload) != length or zlib.crc32(payload) != crc:
            raise ValueError("truncated or corrupt payload")
        return cls(type_, seq, payload, flags, ts)

wire = Packet(type=3, seq=1001, payload=b'{"temp":21.5}').encode()
print(HDR.size, wire[:8].hex(" "))         # 26 54 4c 01 03 00 00 00 00
print(Packet.decode(wire))

print(struct.pack(">I", 1).hex(), struct.pack("<I", 1).hex())   # 00000001 01000000
print(struct.calcsize("@BI"), struct.calcsize("=BI"))           # 8 5  (@ = native padding!)
print((1001).to_bytes(4, "big"), int.from_bytes(b"\x00\x00\x03\xe9", "big"))
```

Never use native mode (`@`, the default with no prefix) for wire formats: padding and byte order depend on the machine.

## 15. `ipaddress`

```python
import ipaddress as ip

net = ip.ip_network("10.20.0.0/22")
print(net.num_addresses, net.netmask, net.broadcast_address)   # 1024 255.255.252.0 10.20.3.255
print(ip.ip_address("10.20.3.7") in net)                       # True
print([str(s) for s in net.subnets(new_prefix=24)])            # four /24s
print(list(ip.ip_network("192.168.1.0/30").hosts()))           # .1 and .2: no network/broadcast
print(net.supernet(new_prefix=16))                             # 10.20.0.0/16
iface = ip.ip_interface("192.168.1.37/24")                     # host address + its network
print(iface.ip, iface.network)                                 # 192.168.1.37 192.168.1.0/24

# Merge overlapping/adjacent ranges (firewall rules, allowlists)
print(list(ip.collapse_addresses(map(ip.ip_network, ["10.0.0.0/25", "10.0.0.128/25", "10.0.1.0/24"]))))
# [IPv4Network('10.0.0.0/23')]

ALLOWED = [ip.ip_network(n) for n in ("10.0.0.0/8", "2001:db8::/32")]

def normalize(remote: str) -> ip.IPv4Address | ip.IPv6Address:
    addr = ip.ip_address(remote)
    if addr.version == 6 and addr.ipv4_mapped:     # ::ffff:10.0.0.1 sneaks past IPv4-only checks
        return addr.ipv4_mapped
    return addr

def client_allowed(remote: str) -> bool:
    addr = normalize(remote)
    return any(addr in n for n in ALLOWED)         # mixed versions -> False, no error

print(client_allowed("10.9.8.7"), client_allowed("::ffff:10.9.8.7"), client_allowed("8.8.8.8"))
# True True False
print([normalize(a).is_global for a in ("8.8.8.8", "169.254.169.254", "::ffff:127.0.0.1")])
# [True, False, False]   also: is_private, is_loopback, is_link_local, is_multicast
```

SSRF defenses built on this (resolve, then check every address) are in "Python 3 Secure Coding".

## 16. Diagnostics from Python

TCP-level probes need no root. ICMP ping and traceroute need raw sockets (root), so use the system tools for those.

```python
import errno
import socket
import statistics
import time
from dataclasses import dataclass

@dataclass(slots=True, frozen=True)
class Probe:
    target: str
    status: str            # open | refused | timeout | dns | error
    ms: float | None = None
    detail: str = ""

def probe(host: str, port: int, timeout: float = 2.0) -> Probe:
    target = f"{host}:{port}"
    t0 = time.perf_counter()
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return Probe(target, "open", (time.perf_counter() - t0) * 1000)
    except socket.gaierror as e:
        return Probe(target, "dns", detail=str(e))
    except ConnectionRefusedError:
        return Probe(target, "refused", (time.perf_counter() - t0) * 1000)  # host up, port closed
    except TimeoutError:
        return Probe(target, "timeout", detail="filtered or host down")
    except OSError as e:
        return Probe(target, "error", detail=errno.errorcode.get(e.errno or 0, str(e)))

def connect_latency(host: str, port: int, n: int = 10) -> dict[str, float] | None:
    samples = [p.ms for _ in range(n) if (p := probe(host, port)).status == "open" and p.ms]
    if len(samples) < 2:
        return None
    q = statistics.quantiles(samples, n=20)
    return {"min": min(samples), "p50": statistics.median(samples), "p95": q[18], "max": max(samples)}

print(probe("localhost", 1))              # Probe(target='localhost:1', status='refused', ms=0.2, ...)
print(probe("no-such-host.invalid", 80))  # status='dns' (.invalid never resolves, RFC 2606)
print(connect_latency("localhost", 1))    # None: nothing listening
```

Concurrent probing of many host:port pairs with asyncio is in "Python 3 Async and Concurrency".

## 17. Failure modes and socket options

| Symptom | Cause | Fix |
|---|---|---|
| Hangs forever | no timeout on connect/recv | `timeout=` everywhere; overall deadline with `asyncio.timeout()` |
| `ConnectionResetError` (ECONNRESET) | peer crashed, closed with unread data, LB killed an idle conn | retry idempotent ops on a fresh connection; pool `keepalive_expiry` < LB idle timeout |
| `BrokenPipeError` (EPIPE) | writing after the peer closed | treat like reset (Python ignores SIGPIPE, so you get the exception) |
| `ConnectionRefusedError` | nothing listening; host answered with RST | service down or wrong port; backoff + retry |
| Connect `TimeoutError` | SYN dropped by firewall/security group, host down | check routes and rules; different problem from "refused" |
| Half-open connection | peer vanished (power loss, NAT drop); your side sees nothing | app heartbeats, read timeouts, `SO_KEEPALIVE` |
| +40 ms per small request | Nagle + delayed ACK on write-write-read | `TCP_NODELAY`, or one `sendall` for header + body |
| `Address already in use` on restart | old socket in TIME_WAIT | `SO_REUSEADDR` (default in `create_server`) |
| Thousands of TIME_WAIT sockets | new connection per request | pool connections (httpx `Client`) |
| `EMFILE: Too many open files` | leaked sockets, unbounded concurrency | `with` blocks, `Limits(max_connections=...)`, `ulimit -n` |
| Garbled or merged messages | no framing | §3 |
| UDP data vanishes | loss, full receive buffer, fragmentation | expect loss; small datagrams; raise `SO_RCVBUF` |

```python
import socket
import sys

def tune(sock: socket.socket, *, idle: int = 60, interval: int = 10, count: int = 5) -> None:
    sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)        # send small writes immediately
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE, 1)        # kernel probes idle connections
    # The default idle time before the first probe is 2 hours. Option names differ per OS:
    idle_opt = getattr(socket, "TCP_KEEPIDLE", None) or getattr(socket, "TCP_KEEPALIVE", None)  # Linux / macOS
    if idle_opt is not None:
        sock.setsockopt(socket.IPPROTO_TCP, idle_opt, idle)
    sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPINTVL, interval)
    sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_KEEPCNT, count)    # dead after idle + interval*count
    if sys.platform == "linux":                                       # fail writes unacked > 30 s
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_USER_TIMEOUT, 30_000)

with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
    tune(s)
    print(s.getsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY) != 0,
          s.getsockopt(socket.SOL_SOCKET, socket.SO_KEEPALIVE) != 0)  # True True
```

asyncio sets `TCP_NODELAY` on TCP transports by default; apply keepalive through `writer.get_extra_info("socket")`.

## 18. Testing network code

- `socket.socketpair()` for framing, parsers and TLS handshakes; `connect_accepted_socket` / `open_connection(sock=...)` for asyncio protocols (§6). No ports, no flakiness.
- Real servers in fixtures bind `("127.0.0.1", 0)`; never hardcode ports in CI.
- `httpx.MockTransport` for HTTP clients and retry logic (§9). Design for injection: `Service(http: httpx.Client)`, `StatsD(sock)`.

```python
# test_net.py
import json
import socket
import threading
from collections.abc import Iterator
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from myapp.framing import recv_frame, send_frame      # §3 helpers
from myapp.http import call_json                      # §10 helper

Routes = dict[str, tuple[int, object]]

@pytest.fixture
def pair() -> Iterator[tuple[socket.socket, socket.socket]]:
    a, b = socket.socketpair()
    a.settimeout(2)                                   # a broken test fails fast instead of hanging
    b.settimeout(2)
    yield a, b
    a.close()
    b.close()

def test_frame_roundtrip(pair):
    a, b = pair
    send_frame(a, b"x" * 100_000)
    assert recv_frame(b) == b"x" * 100_000

def test_truncated_frame_raises(pair):
    a, b = pair
    a.sendall(b"\x00\x00\x00\x10abc")                  # promises 16 bytes, sends 3
    a.close()
    with pytest.raises(ConnectionError):
        recv_frame(b)

@pytest.fixture
def fake_api() -> Iterator[tuple[str, Routes]]:
    routes: Routes = {}

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            status, body = routes.get(self.path, (404, {"error": "not found"}))
            raw = json.dumps(body).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def log_message(self, *args) -> None:          # keep test output clean
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)   # port 0: no collisions in parallel CI
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{server.server_port}", routes
    server.shutdown()
    server.server_close()

def test_call_json(fake_api):
    base, routes = fake_api
    routes["/health"] = (200, {"status": "ok"})
    assert call_json(f"{base}/health") == {"status": "ok"}
    with pytest.raises(RuntimeError, match="404"):
        call_json(f"{base}/missing")
```

Also cover the unhappy paths: peer closes mid-frame, slow peer (dribble bytes as in §3), oversized frame, a server that never answers (assert your timeout fires), TLS hostname mismatch.

## 19. Cheat sheet

```text
SOCKETS
  create_connection((host, port), timeout=5)       client; tries every resolved address
  create_server(("", port), family=AF_INET6, dualstack_ipv6=True)
  sendall(), never bare send() on blocking sockets
  recv() -> 1..n bytes, b"" = EOF; loop with recv_into
  shutdown(SHUT_WR) = half-close | port 0 + getsockname()[1] | socketpair() for tests

FRAMING
  struct.Struct("!I") length prefix + MAX_FRAME | readline(limit) for delimiters
  "!" (network order) on the wire, never "@"/native

ASYNCIO
  streams: write() + await drain(); readexactly / readuntil; limit= caps buffering
  Protocol: buffer in data_received; pause_writing -> transport.pause_reading()
  create_datagram_endpoint(Proto, local_addr=...) | happy_eyeballs_delay=0.25
  connect_accepted_socket(factory, sock) | open_connection(sock=...)

TLS
  create_default_context(cafile=...) + wrap_socket(raw, server_hostname=host)
  server: SSLContext(PROTOCOL_TLS_SERVER).load_cert_chain(cert, key)
  mTLS: server verify_mode=CERT_REQUIRED + load_verify_locations; client load_cert_chain
  set_alpn_protocols / selected_alpn_protocol | getpeercert() | cert_time_to_seconds()

HTTP (httpx)
  one Client per upstream; Timeout(connect, read, write, pool); Limits(...)
  retry connect errors always; read errors/5xx/429 only if idempotent or Idempotency-Key
  backoff = uniform(0, min(cap, base * 2**attempt)); honor Retry-After
  stream() + iter_bytes(); Range -> 206 resume | http2=True needs httpx[http2]
  proxy="http://..."; mounts={...}; MockTransport in tests

WEBSOCKETS / SSE
  ping_interval/ping_timeout, max_size, broadcast()
  reconnect: jittered backoff, reset on success, re-subscribe, stop on 401/403
  SSE: blank line dispatches; send Last-Event-ID; honor retry:

FAILURE MODES
  timeouts everywhere | ECONNRESET -> fresh connection + idempotent retry
  half-open -> heartbeats, SO_KEEPALIVE + TCP_KEEPIDLE (macOS: TCP_KEEPALIVE)
  +40 ms stalls -> TCP_NODELAY | TIME_WAIT pile-up -> pooling | UDP < ~1400 B

IPADDRESS
  ip_network(); addr in net; hosts(); subnets(new_prefix=); collapse_addresses()
  unwrap ipv4_mapped before is_private / allowlist checks
```
