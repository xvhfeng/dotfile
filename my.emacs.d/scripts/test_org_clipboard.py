import base64
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("org_clipboard", Path(__file__).with_name("org_clipboard.py"))
clipboard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(clipboard)


class ClipboardTests(unittest.TestCase):
    def test_html_preserves_image_order(self):
        image = base64.b64encode(b"image").decode()
        result = clipboard.html_parts(f'<p>前<img src="data:image/png;base64,{image}">中<img src="data:image/png;base64,{image}">后</p>')
        self.assertEqual([part["type"] for part in result["parts"]], ["text", "image", "text", "image", "text"])
        self.assertIn("前", result["parts"][0]["value"])
        self.assertIn("后", result["parts"][-1]["value"])

    def test_remote_image_is_not_downloaded(self):
        with self.assertRaises(clipboard.ClipboardError):
            clipboard.html_parts('<p>文字<img src="https://example.com/image.png"></p>')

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
