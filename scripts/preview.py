import shutil
import subprocess
import sys
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Lock, Thread


PROJECT = Path(__file__).resolve().parents[1]
WRITING = PROJECT.parent / "writing"


def input_state():
    writing_dirs = (WRITING / "posts", WRITING / "manuscripts")
    sources = [PROJECT / "dune-project", PROJECT / "scripts/embed_contact.ml"]
    for directory in writing_dirs:
        sources.extend(directory.glob("*.md"))
    sources.extend(path for path in (PROJECT / "contact").rglob("*") if path.is_file())
    sources.extend(
        path for path in (PROJECT / "bin").rglob("*")
        if path.name == "dune" or path.suffix in {".ml", ".mli", ".css", ".js"}
    )
    stamps = {}
    for path in sources:
        try:
            stat = path.stat()
        except (FileNotFoundError, PermissionError):
            continue  # Editors can replace a file between listing and stat.
        stamps[path] = (stat.st_mtime_ns, stat.st_size, stat.st_ino)
    return tuple(directory.is_dir() for directory in writing_dirs), stamps


class PreviewHandler(SimpleHTTPRequestHandler):
    def serve_page(self, send):
        # Keep this generation on disk until the response file is closed.
        with self.server.site_lock:
            if self.server.site is None:
                self.send_error(503, "Waiting for a successful site build")
                return
            self.directory = str(self.server.site)
            send()

    def do_GET(self):
        self.serve_page(super().do_GET)

    def do_HEAD(self):
        self.serve_page(super().do_HEAD)

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


class PreviewServer(ThreadingHTTPServer):
    # On Windows, SO_REUSEADDR lets two live previews share the same port.
    allow_reuse_address = sys.platform != "win32"
    allow_reuse_port = False

    def __init__(self, port):
        super().__init__(("127.0.0.1", port), PreviewHandler)
        self.site = None
        self.site_lock = Lock()


def watch(server, scratch):
    # The generator requires a fresh output path. Alternate two directories so
    # deleted pages disappear and a failed build cannot affect the served site.
    staging, spare = scratch / "a", scratch / "b"
    observed = attempted = None
    while True:
        state = input_state()
        # Wait for a stable save, and retry a failed build on the next change.
        if state == observed and state != attempted:
            attempted = state
            if staging.exists():
                shutil.rmtree(staging)
            result = subprocess.run(
                ["dune", "exec", "./bin/build_site.exe", "--", str(WRITING), str(staging)],
                cwd=PROJECT,
            )
            if result.returncode == 0:
                with server.site_lock:
                    server.site = staging
                staging, spare = spare, staging
                print("Preview rebuilt.", flush=True)
            else:
                print("Build failed. Watching for the next edit.", file=sys.stderr, flush=True)
        observed = state
        time.sleep(0.3)


def main(port):
    with TemporaryDirectory(prefix="iso2t-") as scratch:
        with PreviewServer(port) as server:
            Thread(target=server.serve_forever, daemon=True).start()
            print(f"Watching posts, manuscripts, and templates at http://127.0.0.1:{port}/ (Ctrl+C to stop)", flush=True)
            try:
                watch(server, Path(scratch))
            except KeyboardInterrupt:
                pass
            finally:
                server.shutdown()
                with server.site_lock:
                    server.site = None


if __name__ == "__main__":
    main(int(sys.argv[1]))
