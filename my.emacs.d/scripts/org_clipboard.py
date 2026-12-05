#!/usr/bin/env python3
"""Read supported desktop clipboard formats as ordered JSON fragments."""
import base64
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from html.parser import HTMLParser
from urllib.parse import unquote, unquote_to_bytes, urlparse


class ClipboardError(Exception):
    pass


def run(command, data=None):
    try:
        return subprocess.run(command, input=data, stdout=subprocess.PIPE,
                              stderr=subprocess.PIPE, check=True).stdout
    except (OSError, subprocess.CalledProcessError) as exc:
        raise ClipboardError(f"无法执行 {command[0]}：{exc}") from exc


def image_part(data):
    if not data:
        raise ClipboardError("图片为空")
    return {"type": "image", "value": base64.b64encode(data).decode("ascii")}


def image_source(source):
    if source.startswith("data:image/"):
        try:
            header, data = source.split(",", 1)
            return base64.b64decode(data, validate=True) if ";base64" in header else unquote_to_bytes(data)
        except (ValueError, TypeError) as exc:
            raise ClipboardError("HTML 中的内嵌图片数据无效") from exc
    url = urlparse(source)
    if url.scheme == "file" and url.netloc in ("", "localhost"):
        try:
            return Path(unquote(url.path)).read_bytes()
        except OSError as exc:
            raise ClipboardError(f"无法读取图片：{source}") from exc
    raise ClipboardError(f"无法安全获取 HTML 图片：{source[:160]}；不会自动下载网络图片")


class ImageRewriter(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.output = []
        self.images = []

    def handle_starttag(self, tag, attrs):
        if tag.lower() == "img":
            src = dict(attrs).get("src")
            if not src:
                raise ClipboardError("HTML 图片缺少 src")
            self.images.append(image_part(image_source(src)))
            self.output.append(f'<img src="ORGCLIPIMAGE{len(self.images):08d}.png" alt="">')
        else:
            self.output.append(self.get_starttag_text())

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag, attrs)

    def handle_endtag(self, tag):
        if tag.lower() != "img":
            self.output.append(f"</{tag}>")

    def handle_data(self, data): self.output.append(data)
    def handle_entityref(self, name): self.output.append(f"&{name};")
    def handle_charref(self, name): self.output.append(f"&#{name};")
    def handle_comment(self, data): self.output.append(f"<!--{data}-->")


def html_parts(value):
    parser = ImageRewriter()
    parser.feed(value)
    if not parser.images:
        return {"kind": "text"}
    if not shutil.which("pandoc"):
        raise ClipboardError("混合图文需要 pandoc；安装命令见 my.emacs.d/readme")
    converted = run(["pandoc", "--from=html", "--to=org", "--wrap=none"],
                    "".join(parser.output).encode()).decode("utf-8")
    pattern = re.compile(r"\[\[(?:file:)?ORGCLIPIMAGE(\d{8})\.png\](?:\[[^]]*\])?\]")
    parts, end, found = [], 0, []
    for match in pattern.finditer(converted):
        if match.start() > end:
            parts.append({"type": "text", "value": converted[end:match.start()]})
        number = int(match.group(1))
        if not 1 <= number <= len(parser.images):
            raise ClipboardError("转换结果包含无效图片标记")
        found.append(number)
        parts.append(parser.images[number - 1])
        end = match.end()
    if found != list(range(1, len(parser.images) + 1)):
        raise ClipboardError("图文转换未保留所有图片及顺序，已取消粘贴")
    if end < len(converted):
        parts.append({"type": "text", "value": converted[end:]})
    return {"kind": "parts", "parts": parts}


def linux_clipboard():
    if os.environ.get("WAYLAND_DISPLAY") and shutil.which("wl-paste"):
        types = run(["wl-paste", "--list-types"]).decode().splitlines()
        get = lambda kind: run(["wl-paste", "--no-newline", "--type", kind])
    elif os.environ.get("DISPLAY") and shutil.which("xclip"):
        types = run(["xclip", "-selection", "clipboard", "-o", "-t", "TARGETS"]).decode().splitlines()
        get = lambda kind: run(["xclip", "-selection", "clipboard", "-o", "-t", kind])
    else:
        raise ClipboardError("无法访问图形剪贴板；Wayland 需 wl-clipboard，X11 需 xclip，安装命令见 readme")
    if "text/html" in types:
        result = html_parts(get("text/html").decode("utf-8"))
        if result["kind"] == "parts":
            return result
    if "text/uri-list" in types:
        urls = [line.strip() for line in get("text/uri-list").decode("utf-8").splitlines()
                if line.strip() and not line.startswith("#")]
        if urls and all(urlparse(url).scheme == "file" and
                        Path(unquote(urlparse(url).path)).suffix.lower() in
                        (".png", ".jpg", ".jpeg", ".gif", ".webp", ".tif", ".tiff")
                        for url in urls):
            return {"kind": "parts", "parts": [image_part(image_source(url)) for url in urls]}
    images = [t for t in ("image/png", "image/jpeg", "image/gif", "image/webp", "image/tiff") if t in types]
    if images:
        if any(t in types for t in ("text/plain", "text/plain;charset=utf-8", "UTF8_STRING", "STRING")):
            raise ClipboardError("剪贴板同时提供文字与图片，但没有可还原顺序的图文格式")
        return {"kind": "parts", "parts": [image_part(get(images[0]))]}
    return {"kind": "text"}


def main():
    if sys.platform == "darwin":
        if not shutil.which("swift"):
            raise ClipboardError("需要 Swift / Xcode Command Line Tools；安装命令见 readme")
        helper = Path(__file__).with_name("org_clipboard_macos.swift")
        result = json.loads(run(["swift", str(helper)]))
        if result.get("kind") == "html":
            result = html_parts(result["value"])
    elif sys.platform.startswith("linux"):
        result = linux_clipboard()
    else:
        raise ClipboardError("仅支持 macOS 和 Linux 图形剪贴板")
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except (ClipboardError, UnicodeError, json.JSONDecodeError) as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
