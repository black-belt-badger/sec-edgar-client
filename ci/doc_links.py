"""Read local link references in Markdown, HTML, SVG and CSS."""

from html.parser import HTMLParser
import math
import os
import re
import subprocess
import unicodedata
from typing import NamedTuple
from urllib.parse import unquote_to_bytes
from xml.etree import ElementTree


# The scanner only needs CSS strings, names and URL arguments. Consume
# comments and unrelated quoted strings as tokens so references inside them
# cannot be mistaken for imports or function calls.
CSS_ESCAPE = r"\\(?>[0-9a-fA-F]{1,6}[ \t\n]?|[^\n0-9a-fA-F])"
CSS_STRING = rf"""(?:"(?:{CSS_ESCAPE}|\\\n|[^"\\\n])*"|'(?:{CSS_ESCAPE}|\\\n|[^'\\\n])*')"""
CSS_NAME = rf"(?:[-_a-zA-Z0-9\u0080-\U0010ffff]|{CSS_ESCAPE})+"
CSS_GAP = r"(?>[ \t\n]+|/\*.*?(?:\*/|\Z))"
CSS_TOKEN = re.compile(
    rf"(?P<gap>{CSS_GAP})|(?P<string>{CSS_STRING})|(?P<name>@?{CSS_NAME})|.",
    re.DOTALL,
)
CSS_URL = re.compile(
    rf"""[ \t\n]*(?:(?P<quoted>{CSS_STRING})(?:{CSS_GAP})*|"""
    rf"""(?P<bare>(?:{CSS_ESCAPE}|[^ \t"'()\\\x00-\x1f\x7f])*))[ \t\n]*\)""",
    re.DOTALL,
)
CSS_UNESCAPE = re.compile(r"\\(?:([0-9a-fA-F]{1,6})[ \t\n]?|(.))", re.DOTALL)


class Links(NamedTuple):
    urls: set[str]
    ids: set[str]


def unescape_css(value):
    def replace(match):
        digits, character = match.groups()
        if digits is None:
            return "" if character == "\n" else character
        codepoint = int(digits, 16)
        if not 0 < codepoint <= 0x10FFFF or 0xD800 <= codepoint <= 0xDFFF:
            return "\uFFFD"
        return chr(codepoint)

    return CSS_UNESCAPE.sub(replace, value)


def stylesheet_urls(text):
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\f", "\n")
    urls = set()
    importing = False
    depth = 0
    option_start = {}
    offset = 0
    while offset < len(text):
        token = CSS_TOKEN.match(text, offset)
        offset = token.end()
        if token.lastgroup == "gap":
            continue
        # A quoted URL can start an image-set option. Commas and strings
        # inside its descriptors or nested image functions have other meanings.
        quoted_url = importing or option_start.get(depth, False)
        if depth in option_start:
            option_start[depth] = token[0] == ","
        if token.lastgroup == "name":
            name = unescape_css(token[0]).lower()
            importing = name == "@import"
            if text[offset:offset + 1] == "(":
                if name in {"image-set", "-webkit-image-set"}:
                    depth += 1
                    option_start[depth] = True
                    offset += 1
                elif name == "url":
                    argument = CSS_URL.match(text, offset + 1)
                    if argument is not None:
                        quoted, bare = argument.groups()
                        urls.add(unescape_css(quoted[1:-1] if quoted is not None else bare))
                        offset = argument.end()
        else:
            if quoted_url and token.lastgroup == "string":
                urls.add(unescape_css(token[0][1:-1]))
            if token[0] == "(":
                depth += 1
            elif token[0] == ")" and depth:
                option_start.pop(depth, None)
                depth -= 1
            importing = False
    return urls


# The URL token can contain commas (especially in a data URL). Only trailing
# URL commas and commas outside parenthesized descriptors end a candidate.
# See https://html.spec.whatwg.org/multipage/images.html#parsing-a-srcset-attribute
HTML_SPACE = " \t\n\f\r"
SRCSET_START = re.compile(r"[, \t\n\f\r]*")
SRCSET_URL = re.compile(r"[^ \t\n\f\r]+")
SRCSET_DESCRIPTORS = re.compile(r"(?:\([^)]*(?:\)|$)|[^,(])*")
SRCSET_SPACE = re.compile(r"[ \t\n\f\r]+")
SRCSET_DIMENSION = re.compile(r"[0-9]*[1-9][0-9]*")
SRCSET_DENSITY = re.compile(r"-?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?")


def valid_srcset_descriptors(descriptors):
    kinds = set()
    for descriptor in descriptors:
        value, kind = descriptor[:-1], descriptor[-1]
        if kind in kinds:
            return False
        if kind in {"w", "h"}:
            if not SRCSET_DIMENSION.fullmatch(value):
                return False
        elif kind == "x":
            if not SRCSET_DENSITY.fullmatch(value):
                return False
            density = float(value)
            if density < 0 or not math.isfinite(density):
                return False
        else:
            return False
        kinds.add(kind)
    return kinds in (set(), {"w"}, {"x"}, {"w", "h"})


