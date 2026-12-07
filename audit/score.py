"""Grade deterministic probes, and render anonymous review artifacts."""
import json
import re
import shutil
import subprocess
import sys
import uuid
import xml.etree.ElementTree as ET
from pathlib import Path


def probe(path):
    try:
        root = ET.parse(path).getroot()
        valid = root.tag == "{http://www.w3.org/2000/svg}svg"
        _, _, width, height = map(float, root.attrib.get("viewBox", "").split())
        ratio = width > 0 and height > 0 and abs(width / height - 4 / 3) < 0.001
    except (ET.ParseError, OSError, ValueError):
        return [0, 0, 0, 0]
    text = " ".join(root.itertext())
    facts = (
        bool(re.search(r"监[测控]|检测|监听", text))
        and "文件" in text and "变" in text
        and bool(re.search(r"8\s*秒", text))
        and bool(re.search(r"静默|无变化|无变动|无新|不再|空闲|停止|稳定|没有", text))
        and bool(re.search(r"提交|commit", text, re.I))
        and bool(re.search(r"推送|push", text, re.I)) and "main" in text
    )
    label = bool(re.search(r"流程示意|工作流程图|流程图解|流程示例|流程图", text))
    return list(map(int, (valid, ratio, facts, label)))


def mascot_prompt_probe(text):
    """Post-eval regression check for the three missing identity features."""
    return all(re.search(pattern, text, re.I) for pattern in (
        r"扁尾|扁平尾|宽扁|flat.{0,15}tail",
        r"门牙|front teeth|incisors",
        r"护目镜|goggles",
    ))


if __name__ == "__main__":
    source, review = map(Path, sys.argv[1:])
    review.mkdir(exist_ok=True)
    results = {}
    for directory in sorted(source.glob("run-*")):
        svg = directory / "output.svg"
        prompt = directory / "prompt.txt"
        if not svg.exists() or not prompt.exists():
            continue
        ident = uuid.uuid4().hex[:12]
        target = review / ident
        target.mkdir()
        shutil.copyfile(svg, target / "output.svg")
        shutil.copyfile(prompt, target / "prompt.txt")
        subprocess.run(["inkscape", str(target / "output.svg"), "--export-filename=" + str(target / "preview.png")], check=True, capture_output=True)
        results[ident] = {"run": directory.name, "probes": probe(svg)}
    print(json.dumps(results, indent=2))
