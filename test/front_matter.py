import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.etree import ElementTree


def check(generator):
    with TemporaryDirectory(prefix="portfolio-posts-") as scratch:
        root = Path(scratch)
        posts = root / "posts"
        posts.mkdir()
        header = b"---\r\ndate: 2026-11-28 # published\r\ntitle: 'Cloth: <types> & syntax'\r\n---\r\n"
        (posts / "dated.md").write_bytes(header + b"A paragraph with `code`.\r\n")
        (posts / "migrated.md").write_bytes(header + b"\r\n# Cloth: <types> & syntax\r\n\r\nKept body.\r\n\r\n## Background\r\n")
        (posts / "older.md").write_text("# Older post\n\nOriginal body.", encoding="utf-8")
        (posts / "a-undated.md").write_text("# Another undated post\n", encoding="utf-8")
        for slug, date in [
            ("west", "2026-11-27T23:30:00-07:00"),
            ("east", "2026-11-28T01:00:00+02:00"),
            ("archive", "2025-12-31"),
            ("z-announced", "Forthcoming"),
        ]:
            (posts / f"{slug}.md").write_text(f"---\ntitle: {slug}\ndate: {date}\n---\n", encoding="utf-8")

        manuscripts = root / "manuscripts"
        manuscripts.mkdir()
        (manuscripts / "dated.md").write_text(
            "---\ntitle: 'A Book: In Progress'\ndate: 2026-09-22\n---\n\n"
            "### Opening note\n\nPreface\n-------\n\n### *Terms* & `types`\n\n"
            "#### Preface\n\n## Preface\n\n### [Café](https://example.org)\n\n"
            "## !!!\n\n##\n\n```md\n## Example only\n```\n",
            encoding="utf-8",
        )
        (manuscripts / "a-book.md").write_text("---\ntitle: Another Book\n---\n", encoding="utf-8")

        site = root / "site"
        subprocess.run([generator, root, site], check=True)
        index = (site / "index.html").read_text(encoding="utf-8")
        dated = (site / "posts/dated/index.html").read_text(encoding="utf-8")
        migrated = (site / "posts/migrated/index.html").read_text(encoding="utf-8")
        older = (site / "posts/older/index.html").read_text(encoding="utf-8")

        title = "Cloth: &lt;types&gt; &amp; syntax"
        assert title in index and f"<title>{title}</title>" in dated
        assert f"<h1>{title}</h1>" in dated
        assert 'datetime="2026-11-28"' in index and 'datetime="2026-11-28"' in dated
        assert "<code>code</code>" in dated and "# published" not in dated
        assert migrated.count("<h1>") == 1 and "<p>Kept body.</p>" in migrated
        assert '<a href="#background">Background</a>' in migrated
        assert '<nav class="page-outline"' not in dated and 'src="/outline.js"' not in dated
        assert "<h1>Older post</h1>" in older and "<p>Original body.</p>" in older
        assert "<time " not in older

        sections = dict(re.findall(r'<nav\b[^>]*aria-labelledby="([^"]+)"[^>]*>(.*?)</nav>', index, re.S))
        blog = sections["writing-title"]
        manuscript_index = sections["manuscripts"]
        assert '<h1 id="writing-title">Blog</h1>' in blog and 'href="/manuscripts/' not in blog
        assert '<h1 id="manuscripts">Manuscripts</h1>' in manuscript_index and 'href="/posts/' not in manuscript_index
        slugs = re.findall(r'href="/posts/([a-z0-9-]+)/"', blog)
        assert slugs == ["west", "dated", "migrated", "east", "archive", "z-announced", "a-undated", "older"], slugs
        assert re.findall(r'href="/manuscripts/([a-z0-9-]+)/"', manuscript_index) == ["dated", "a-book"]
        manuscript = (site / "manuscripts/dated/index.html").read_text(encoding="utf-8")
        assert "A Book: In Progress" in manuscript_index and '<h1>A Book: In Progress</h1>' in manuscript
        assert 'datetime="2026-09-22"' in manuscript_index and 'datetime="2026-09-22"' in manuscript
        assert '<h2 id="preface" tabindex="-1">Preface</h2>' in manuscript and 'title: ' not in manuscript
        assert '<a href="/#manuscripts">All manuscripts</a>' in manuscript
        outline = re.search(r'<nav class="page-outline".*?(<ul>.*?</ul>)\s*</details>', manuscript, re.S)
        items = ElementTree.fromstring(outline.group(1))
        links = [(a.get("href"), a.text) for a in items.iter("a")]
        assert links == [("#opening-note", "Opening note"), ("#preface", "Preface"),
                         ("#terms--types", "Terms & types"), ("#preface-2", "Preface"),
                         ("#café", "Café"), ("#section", "!!!")], links
        assert [a.get("href") for a in items.findall("li/a")] == ["#opening-note", "#preface", "#preface-2", "#section"]
        assert items[1].find("ul/li/a").text == "Terms & types" and items[2].find("ul/li/a").text == "Café"
        ids = re.findall(r'<h[1-6] id="([^"]+)"', manuscript)
        assert len(ids) == len(set(ids)) and all(href[1:] in ids for href, _ in links)
        assert 'src="/outline.js"' in manuscript and (site / "outline.js").is_file()

        (posts / "unfinished.md").write_text("---\ntitle: Unfinished\n", encoding="utf-8")
        result = subprocess.run([generator, root, root / "invalid"], capture_output=True, text=True)
        assert result.returncode != 0 and "unfinished.md: missing closing ---" in result.stderr


if __name__ == "__main__":
    check(Path(sys.argv[1]).resolve())
