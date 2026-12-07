"""Finite-domain regression properties for the skill validator and scoring probes."""
import os
import tempfile
import unittest
from itertools import combinations, permutations, product
from pathlib import Path

from audit.score import mascot_prompt_probe, probe
from scripts.validate_skills import validate


ENTRIES = {
    "SKILL.md": "mirage-visual-creator",
    "huniu-visual-director/SKILL.md": "huniu-visual-director",
}
PENDING_PATHS = (
    "references/learning-notes.md",
    "references/sources.json",
    "references/asset-workflows.md",
    "references/review-and-feedback.md",
    "assets/adap-character-reference.png",
)


def metadata(name):
    return f"---\nname: {name}\ndescription: 视觉规范\n---\n"


class RegressionProperties(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        for entry, name in ENTRIES.items():
            path = self.root / entry
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(metadata(name), encoding="utf-8")

    def test_each_entry_is_required_and_validated_independently(self):
        for entry, name in ENTRIES.items():
            path = self.root / entry
            for mutant in (None, "", metadata(name + "-copy"),
                           metadata(name).replace("视觉规范", "''"),
                           metadata(name).replace("---\n", "", 1)):
                with self.subTest(entry=entry, mutant=mutant):
                    if mutant is None:
                        path.unlink()
                    else:
                        path.write_text(mutant, encoding="utf-8")
                    errors = validate(self.root)
                    self.assertEqual(len(errors), 1)
                    self.assertIn(entry, errors[0])
                    path.write_text(metadata(name), encoding="utf-8")
                    self.assertEqual(validate(self.root), [])

    def test_link_validity_depends_on_resolved_target(self):
        for depth, relative in product(range(4), PENDING_PATHS):
            doc = self.root.joinpath(*(["notes"] * depth), "index.md")
            doc.parent.mkdir(parents=True, exist_ok=True)
            for suffix, pending in (("", True), (".bak", False)):
                target = self.root / (relative + suffix)
                link = os.path.relpath(target, doc.parent).replace(os.sep, "/")
                doc.write_text(f"[资料]({link})", encoding="utf-8")
                with self.subTest(depth=depth, target=relative + suffix):
                    self.assertEqual(bool(validate(self.root)), not pending)
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.touch()
                    self.assertEqual(validate(self.root), [])
                    target.unlink()
                    self.assertEqual(bool(validate(self.root)), not pending)
            doc.unlink()

    def test_existing_target_outside_root_is_rejected_at_every_depth(self):
        with tempfile.TemporaryDirectory(dir=self.root.parent) as sibling:
            target = Path(sibling) / "readme.md"
            target.touch()
            for depth in range(4):
                doc = self.root.joinpath(*(["notes"] * depth), "index.md")
                doc.parent.mkdir(parents=True, exist_ok=True)
                link = os.path.relpath(target, doc.parent).replace(os.sep, "/")
                doc.write_text(f"[资料]({link})", encoding="utf-8")
                with self.subTest(depth=depth):
                    self.assertEqual(len(validate(self.root)), 1)
                doc.unlink()

    def test_identity_feature_presence_is_order_and_language_independent(self):
        for wording in product(("扁尾", "flat tail"), ("门牙", "incisors"),
                               ("护目镜", "goggles")):
            for size in range(4):
                for subset in combinations(wording, size):
                    for order in permutations(subset):
                        prompt = "阿搭 " + " · ".join(order)
                        with self.subTest(prompt=prompt):
                            self.assertEqual(mascot_prompt_probe(prompt), size == 3)

    def test_archived_mascot_prompts(self):
        evidence = Path(__file__).resolve().parents[1] / "audit" / "evidence"
        failed = {"1a47117b679c", "2b7bee97cb93", "b52f5b6ac462"}
        samples = sorted(evidence.glob("*/prompt.txt"))
        self.assertEqual(len(samples), 9)
        rejected = {p.parent.name for p in samples if not mascot_prompt_probe(p.read_text(encoding="utf-8"))}
        self.assertEqual(rejected, failed)

    def test_independent_svg_checks_under_scaling_and_omission(self):
        path = self.root / "output.svg"
        for scale, aspect, idle, label in product(
            (1, 11, 300), ((4, 3), (3, 4), (16, 9)), ("静默", ""), ("流程示意", "")
        ):
            w, h = (side * scale for side in aspect)
            text = f"{label} 检测文件变化 {idle}8秒 提交并推送到main"
            path.write_text(
                f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}">'
                f'<text>{text}</text></svg>', encoding="utf-8"
            )
            with self.subTest(scale=scale, aspect=aspect, idle=idle, label=label):
                self.assertEqual(probe(path), [1, int(aspect == (4, 3)), int(bool(idle)), int(bool(label))])
