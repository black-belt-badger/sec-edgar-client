"""Build and check portable Hackage documentation tarballs for the EDGAR pair."""

from argparse import ArgumentParser
import gzip
from html import unescape
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tarfile
from tempfile import TemporaryDirectory
from urllib.parse import quote, unquote, urlsplit

from doc_links import local_target, parse, svg_fragment_id

MODULES = {
    "sec-edgar-api": ("SEC.Edgar", "SEC.Edgar.Operations", "SEC.Edgar.Internal"),
    "sec-edgar-client": ("SEC.Edgar.Client", "SEC.Edgar.Client.Internal"),
}
METHOD_GROUPS = {
    "Data-Eq": ("-47--61-", "-61--61-"),
    "Data-Ord": ("-60-", "-60--61-", "-62-", "-62--61-", "compare", "max", "min"),
    "Prelude": ("show", "showList", "showsPrec"),
}
# Also look through entity-escaped HTML and percent-encoded URLs.
MACHINE_PATH = re.compile(r"/(?:home|Users|root|tmp|var/tmp)/", re.I)
PAGE_SUFFIXES = {".md", ".html", ".htm", ".svg"}
LINK_SUFFIXES = PAGE_SUFFIXES | {".css"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unpack(archive, work, name):
    with tarfile.open(archive, "r:gz", encoding="utf-8") as bundle:
        members = bundle.getmembers()
        require(all(
            Path(item.name).parts[:1] == (name,) and ".." not in Path(item.name).parts
            and (item.isfile() or item.isdir())
            for item in members
        ), f"{archive.name}: expected only regular files and directories under {name}")
        # Archive names use UTF-8 bytes even when Python's filesystem codec is ASCII.
        # Convert the names before the data filter resolves filesystem paths.
        entries = [item.replace(name=os.fsdecode(item.name.encode("utf-8", "surrogateescape")), deep=False)
                   for item in members]
        bundle.extractall(work, entries, filter="data")
    root = work / name
    require(root.is_dir(), f"{archive.name}: missing {name}")
    return root


def documents_in(docs):
    return sorted(path for path in docs.rglob("*") if path.suffix.lower() in LINK_SUFFIXES and path.is_file())


def bundle_target(bundles, docs, page, url, *, defer_other_packages=False):
    if url.path.startswith("/package/sec-edgar-"):
        name, delimiter, path = url.path.removeprefix("/package/").partition("/docs/")
        root = bundles.get(name)
        if root is None and defer_other_packages:
            return None  # The paired check has the other package's bundle.
        require(root is not None, f"{page.name}: unknown EDGAR package in {url.geturl()}")
        if delimiter:
            return local_target(root, root / "index.html", url._replace(path=path))
        return None  # A package overview is outside the documentation bundle.
    if url.scheme or url.netloc or url.path.startswith("/"):
        return None
    return local_target(docs, page, url)


def include_manual_targets(docs, source):
    bundles = {docs.name.removesuffix("-docs"): docs}
    pending = documents_in(docs)
    visited = set()
    while pending:
        page = pending.pop()
        if page in visited:
            continue
        visited.add(page)
        for link in sorted(parse(page).urls):
            target = bundle_target(bundles, docs, page, urlsplit(link), defer_other_packages=True)
            if target is None:
                continue
            if not target.is_file():
                relative = target.relative_to(docs)
                original = source / relative
                require(original.is_file(), f"{page.relative_to(docs)} links to missing source file {relative}")
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(original, target)
            if target.suffix.lower() in LINK_SUFFIXES:
                pending.append(target)


def repair_links(docs, package, private_source, base):
    # Hackage's permanent package route is unavailable to first-release candidates.
    modules = MODULES[package][:-1]
    module_list = "\n".join(
        f'<li><a href="{module.replace(".", "-")}.html">{module}</a></li>'
        for module in modules
    )
    title = f"{docs.name.removesuffix('-docs')} module contents"
    (docs / "index.html").write_text(
        f'<!doctype html><html lang="en"><meta charset="utf-8"><title>{title}</title>'
        f'<h1>{title}</h1><ul>{module_list}</ul><p><a href="doc-index.html">Symbol index</a></p>'
        "</html>\n", encoding="utf-8")
    old_href = f'href="/package/{docs.name.removesuffix("-docs")}"'
    for page in [docs / "doc-index.html", *(docs / (m.replace(".", "-") + ".html") for m in modules)]:
        markup = page.read_text(encoding="utf-8")
        markup, count = re.subn(re.escape(old_href) + r"(?=\s*>\s*Contents\s*</a)", 'href="index.html"', markup)
        require(count == 1, f"{page.name}: expected one Haddock Contents link")
        page.write_text(markup, encoding="utf-8")

    if package == "sec-edgar-client":
        internal = "SEC.Edgar.Client.Internal.html"
        shutil.copyfile(private_source, docs / "src" / internal)
        wrapper = docs / "src/SEC.Edgar.Client.html"
        label = r'(<span class="hs-identifier"\s*>SEC\.Edgar\.Client\.Internal</span\s*>)'
        linked, count = re.subn(label, rf'<a href="{internal}">\1</a>', wrapper.read_text(encoding="utf-8"))
        require(count == 1, "Expected one private module import in the Client source page")
        wrapper.write_text(linked, encoding="utf-8")

    for page in sorted(docs.glob("SEC-*.html")):
        markup = page.read_text(encoding="utf-8")
        for provider, methods in METHOD_GROUPS.items():
            for method in methods:
                markup = markup.replace(f'href="#v:{method}"', f'href="{base}/{provider}.html#v:{method}"')
        if package == "sec-edgar-api":
            markup = markup.replace('href="SEC-Edgar-Internal.html"', 'href="src/SEC.Edgar.Internal.html"')
        else:
            markup = markup.replace(
                f'href="/package/{docs.name.removesuffix("-docs")}/docs/SEC-Edgar-Client-Internal.html"',
                'href="src/SEC.Edgar.Client.Internal.html"',
            )
        page.write_text(markup, encoding="utf-8")


def drop_generated_paths(docs, package):
    generated = docs / "src" / f"Paths_{package.replace('-', '_')}.html"
    if generated.is_file():
        for page in sorted(docs.rglob("*")):
            suffix = page.suffix.lower()
            if page == generated or suffix not in LINK_SUFFIXES | {".json"}:
                continue
            text = (" ".join(parse(page).urls) if suffix in {".css", ".svg"}
                    else page.read_text(encoding="utf-8"))
            require(generated.name not in unquote(unescape(text)),
                    f"{page.relative_to(docs)} still references {generated.name}")
        generated.unlink()


def write_bundle(docs, output):
    def portable(entry):
        entry.uid = entry.gid = entry.mtime = 0
        entry.uname = entry.gname = ""
        entry.mode = 0o755 if entry.isdir() else 0o644
        return entry

    with TemporaryDirectory(prefix="package-docs-", dir=output.parent) as stage:
        draft = Path(stage) / output.name
        with draft.open("wb") as stream:
            with gzip.GzipFile(filename="", fileobj=stream, mode="wb", mtime=0) as compressed:
                with tarfile.open(fileobj=compressed, mode="w", format=tarfile.USTAR_FORMAT) as bundle:
                    bundle.add(docs, arcname=docs.name, filter=portable)
        draft.replace(output)


def package_docs(args):
    source_name = args.source.name.removesuffix(".tar.gz")
    package = next((name for name in MODULES if source_name.startswith(name + "-")), None)
    require(package, "Expected an EDGAR source tarball")
    require((package == "sec-edgar-client") == bool(args.private_source),
            "Only the Client package requires --private-source")
    with TemporaryDirectory(prefix="edgar-docs-") as work:
        stage = Path(work).resolve()
        source = unpack(args.source, stage, source_name)
        docs = unpack(args.generated, stage, source_name + "-docs")
        shutil.copyfile(source / "LICENSE", docs / "LICENSE")
        repair_links(docs, package, args.private_source, f"/package/base-{args.base_version}/docs")
        include_manual_targets(docs, source)
        drop_generated_paths(docs, package)
        check_public_paths(docs)
        write_bundle(docs, args.output)


def check_public_paths(docs):
    # Scan file bytes too, so binaries such as the Haddock interface are covered.
    for page in sorted(docs.rglob("*")):
        if page.is_file():
            text = page.read_bytes().decode("utf-8", errors="replace")
            require(not MACHINE_PATH.search(unquote(unescape(text))),
                    f"{docs.name}/{page.relative_to(docs)}: reviewer-machine path")


def check_docs(bundles):
    documents = {}

    def document(page):
        if page not in documents:
            documents[page] = parse(page)
        return documents[page]

    for docs in bundles.values():
        check_public_paths(docs)

    for package, modules in MODULES.items():
        name, docs = next((key, root) for key, root in bundles.items() if key.startswith(package + "-"))
        require(not list((docs / "src").glob("Paths_*.html")), f"{name}: unexpected generated Paths page")
        assets = ("LICENSE", "README.md", "manual/README.md", "doc-index.html", "doc-index.json",
                  "haddock-bundle.min.js", "quick-jump.min.js", "quick-jump.css",
                  "linuwial.css", "src/highlight.js", "src/style.css")
        for asset in assets:
            require((docs / asset).stat().st_size > 0, f"{name}: empty {asset}")
        contents = document(docs / "index.html").urls
        require("index.html" in document(docs / "doc-index.html").urls, "Symbol index lacks Contents")
        for module in modules[:-1]:
            page = docs / (module.replace(".", "-") + ".html")
            links = document(page).urls
            require(page.name in contents, f"Contents lacks {module}")
            for link in (f"src/{module}.html", "index.html"):
                require(link in links, f"{page.name}: missing required link {link}")
        if package == "sec-edgar-client":
            api = next(key for key in bundles if key.startswith("sec-edgar-api-"))
            client_page = docs / "SEC-Edgar-Client.html"
            api_link = f"/package/{api}/docs/SEC-Edgar-Operations.html#t:Operation"
            require(api_link in document(client_page).urls,
                    f"{client_page.name}: missing cross-package link {api_link}")
        private = modules[-1] + ".html"
        private_parent = ("SEC-Edgar.html" if package == "sec-edgar-api"
                          else "src/SEC.Edgar.Client.html")
        private_link = f"src/{private}" if package == "sec-edgar-api" else private
        require(private_link in document(docs / private_parent).urls,
                f"{private_parent}: missing required link {private_link}")

        def check_link(page, link):
            url = urlsplit(link)
            target = bundle_target(bundles, docs, page, url)
            if target is None:
                return
            require(target.is_file(), f"{page.relative_to(docs)}: broken required link {link}")
            suffix = target.suffix.lower()
            if url.fragment and suffix in PAGE_SUFFIXES:
                fragment = unquote(url.fragment)
                anchor = svg_fragment_id(fragment) if suffix == ".svg" else fragment
                require(anchor is None or anchor in document(target).ids,
                        f"{page.relative_to(docs)}: missing anchor {link}")

        pages = documents_in(docs)
        for page in pages:
            for link in sorted(document(page).urls):
                check_link(page, link)

        index = docs / "doc-index.json"
        entries = json.loads(index.read_text(encoding="utf-8"))
        require(entries, f"{name}: empty search index")
        for row in entries:
            check_link(index, row["link"])
        print(f"{name}: checked {len(pages)} documents and {len(entries)} search entries")


def check_archives(args):
    for package, archive in zip(MODULES, (args.api, args.client)):
        require(archive.name.startswith(package + "-") and archive.name.endswith("-docs.tar.gz"),
                f"Expected the {package} documentation archive")
    with TemporaryDirectory(prefix="edgar-docs-check-") as work:
        stage = Path(work).resolve()
        bundles = {
            archive.name.removesuffix("-docs.tar.gz"):
            unpack(archive, stage, archive.name.removesuffix(".tar.gz"))
            for archive in (args.api, args.client)
        }
        check_docs(bundles)
        if args.regression:
            for name in bundles:
                check_manual_links(bundles, stage, name)
            docs = next(iter(bundles.values()))
            added = docs / "src/Paths_sec_edgar_api.html"
            # Encode the slash so the test also exercises decoding in the scanner.
            added.write_text("<p>&#47;home/reviewer/install</p>", encoding="utf-8")
            expect_refusal(bundles, "reviewer-machine path")
            added.unlink()
            source = docs / "src/SEC.Edgar.html"
            source.unlink()
            expect_refusal(bundles, "broken required link")
            print("Machine-path and missing-Source regressions refused as expected")


def check_manual_links(bundles, stage, name):
    docs = bundles[name]
    filename = "missing-łódź.html"
    local_name = os.fsdecode(filename.encode("utf-8"))
    encoded = quote(filename)
    archive = stage / "manual-links-regression.tar.gz"
    stylesheet = b'@import /* retained */ "nested/theme.css" screen;'
    theme = (
        b'@import url("../supplement.css");'
        b'/* url(ignored-comment.svg) */'
        b'p { content: "url(ignored-string.svg)";'
        b'background: url(../manual\\ badge.svg);'
        b'background-image: image-set(linear-gradient(red, blue) 3x,'
        b'url("../diagram-lo.svg") 1x, /* high density */'
        b"'../diagram-\\68 i.svg' type(\"image/svg+xml\") 2x);"
        b'border-image-source: -webkit-image-set("../diagram-border.svg" 1x);'
        b'cursor: url("https://example.invalid/cursor"), auto }'
    )
    badge = b'<svg xmlns="http://www.w3.org/2000/svg"/>'
    drawing = (
        b'<?xml-stylesheet type="text/css" href="nested/figure&#45;review.css"?>'
        b'<svg xmlns="http://www.w3.org/2000/svg" xmlns:link="http://www.w3.org/1999/xlink">'
        b'<image href="nested/inner.svg"/><image link:href="legacy.svg"/>'
        b'<use href="symbols.svg#mark"/>'
        b'<style><![CDATA[.sample { filter: url(effects.svg#blend) }]]></style>'
        b'<rect class="sample" fill="url(#paint)"/>'
        b'<defs><linearGradient id="paint"/></defs></svg>'
    )
    symbol = b'<svg xmlns="http://www.w3.org/2000/svg"><symbol id="mark"/></svg>'
    svg_targets = {
        "nested/inner.svg": badge,
        "legacy.svg": badge,
        "nested/figure-review.css": b'.sample { opacity: 0.8 }',
        "symbols.svg#mark": symbol,
        "effects.svg#blend": b'<svg xmlns="http://www.w3.org/2000/svg"><filter id="blend"/></svg>',
    }
    responsive = (
        '<picture><source srcset="diagram-source.svg 160w 80h, diagram-wide.svg 320w">'
        '<img srcset="data:image/svg+xml,%3Csvg%3E 1x, diagram,hi.svg 2x,'
        ' diagram-fallback.svg, invalid.svg invalid(foo, missing.svg), also-invalid.svg 0w"'
        ' alt="Diagram"></picture>'
    )
    images = ("diagram-source.svg", "diagram-wide.svg", "diagram,hi.svg", "diagram-fallback.svg")
    css_images = ("diagram-lo.svg", "diagram-hi.svg", "diagram-border.svg")
    target_html = "<p>Linked page</p>"
    anchor = 'id="review-sample-heading"'
    source = stage / "manual-source"
    with TemporaryDirectory(prefix="manual-links-", dir=docs) as work:
        fixture = Path(work)
        absolute = f"/package/{name}/docs/{fixture.name}/diagram-detail.html"
        supplement = (
            '<link rel="stylesheet" href="supplement.css">'
            f'<h2 {anchor}>Review sample heading</h2>'
            '<a href="manual.md#review-markdown-heading">Manual</a>'
            f'<a href="{absolute}#diagram">Diagram detail</a>'
            '<object data="embedded.svg" type="image/svg+xml"></object>'
            '<svg xmlns:xlink="http://www.w3.org/1999/xlink"><use xlink:href="inline.svg#mark"/>'
            '<rect filter="url(inline-filter.svg#mark)" fill="url(#inline-paint)"/><g id="inline-paint"/></svg>'
            '<a href="embedded.svg#svgView(viewBox(0,0,10,10))">Detail view</a>'
            '<a href="embedded.svg#xywh=0,0,10,10&amp;t=1">Timed detail</a>'
            '<a href="embedded.svg#paint&amp;t=1">Timed element</a>'
            '<a name="legacy-anchor"></a>' + responsive
        )
        origin = source / fixture.name
        origin.mkdir(parents=True)
        page = fixture / "index.html"
        page.write_text(f'<a href="{filename}">literal</a><a href="{encoded}">escaped</a>', encoding="utf-8")
        (fixture / local_name).write_text(target_html, encoding="utf-8")
        (fixture / "manual.md").write_text(
            "# Review Markdown Heading\n\n"
            "[Heading](supplement.htm#review-sample-heading)\n"
            "[Named anchor](supplement.htm#legacy-anchor)\n",
            encoding="utf-8",
        )
        (origin / "supplement.htm").write_text(supplement, encoding="utf-8")
        detail_html = '<p id="diagram">Diagram detail</p>'
        (origin / "diagram-detail.html").write_text(detail_html, encoding="utf-8")
        (origin / "supplement.css").write_bytes(stylesheet)
        (origin / "nested").mkdir()
        (origin / "nested/theme.css").write_bytes(theme)
        (origin / "manual badge.svg").write_bytes(badge)
        (origin / "embedded.svg").write_bytes(drawing)
        (origin / "inline.svg").write_bytes(symbol)
        (origin / "inline-filter.svg").write_bytes(symbol)
        for image in images + css_images:
            (origin / image).write_bytes(badge)
        for reference, contents in svg_targets.items():
            (origin / urlsplit(reference).path).write_bytes(contents)
        include_manual_targets(docs, source)
        write_bundle(docs, archive)

    checked = dict(bundles)
    checked[name] = unpack(archive, stage / "round-trip", docs.name)
    packaged = checked[name] / fixture.name
    for relative, expected in (("supplement.css", stylesheet), ("nested/theme.css", theme),
                               ("manual badge.svg", badge)):
        asset = packaged / relative
        require(asset.is_file() and asset.read_bytes() == expected,
                f"Missing or incorrect transitively linked asset {relative}")
    check_docs(checked)
    for image in images + css_images:
        asset = packaged / image
        require(asset.is_file() and asset.read_bytes() == badge,
                f"Missing or incorrect responsive image {image}")
        asset.unlink()
        link = f"supplement.htm: broken required link {image}" if image in images else (
            f"nested/theme.css: broken required link ../{image}"
        )
        expect_refusal(checked, link)
        asset.write_bytes(badge)
    detail = packaged / "diagram-detail.html"
    require(detail.is_file() and detail.read_text(encoding="utf-8") == detail_html,
            "Missing or incorrect .htm-linked diagram detail")
    detail.unlink()
    expect_refusal(checked, f"supplement.htm: broken required link {absolute}#diagram")
    detail.write_text("<p>Diagram detail</p>", encoding="utf-8")
    expect_refusal(checked, f"supplement.htm: missing anchor {absolute}#diagram")
    detail.write_text(detail_html, encoding="utf-8")
    embedded = packaged / "embedded.svg"
    require(embedded.is_file() and embedded.read_bytes() == drawing, "Missing or incorrect embedded SVG")
    embedded.unlink()
    expect_refusal(checked, "supplement.htm: broken required link embedded.svg")
    embedded.write_bytes(drawing)
    for reference, contents in svg_targets.items():
        asset = packaged / urlsplit(reference).path
        require(asset.is_file() and asset.read_bytes() == contents, f"Missing or incorrect SVG target {reference}")
        asset.unlink()
        expect_refusal(checked, f"embedded.svg: broken required link {reference}")
        asset.write_bytes(contents)
    for page_name, svg_name in (("embedded.svg", "symbols.svg"), ("supplement.htm", "inline.svg"),
                                ("supplement.htm", "inline-filter.svg")):
        asset = packaged / svg_name
        require(asset.is_file() and asset.read_bytes() == symbol, f"Missing or incorrect SVG symbol {svg_name}")
        asset.unlink()
        expect_refusal(checked, f"{page_name}: broken required link {svg_name}#mark")
        asset.write_bytes(symbol.replace(b'id="mark"', b'id="other"'))
        expect_refusal(checked, f"{page_name}: missing anchor {svg_name}#mark")
        asset.write_bytes(symbol)
    asset = packaged / "manual badge.svg"
    asset.unlink()
    expect_refusal(checked, "nested/theme.css: broken required link ../manual badge.svg")
    asset.write_bytes(badge)
    target = packaged / local_name
    target.unlink()
    expect_refusal(checked, f"{page.relative_to(docs)}: broken required link {encoded}")
    target.write_text(target_html, encoding="utf-8")
    (packaged / "supplement.htm").write_text(supplement.replace(f" {anchor}", ""), encoding="utf-8")
    expect_refusal(checked, "missing anchor supplement.htm#review-sample-heading")
    print("Responsive image candidates retained and missing candidates refused")
    print("CSS image-set candidates and .htm transitive targets retained and their removal refused")
    print("Object data and same-package Hackage links retained and missing targets refused")
    print("Nested SVG references retained and missing assets refused")
    print("SVG stylesheet and inline XLink targets retained and missing SVG IDs refused")
    print("Transitive stylesheet import retained and missing CSS asset refused")
    print("Transitive HTML stylesheet retained and missing HTML anchor refused")
    print("UTF-8 link accepted with its target and refused without it")


def expect_refusal(bundles, diagnostic):
    try:
        check_docs(bundles)
    except ValueError as error:
        require(diagnostic in str(error), f"Unexpected regression diagnostic: {error}")
    else:
        raise ValueError(f"Checker accepted a bundle with {diagnostic}")


def main():
    parser = ArgumentParser(description=__doc__)
    subcommands = parser.add_subparsers(required=True)
    pack = subcommands.add_parser("pack", help="repair and package one generated bundle")
    pack.add_argument("source", type=Path)
    pack.add_argument("generated", type=Path)
    pack.add_argument("output", type=Path)
    pack.add_argument("--private-source", type=Path)
    pack.add_argument("--base-version", default="4.20.2.0")
    pack.set_defaults(run=package_docs)
    check = subcommands.add_parser("check", help="re-extract and check the API and Client pair offline")
    check.add_argument("api", type=Path)
    check.add_argument("client", type=Path)
    check.add_argument("--regression", action="store_true")
    check.set_defaults(run=check_archives)
    args = parser.parse_args()
    try:
        args.run(args)
    except (OSError, ValueError, tarfile.TarError) as error:
        print(f"Documentation check failed: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
