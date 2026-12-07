import tempfile
import unittest
from pathlib import Path

from audit.score import mascot_prompt_probe, probe


class ProbeTests(unittest.TestCase):
    def check(self, text, viewbox="0 0 1200 900"):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "output.svg"
            path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{viewbox}"><text>{text}</text></svg>', encoding="utf-8")
            return probe(path)

    def test_complete_brief(self):
        self.assertEqual(self.check("流程示意 检测文件变化 静默8秒 提交推送main"), [1, 1, 1, 1])

    def test_missing_inactivity(self):
        self.assertEqual(self.check("流程示意 检测文件变化 8秒 提交推送main"), [1, 1, 0, 1])

    def test_missing_illustration_label(self):
        self.assertEqual(self.check("检测文件变化 静默8秒 提交推送main"), [1, 1, 1, 0])

    def test_wrong_ratio(self):
        self.assertEqual(self.check("流程示意 检测文件变化 静默8秒 提交推送main", "0 0 1600 900"), [1, 0, 1, 1])

    def test_mascot_identity_regression(self):
        evidence = Path(__file__).resolve().parents[1] / "audit" / "evidence"
        failed = {"1a47117b679c", "2b7bee97cb93", "b52f5b6ac462"}
        for path in evidence.glob("*/prompt.txt"):
            with self.subTest(sample=path.parent.name):
                self.assertEqual(mascot_prompt_probe(path.read_text(encoding="utf-8")), path.parent.name not in failed)
