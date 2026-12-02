import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.etree import ElementTree


ORIGIN = "https://www.iso2t.com"
NS = "{http://www.sitemaps.org/schemas/sitemap/0.9}"


def check_build(generator, content, site, writing_paths):
    subprocess.run([generator, content, site], check=True)
    sitemap = ElementTree.parse(site / "sitemap.xml").getroot()
    assert sitemap.tag == NS + "urlset"
    urls = [entry.findtext(NS + "loc") for entry in sitemap.findall(NS + "url")]
    paths = ["/", "/contact/", *writing_paths]
    assert sorted(urls) == sorted(ORIGIN + path for path in paths), urls

    for path in paths:
        page = (site / path.strip("/") / "index.html").read_text(encoding="utf-8")
        assert f'<link rel="canonical" href="{ORIGIN}{path}">' in page
    robots = (site / "robots.txt").read_text(encoding="utf-8").splitlines()
    assert f"Sitemap: {ORIGIN}/sitemap.xml" in robots


def check(generator):
    with TemporaryDirectory(prefix="portfolio-sitemap-") as scratch:
        root = Path(scratch)
        for section in ("posts", "manuscripts", "drafts"):
            (root / section).mkdir()
            (root / section / "first.md").write_text("# First\n", encoding="utf-8")
        check_build(generator, root, root / "site", ["/posts/first/", "/manuscripts/first/"])

        (root / "posts/first.md").rename(root / "posts/second.md")
        (root / "manuscripts/first.md").unlink()
        check_build(generator, root, root / "updated", ["/posts/second/"])


if __name__ == "__main__":
    check(Path(sys.argv[1]).resolve())
