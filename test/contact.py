import json
import re
import subprocess
import sys
from html import unescape
from pathlib import Path
from tempfile import TemporaryDirectory


def check(generator, assets):
    with TemporaryDirectory(prefix="portfolio-contact-") as scratch:
        root = Path(scratch)
        (root / "posts").mkdir()
        site = root / "site"
        subprocess.run([generator, root, site], cwd=root, check=True)

        contact = site / "contact"
        page = (contact / "index.html").read_text(encoding="utf-8")
        assert 'href="/contact/"' in (site / "index.html").read_text(encoding="utf-8")
        registered = unescape(re.search(r'data-games="([^"]*)"', page).group(1)).split("/")
        expected = {p.parent.name for p in (assets / "games").glob("*/index.js")}
        assert set(registered) == expected and {"archery", "parallel-parking"} <= expected

        for source in assets.rglob("*"):
            relative = source.relative_to(assets)
            if source.is_file() and all(not part.startswith(".") for part in relative.parts):
                assert (contact / relative).read_bytes() == source.read_bytes(), relative
        address = json.loads((contact / "address.json").read_text(encoding="utf-8"))
        assert f"{address['local']}@{address['domain']}" not in page


if __name__ == "__main__":
    check(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
