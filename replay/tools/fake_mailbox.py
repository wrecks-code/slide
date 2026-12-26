"""A stand-in for the public mailbox (a Piping Server) for tests, over https with a certificate of its own. What is posted to a place waits until
somebody asks for that place, and goes to them. answer can take over and say something else to those who ask."""
import datetime
import ipaddress
import ssl
import threading
from contextlib import suppress
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


def certificate(file):
    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    key, name, now = ec.generate_private_key(ec.SECP256R1()), x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, "localhost")]), datetime.datetime.now(datetime.UTC)
    made = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(now - datetime.timedelta(days=1)).not_valid_after(now + datetime.timedelta(days=2))
            .add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost"), x509.IPAddress(ipaddress.ip_address("127.0.0.1"))]), False)
            .add_extension(x509.BasicConstraints(True, None), True).sign(key, hashes.SHA256()))
    Path(file).write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()) + made.public_bytes(serialization.Encoding.PEM))
    return str(file)


def https(server, cert):
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert)
    server.socket = context.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


class Mailbox:
    def __init__(self, cert, port=0):
        self.texts, self.readers, self.seen, self.answer = {}, {}, [], None
        box = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = "HTTP/1.1"

            def log_message(self, *args):
                pass

            def handle(self):
                # Those who ask hang up whenever they like.
                with suppress(OSError):
                    super().handle()

            def begin(self, status=200, **more):
                self.send_response(status)
                for name, value in {"Content-Type": "text/plain", "Access-Control-Allow-Origin": "*", "Connection": "close", **more}.items():
                    self.send_header(name.replace("_", "-"), value)
                self.end_headers()

            def gone(self):
                """Whether the other end hung up. It has nothing more to say, so anything to read is the end."""
                self.connection.settimeout(0.02)
                try:
                    return not self.connection.recv(1)
                except TimeoutError:
                    return False
                except OSError:
                    return True
                finally:
                    self.connection.settimeout(20)

            def do_POST(self):
                text = self.rfile.read(int(self.headers["Content-Length"]))
                box.seen.append((self.path, dict(self.headers), text))
                if self.path in box.texts:
                    return self.begin(400)
                box.texts[self.path] = text
                self.begin()
                self.wfile.write(b"[INFO] Waiting for 1 receiver(s)...\n")
                self.wfile.flush()
                while self.path in box.texts and not self.gone():
                    pass
                if box.texts.pop(self.path, None) is None:
                    self.wfile.write(b"[INFO] Sent successfully!\n")

            def do_GET(self):
                box.seen.append((self.path, dict(self.headers), b""))
                if box.answer:
                    return box.answer(self)
                if self.path in box.readers:
                    return self.begin(400)
                box.readers[self.path] = True
                try:
                    while self.path not in box.texts:
                        if self.gone():
                            return
                    text = box.texts.pop(self.path)
                    self.begin(Content_Length=str(len(text)))
                    self.wfile.write(text)
                finally:
                    del box.readers[self.path]

        self.server = https(ThreadingHTTPServer(("127.0.0.1", port), Handler), cert)
        self.host = f"localhost:{self.server.server_port}"