def srcset_urls(value):
    offset = 0
    while True:
        offset = SRCSET_START.match(value, offset).end()
        token = SRCSET_URL.match(value, offset)
        if token is None:
            return
        url = token[0]
        offset = token.end()
        if url.endswith(","):
            yield url.rstrip(",")
            continue
        suffix = SRCSET_DESCRIPTORS.match(value, offset)
        offset = suffix.end()
        descriptors = suffix[0].strip(HTML_SPACE)
        if not descriptors or valid_srcset_descriptors(SRCSET_SPACE.split(descriptors)):
            yield url


class Document(HTMLParser):
    def __init__(self, html, *, markdown=False):
        super().__init__()
        self.urls = set()
        self.ids = set()
        self.heading = None
        self.markdown = markdown
        self.in_style = False
        self.svg_depth = 0
        self.feed(html)

    def handle_starttag(self, tag, attributes):
        attributes = dict(attributes)
        if tag == "svg":
            self.svg_depth += 1
        for key in ("href", "src"):
            if key in attributes:
                self.urls.add(attributes[key])
        if self.svg_depth and "href" not in attributes and attributes.get("xlink:href"):
            self.urls.add(attributes["xlink:href"])
        if tag == "object" and attributes.get("data"):
            self.urls.add(attributes["data"])
        if tag in {"img", "source"} and attributes.get("srcset"):
            self.urls.update(srcset_urls(attributes["srcset"]))
        if self.svg_depth:
            self.urls.update(svg_attribute_urls(attributes))
        elif attributes.get("style"):
            self.urls.update(stylesheet_urls(attributes["style"]))
        if tag == "style":
            self.in_style = True
        if attributes.get("id"):
            self.ids.add(attributes["id"])
        if tag == "a" and attributes.get("name"):
            self.ids.add(attributes["name"])
        if self.markdown and re.fullmatch(r"h[1-6]", tag):
            self.heading = []

    def handle_data(self, data):
        if self.in_style:
            self.urls.update(stylesheet_urls(data))
        if self.heading is not None:
            self.heading.append(data)

    def handle_endtag(self, tag):
        if tag == "style":
            self.in_style = False
        if tag == "svg" and self.svg_depth:
            self.svg_depth -= 1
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


SVG_NS = "http://www.w3.org/2000/svg"
XLINK_HREF = "{http://www.w3.org/1999/xlink}href"
SVG_STYLES = {
    "style", "fill", "stroke", "filter", "clip-path", "mask", "cursor",
    "marker", "marker-start", "marker-mid", "marker-end",
}


def svg_attribute_urls(attributes):
    for key in SVG_STYLES & attributes.keys():
        if attributes[key]:
            yield from stylesheet_urls(attributes[key])


class SVGTreeBuilder(ElementTree.TreeBuilder):
    def __init__(self):
        super().__init__()
        self.stylesheets = set()
        self.has_root = False

    def start(self, tag, attrs):
        self.has_root = True
        return super().start(tag, attrs)

    def pi(self, target, data):
        if target != "xml-stylesheet" or self.has_root:
            return
        # XML pseudo-attributes use quoted values and XML character references.
        try:
            attributes = ElementTree.fromstring(f"<stylesheet {data}/>").attrib
        except ElementTree.ParseError:
            return
        if href := attributes.get("href"):
            self.stylesheets.add(href)


def svg_links(path):
    builder = SVGTreeBuilder()
    try:
        root = ElementTree.parse(path, parser=ElementTree.XMLParser(target=builder)).getroot()
    except ElementTree.ParseError as error:
        raise ValueError(f"{path.name}: malformed SVG: {error}") from error

    urls = builder.stylesheets
    ids = set()
    for element in root.iter():
        href = element.get("href", element.get(XLINK_HREF))
        if href:
            urls.add(href)
        if element_id := element.get("id"):
            ids.add(element_id)
        if element.tag in {"style", f"{{{SVG_NS}}}style"}:
            urls.update(stylesheet_urls("".join(element.itertext())))
        urls.update(svg_attribute_urls(element.attrib))
    return Links(urls, ids)


def svg_fragment_id(fragment):
    # SVG view specifications and spatial or temporal selectors address a
    # region or time in the document. An element ID can also precede a time.
    name = fragment.partition("&t=")[0]
    if name.startswith(("xywh=", "t=")) or (name.startswith("svgView(") and name.endswith(")")):
        return None
    return name


def parse(path):
    suffix = path.suffix.lower()
    if suffix == ".css":
        return Links(stylesheet_urls(path.read_text(encoding="utf-8")), set())
    if suffix == ".svg":
        return svg_links(path)
    if suffix == ".md":
        rendered = subprocess.check_output(
            ["cmark-gfm", "--unsafe", "-e", "table", "-e", "autolink", "-e", "strikethrough",
             "-e", "tagfilter", "-e", "tasklist", str(path)], encoding="utf-8"
        )
        document = Document(rendered, markdown=True)
    else:
        document = Document(path.read_text(encoding="utf-8"))
    return Links(document.urls, document.ids)



def local_target(root, page, url):
    """Resolve a relative link within the archive root."""
    path = os.fsdecode(unquote_to_bytes(url.path))
    target = (page.parent / path).resolve() if path else page
    if not target.is_relative_to(root):
        raise ValueError(f"{page.relative_to(root)} links outside the bundle: {url.geturl()}")
    return target
