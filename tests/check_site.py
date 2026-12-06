"""Check static links, language metadata, and the public output directory."""
import argparse
import json
import re
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit


class Page(HTMLParser):
    def __init__(self, source):
        super().__init__(convert_charrefs=True)
        self.ids = []
        self.links = []
        self.relations = {}
        self.meta = {}
        self.language = None
        self.in_schema = False
        self.schema = []
        self.feed(source)

    def handle_starttag(self, tag, pairs):
        attrs = dict(pairs)
        if "id" in attrs:
            self.ids.append(attrs["id"])
        if tag == "html":
            self.language = attrs["lang"]
        if tag == "meta":
            key = attrs.get("name") or attrs.get("property") or attrs.get("http-equiv")
            self.meta[key] = attrs.get("content")
        if tag == "link":
            key = attrs.get("rel"), attrs.get("hreflang")
            self.relations[key] = attrs.get("href")
        if tag == "script" and attrs.get("type") == "application/ld+json":
            self.in_schema = True
        for attribute in ("href", "src"):
            if attrs.get(attribute):
                self.links.append(attrs[attribute])

    def handle_endtag(self, tag):
        if tag == "script":
            self.in_schema = False

    def handle_data(self, text):
        if self.in_schema:
            self.schema.append(json.loads(text))


def check(destination, origin, baseurl):
    paths = sorted(destination.rglob("*.html"))
    assert paths, "No site pages were generated"
    pages = {path: Page(path.read_text(encoding="utf-8")) for path in paths}

    def find_target(url):
        parsed = urlsplit(url)
        assert parsed.path.startswith(baseurl + "/"), f"URL missing baseurl: {url}"
        relative = unquote(parsed.path[len(baseurl):]).lstrip("/")
        target = destination / relative
        if target.is_dir():
            target /= "index.html"
        assert target.is_file(), f"Missing internal target: {url}"
        if parsed.fragment and target in pages:
            assert unquote(parsed.fragment) in pages[target].ids, f"Broken fragment: {url}"

    indexable = set()
    legacy_routes = {}
    for prefix in ("", "zh/"):
        homepage = f"/{prefix}"
        research_fragment = "#research-interests" if "research-interests" in pages[destination / f"{prefix}index.html"].ids else ""
        legacy_routes[f"{prefix}cv/index.html"] = homepage
        legacy_routes[f"{prefix}research/index.html"] = homepage + research_fragment
    assert all(destination / relative in pages for relative in legacy_routes), "Missing legacy redirect"
    for path, page in pages.items():
        relative = path.relative_to(destination).as_posix()
        assert page.language == ("zh-CN" if relative.startswith("zh/") else "en"), relative
        assert len(page.ids) == len(set(page.ids)), f"Duplicate HTML IDs on {relative}"
        loc = origin + baseurl + "/" + re.sub(r"index\.html$", "", relative)
        if relative == "analytics-frame.html":
            assert page.meta["robots"] == "noindex, nofollow"
            assert page.meta["referrer"] == "no-referrer"
            assert [urlsplit(link).path for link in page.links] == [f"{baseurl}/assets/js/analytics-frame.js"]
            find_target(origin + page.links[0])
            continue
        if relative in legacy_routes:
            target = baseurl + legacy_routes[relative]
            assert page.meta["robots"] == "noindex", relative
            assert page.meta["refresh"] == "0;url=" + target, relative
            assert page.relations["canonical", None] == origin + target.split("#", 1)[0], relative
            assert page.links.count(target) == 1, relative
            find_target(origin + target)
            continue
        assert page.relations["canonical", None] == loc, relative
        assert page.meta["description"], relative
        assert page.meta["og:url"] == loc, relative
        assert page.meta["og:title"], relative
        if path.name != "404.html":
            indexable.add(loc)
            assert page.relations["alternate", page.language] == loc, relative
            english = page.relations["alternate", "en"]
            assert page.relations["alternate", "x-default"] == english, relative
            chinese = page.relations["alternate", "zh-CN"]
            assert chinese == origin + baseurl + "/zh" + english[len(origin + baseurl):], relative
            find_target(english)
            find_target(chinese)
        else:
            assert page.meta["robots"] == "noindex", relative
        for link in page.links:
            parsed = urlsplit(link)
            assert parsed.scheme in ("", "https", "mailto"), f"Unexpected URL scheme: {link}"
            if not parsed.scheme and not parsed.netloc:
                find_target(urljoin(loc, link))

    namespace = {"s": "http://www.sitemaps.org/schemas/sitemap/0.9", "x": "http://www.w3.org/1999/xhtml"}
    sitemap = ET.parse(destination / "sitemap.xml")
    urls = sitemap.findall("s:url", namespace)
    assert {item.find("s:loc", namespace).text for item in urls} == indexable, "Sitemap and public pages disagree"
    assert all(len(item.findall("x:link", namespace)) == 3 for item in urls), "Missing sitemap alternate"
    robots = (destination / "robots.txt").read_text(encoding="utf-8")
    assert f"Sitemap: {origin}{baseurl}/sitemap.xml" in robots
    assert not {".git", "_data", "_bibliography", "_plugins", "tests", "README.md", "Gemfile.lock"}.intersection(
        entry.name for entry in destination.iterdir()
    ), "Source files leaked into the build"
    print(f"Verified {len(pages)} pages, internal links, language alternates, and sitemap at {baseurl or '/'}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--origin", required=True)
    parser.add_argument("--baseurl", default="")
    args = parser.parse_args()
    check(args.destination, args.origin, args.baseurl)
