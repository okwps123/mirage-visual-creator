import tempfile
import unittest
from pathlib import Path

from scripts.validate_skills import SKILLS, validate


class ValidationTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        for filename, name in SKILLS.items():
            path = self.root / filename
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(f"---\nname: {name}\ndescription: Test\n---\n")

    def test_valid(self):
        self.assertEqual(validate(self.root), [])

    def test_missing_secondary_skill(self):
        (self.root / "huniu-visual-director/SKILL.md").unlink()
        self.assertTrue(validate(self.root))

    def test_missing_reference(self):
        (self.root / "README.md").write_text("[missing](unknown.md)")
        self.assertTrue(validate(self.root))

    def test_known_pending_reference(self):
        (self.root / "README.md").write_text("[pending](references/sources.json)")
        self.assertEqual(validate(self.root), [])
