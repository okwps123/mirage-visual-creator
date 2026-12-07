"""Validate skill entry points and local references."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SKILLS = {"SKILL.md": "mirage-visual-creator", "huniu-visual-director/SKILL.md": "huniu-visual-director"}
PENDING = {
    "references/learning-notes.md", "references/sources.json",
    "references/asset-workflows.md", "references/review-and-feedback.md",
    "assets/adap-character-reference.png",
}


def validate(root):
    errors = []
    for filename, name in SKILLS.items():
        path = root / filename
        if not path.is_file():
            errors.append(f"Missing {filename}")
            continue
        match = re.match(r"\A---\n(.*?)\n---(?:\n|$)", path.read_text(encoding="utf-8"), re.S)
        if not match:
            errors.append(f"Missing front matter: {filename}")
            continue
        fields = dict(re.findall(r"^([\w-]+):[ \t]*(.+)$", match.group(1), re.M))
        if fields.get("name") != name or not fields.get("description", "").strip(" \"'"):
            errors.append(f"Invalid metadata: {filename}")
    for path in sorted(root.rglob("*.md")):
        if ".git" in path.relative_to(root).parts:
            continue
        for target in re.findall(r"\]\(([^\s)]+)\)", path.read_text(encoding="utf-8")):
            if ":" in target or target.startswith("#"):
                continue
            resolved = (path.parent / target.split("#")[0]).resolve()
            if not resolved.is_relative_to(root) or (not resolved.exists() and resolved.relative_to(root).as_posix() not in PENDING):
                errors.append(f"Invalid reference: {path.relative_to(root)} -> {target}")
    return errors


if __name__ == "__main__":
    errors = validate(ROOT)
    if errors:
        raise SystemExit("\n".join(errors))
    print("Skill metadata and local references validated.")
