#!/usr/bin/env python3
"""디스코드 체인지로그 임베드 · NiniAnalyzer_Public (BLUE) 판.

NiniTools 판(post_changelog_embed.py)과 같은 모양: 파란 제목 「NiniAnalyzer_Public <버전>」 = 설치 파일 받기 · 점 목록.
- 내용: BLUE 저장소 그 태그의 live/public_onboarding.py WHATS_NEW (프로그램 「새 소식」 카드와 같은 글)
  (제목, 설명) 하나 → 「- **제목** 설명」 한 줄
- BLUE 저장소 .github/workflows/discord-changelog.yml 이 BLUE 를 그 태그로, 이 스크립트를 NiniTools 에서 받아 돌림
- 웹훅: BLUE 저장소 Secret DISCORD_CHANGELOG_WEBHOOK · 없으면 DISCORD_DOWNLOAD_WEBHOOK · 역할 알림 Variable DISCORD_CHANGELOG_ROLE_ID (선택)
DRY_RUN=1 이면 보내지 않고 출력. 사용: python post_blue_changelog_embed.py <태그> <BLUE 폴더>
"""
from __future__ import annotations

import ast
import json
import os
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

KST = timezone(timedelta(hours=9))
UA = "NiniChangelogEmbed"
REPO = os.environ.get("GITHUB_REPOSITORY") or "niniano/NiniAnalyzer-BLUE"
COLOR = 0x5AB2F6   # 왼쪽 줄 = NiniAnalyzer 파랑 (워드마크 「Nini」 색 · BRAND.txt · 12/04 사용자)


def read_whats_new(blue: Path):
    tree = ast.parse((blue / "live" / "public_onboarding.py").read_text(encoding="utf-8"))
    for node in tree.body:
        target = node.target if isinstance(node, ast.AnnAssign) else (node.targets[0] if isinstance(node, ast.Assign) else None)
        if isinstance(target, ast.Name) and target.id == "WHATS_NEW" and node.value is not None:
            return ast.literal_eval(node.value)
    raise ValueError("WHATS_NEW 를 못 찾음")


