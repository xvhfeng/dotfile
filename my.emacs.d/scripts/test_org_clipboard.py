import base64
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import MagicMock, patch

spec = importlib.util.spec_from_file_location("org_clipboard", Path(__file__).with_name("org_clipboard.py"))
clipboard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(clipboard)


class ClipboardTests(unittest.TestCase):
    def test_html_table_without_images_converts_to_org(self):
        result = clipboard.html_parts('<p>说明</p><table><tr><th>姓名</th><th>分数</th></tr><tr><td>甲</td><td>90</td></tr></table>')
        self.assertEqual(result["kind"], "parts")
        self.assertIn("| 姓名 | 分数 |", result["parts"][0]["value"])
        self.assertIn("| 甲", result["parts"][0]["value"])

    def test_image_inside_table_keeps_org_table_and_image(self):
        image = base64.b64encode(b"image").decode()
        result = clipboard.html_parts(f'<table><tr><td>甲</td><td><img src="data:image/png;base64,{image}"></td></tr></table>')
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text"])
        self.assertIn("| 甲", result["parts"][0]["value"])

    def test_merged_or_nested_tables_report_warning(self):
        result = clipboard.html_parts('<table><tr><td rowspan="2">甲</td></tr><tr><td>乙</td></tr></table>')
        self.assertTrue(result.get("warnings"))

    def test_wayland_html_without_image_is_converted(self):
        with patch.dict(clipboard.os.environ, {"WAYLAND_DISPLAY": "wayland-0"}, clear=True), \
             patch.object(clipboard.shutil, "which", return_value="/bin/tool"), \
             patch.object(clipboard, "run", side_effect=[b"text/html\n", b"<table><tr><td>A</td></tr></table>", b"| A |\n"]):
            result = clipboard.linux_clipboard()
            self.assertEqual(result["parts"][0]["value"], "| A |\n")

    def test_x11_html_without_image_is_converted(self):
        with patch.dict(clipboard.os.environ, {"DISPLAY": ":0"}, clear=True), \
             patch.object(clipboard.shutil, "which", return_value="/bin/tool"), \
             patch.object(clipboard, "run", side_effect=[b"text/html\n", b"<table><tr><td>A</td></tr></table>", b"| A |\n"]):
            result = clipboard.linux_clipboard()
            self.assertEqual(result["parts"][0]["value"], "| A |\n")

    def test_html_preserves_image_order(self):
        image = base64.b64encode(b"image").decode()
        result = clipboard.html_parts(f'<p>前<img src="data:image/png;base64,{image}">中<img src="data:image/png;base64,{image}">后</p>')
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text", "image", "text"])
        self.assertIn("前", result["parts"][0]["value"])
        self.assertIn("后", result["parts"][-1]["value"])

    def test_linked_html_image_preserves_order_without_broken_link(self):
        image = base64.b64encode(b"image").decode()
        result = clipboard.html_parts(
            f'<p>前<a href="https://example.com/page"><img src="data:image/png;base64,{image}"></a>'
            f'中<img src="data:image/png;base64,{image}">后</p>')
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text", "image", "text"])
        self.assertIn("前", result["parts"][0]["value"])
        self.assertIn("中", result["parts"][2]["value"])
        self.assertNotIn("example.com/page", "".join(part["value"] for part in result["parts"] if part["type"] == "text"))

    def test_linked_html_image_with_label_text_keeps_text_and_image(self):
        image = base64.b64encode(b"image").decode()
        result = clipboard.html_parts(
            f'<a href="https://example.com/page">说明 <img src="data:image/png;base64,{image}"> 后文</a>')
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text"])
        self.assertIn("说明", result["parts"][0]["value"])
        self.assertIn("后文", result["parts"][2]["value"])

    def test_remote_image_is_downloaded_in_order(self):
        with patch.object(clipboard, "download_image", return_value=b"image") as download:
            result = clipboard.html_parts('<p>前<img src="https://example.com/image.png">后</p>')
        download.assert_called_once_with("https://example.com/image.png")
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text"])
        self.assertEqual(base64.b64decode(result["parts"][1]["value"]), b"image")

    def test_relative_image_resolves_against_html_base(self):
        with patch.object(clipboard, "download_image", return_value=b"image") as download:
            clipboard.html_parts('<base href="https://example.com/a/"><img src="../image.png">')
        download.assert_called_once_with("https://example.com/image.png")

    def test_failed_remote_image_cancels_conversion(self):
        with patch.object(clipboard, "download_image", side_effect=clipboard.ClipboardError("下载失败")):
            with self.assertRaisesRegex(clipboard.ClipboardError, "下载失败"):
                clipboard.html_parts('<p>文字<img src="https://example.com/image.png"></p>')

    def test_direct_image_url_returns_an_image_part(self):
        with patch.object(clipboard, "download_image", return_value=b"image") as download:
            result = clipboard.url_parts("https://example.com/photo.png")
        download.assert_called_once_with("https://example.com/photo.png")
        self.assertEqual(base64.b64decode(result["parts"][0]["value"]), b"image")

    def test_direct_url_rejects_non_http_schemes(self):
        with self.assertRaises(clipboard.ClipboardError):
            clipboard.url_parts("file:///tmp/photo.png")

    def test_download_limits_size_and_uses_timeout(self):
        response = MagicMock()
        response.geturl.return_value = "https://example.com/image.png"
        response.read.return_value = b"image"
        with patch.object(clipboard, "urlopen") as opener:
            opener.return_value.__enter__.return_value = response
            self.assertEqual(clipboard.download_image("https://example.com/image.png"), b"image")
            self.assertEqual(opener.call_args.kwargs["timeout"], clipboard.IMAGE_TIMEOUT_SECONDS)
            response.read.assert_called_once_with(clipboard.MAX_IMAGE_BYTES + 1)

    def test_oversized_download_is_rejected(self):
        response = MagicMock()
        response.geturl.return_value = "https://example.com/image.png"
        response.read.return_value = b"x" * 6
        with patch.object(clipboard, "MAX_IMAGE_BYTES", 5), patch.object(clipboard, "urlopen") as opener:
            opener.return_value.__enter__.return_value = response
            with self.assertRaisesRegex(clipboard.ClipboardError, "超过"):
                clipboard.download_image("https://example.com/image.png")

    def test_wayland_image(self):
        with patch.dict(clipboard.os.environ, {"WAYLAND_DISPLAY": "wayland-0"}, clear=True), \
             patch.object(clipboard.shutil, "which", return_value="/bin/wl-paste"), \
             patch.object(clipboard, "run", side_effect=[b"image/png\n", b"image"]):
            self.assertEqual(clipboard.linux_clipboard()["parts"][0]["value"], base64.b64encode(b"image").decode())

    def test_x11_ambiguous_text_and_image_is_rejected(self):
        with patch.dict(clipboard.os.environ, {"DISPLAY": ":0"}, clear=True), \
             patch.object(clipboard.shutil, "which", return_value="/bin/xclip"), \
             patch.object(clipboard, "run", return_value=b"image/png\nUTF8_STRING\n"):
            with self.assertRaises(clipboard.ClipboardError):
                clipboard.linux_clipboard()


if __name__ == "__main__":
    unittest.main()
