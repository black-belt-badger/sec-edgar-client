"""Render Markdown consistently for docs packaging and link review."""

from html.parser import HTMLParser
import os
import re
import subprocess
import unicodedata
from urllib.parse import unquote_to_bytes

class Document(HTMLParser):
    def __init__(self, html, *, markdown=False):
        super().__init__()
        self.urls = set()
        self.ids = set()
        self.heading = None
        self.markdown = markdown
        self.feed(html)

    def handle_starttag(self, tag, attributes):
        attributes = dict(attributes)
        for key in ("href", "src"):
            if key in attributes:
                self.urls.add(attributes[key])
        if attributes.get("id"):
            self.ids.add(attributes["id"])
        if tag == "a" and attributes.get("name"):
            self.ids.add(attributes["name"])
        if self.markdown and re.fullmatch(r"h[1-6]", tag):
            self.heading = []

    def handle_data(self, data):
        if self.heading is not None:
            self.heading.append(data)

    def handle_endtag(self, tag):
        if re.fullmatch(r"h[1-6]", tag) and self.heading is not None:
            heading = "".join(self.heading).lower()
            slug = "".join(c for c in heading if c in " -_" or unicodedata.category(c)[0] in "LN").replace(" ", "-")
            previous = slug
            number = 0
            while slug in self.ids:
                number += 1
                slug = f"{previous}-{number}"
            self.ids.add(slug)
            self.heading = None


def parse(path):
    if path.suffix == ".md":
        rendered = subprocess.check_output(
            ["cmark-gfm", "--unsafe", "-e", "table", "-e", "autolink", "-e", "strikethrough",
             "-e", "tagfilter", "-e", "tasklist", str(path)], encoding="utf-8"
        )
        return Document(rendered, markdown=True)
    return Document(path.read_text(encoding="utf-8"))



def local_target(root, page, url):
    """Resolve a relative link within the archive root."""
    path = os.fsdecode(unquote_to_bytes(url.path))
    target = (page.parent / path).resolve() if path else page
    if not target.is_relative_to(root):
        raise ValueError(f"{page.relative_to(root)} links outside the bundle: {url.geturl()}")
    return target