def gh(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/vnd.github+json"})
    tok = os.environ.get("GITHUB_TOKEN")
    if tok:
        req.add_header("Authorization", f"Bearer {tok}")
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def release_info(tag: str):
    try:
        rel = gh(f"https://api.github.com/repos/{REPO}/releases/tags/{tag}")
    except Exception as e:
        print(f"::warning::릴리스 정보를 못 받음 ({e}) · 링크 없이 만듦")
        return None, None, datetime.now(KST).strftime("%Y-%m-%d"), False
    def url(suffix):
        a = next((a for a in rel.get("assets") or [] if a["name"].endswith(suffix)), None)
        return a["browser_download_url"] if a else None
    try:
        day = datetime.fromisoformat(rel["published_at"].replace("Z", "+00:00")).astimezone(KST).strftime("%Y-%m-%d")
    except Exception:
        day = datetime.now(KST).strftime("%Y-%m-%d")
    # 12/04 사용자 「설치 파일은 이름 누르면 되네 · 설치 없이 쓰기를 없애자」 → 본문 링크 없음 · 제목 = 설치 파일
    return url("_Setup_Windows_x64.exe") or rel.get("html_url"), None, day, bool(rel.get("prerelease"))


def build_embed(version, items, setup_url, exe_url, day):
    lines = [f"- **{t}** {d}" for t, d in items]
    desc = "\n".join(lines)
    if len(desc) > 4000:
        desc = desc[:3990].rsplit("\n", 1)[0] + "\n- …"
    embed = {
        "title": f"NiniAnalyzer_Public {version}",
        "description": desc,
        "color": COLOR,
        "footer": {"text": f"{day} · 제목을 누르면 설치 파일 받기 · 새 설치 파일로 덮어 설치 (기록 · 설정 그대로)"},
    }
    if setup_url:
        embed["url"] = setup_url
    return embed


def attach_banner(embed: dict, name: str):
    """12/04 사용자 「디코에 워드마크 빠졌엉」 → 그 제품 워드마크를 아래 그림으로 붙임 · 12/07 「너무 커」 → 1200x150 얇은 띠 · 글자 0.62배."""
    p = Path(__file__).resolve().parent / name
    if not p.is_file():
        print(f"::warning::워드마크 그림 {name} 없음 · 그림 없이 올림")
        return None
    embed["image"] = {"url": f"attachment://{name}"}
    return (name, p.read_bytes())


def encode_payload(payload: dict, banner):
    if not banner:
        return json.dumps(payload, ensure_ascii=False).encode("utf-8"), "application/json"
    import uuid
    boundary = "----nini" + uuid.uuid4().hex
    out = bytearray()
    def part(headers: str, data: bytes):
        out.extend(f"--{boundary}\r\n{headers}\r\n\r\n".encode())
        out.extend(data)
        out.extend(b"\r\n")
    part('Content-Disposition: form-data; name="payload_json"\r\nContent-Type: application/json',
         json.dumps(payload, ensure_ascii=False).encode("utf-8"))
    part(f'Content-Disposition: form-data; name="files[0]"; filename="{banner[0]}"\r\nContent-Type: image/png', banner[1])
    out.extend(f"--{boundary}--\r\n".encode())
    return bytes(out), f"multipart/form-data; boundary={boundary}"


def main(argv) -> int:
    tag = (argv[1] if len(argv) > 1 else os.environ.get("RELEASE_TAG") or "").strip()
    blue = Path(argv[2]) if len(argv) > 2 else Path.cwd()
    if not re.fullmatch(r"[vV]?\d+(\.\d+)+", tag):
        print("::error::태그를 알려 주세요 (예: v1.0.32)")
        return 1
    version = tag.lstrip("vV")
    items = next((list(v) for ver, v in read_whats_new(blue) if ver == version), [])
    if not items:
        print(f"::warning::WHATS_NEW 에 {version} 이 없어 체인지로그를 안 올림")
        return 0
    setup_url, exe_url, day, pre = release_info(tag)
    embed = build_embed(version, items, setup_url, exe_url, day)
    banner = attach_banner(embed, "changelog_analyzer.png")
    role = (os.environ.get("DISCORD_CHANGELOG_ROLE_ID") or "").strip()
    payload = {"embeds": [embed], "allowed_mentions": {"parse": []}}
    if role.isdigit():
        payload["content"] = f"<@&{role}>"
        payload["allowed_mentions"] = {"parse": [], "roles": [role]}
    print(f"NiniAnalyzer_Public {version} · 항목 {len(items)}개 · 설명 {len(embed['description'])}자 · 링크 {'있음' if setup_url else '없음'}")
    if os.environ.get("DRY_RUN") == "1":
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return 0
    if pre:
        print("시험판(prerelease) 이라 체인지로그를 안 올림")
        return 0
    # 체인지로그 전용 웹훅이 없으면 고정 「다운로드」 임베드 웹훅(같은 채널)을 씀 (사용자 12/01 「기존꺼 이미 있는디」)
    hook = (os.environ.get("DISCORD_CHANGELOG_WEBHOOK") or os.environ.get("DISCORD_DOWNLOAD_WEBHOOK") or "").strip()
    if not hook:
        print("::notice::Secret DISCORD_CHANGELOG_WEBHOOK · DISCORD_DOWNLOAD_WEBHOOK 이 없어 체인지로그를 안 올림")
        return 0
    if not hook.startswith(("https://discord.com/api/webhooks/", "https://discordapp.com/api/webhooks/")):
        print("::error::DISCORD_CHANGELOG_WEBHOOK 이 디스코드 웹훅 주소가 아닙니다.")
        return 1
    body, ctype = encode_payload(payload, banner)
    req = urllib.request.Request(hook.split("?")[0] + "?wait=true", data=body,
                                 headers={"Content-Type": ctype, "User-Agent": UA}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            msg = json.load(r)
        print(f"올림: 메시지 {msg.get('id')}")
        return 0
    except urllib.error.HTTPError as e:
        print(f"::error::디스코드 응답 {e.code}: {e.read().decode('utf-8', 'replace')[:300]}")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
