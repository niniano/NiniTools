#!/usr/bin/env python3
"""디스코드 체인지로그 임베드 (Naowh 처럼: 파란 제목 = ZIP 받기 · 굵은 소제목 · 점 목록).

GitHub Actions (.github/workflows/discord-changelog.yml) 가 릴리스 ZIP 이 붙은 뒤 한 번 올린다.
- 내용: 그 태그의 NiniTools/News.lua 에서 같은 버전 카드 (게임 「새 소식」 카드와 같은 글)
  카드 제목 → 굵은 소제목 · 카드 줄 → 점 목록 · 포에버 전용 카드는 소제목 뒤 「(포에버)」 · 본섭 전용은 「(본섭)」
- 제목: 「NiniTools <버전>」 → 그 릴리스의 ZIP 바로 받기
- 웹훅: 저장소 Secret DISCORD_CHANGELOG_WEBHOOK · 없으면 DISCORD_DOWNLOAD_WEBHOOK (다운로드 임베드와 같은 채널)
- 역할 알림: 저장소 Variable DISCORD_CHANGELOG_ROLE_ID (역할 번호 · 비우면 알림 없음)
DRY_RUN=1 이면 보내지 않고 임베드만 출력. 로컬: python post_changelog_embed.py <태그> [News.lua 경로]
"""
from __future__ import annotations

import json
import os
import re
import sys
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path.cwd()   # 저장소 맨 위에서 실행
KST = timezone(timedelta(hours=9))
UA = "NiniChangelogEmbed"
REPO = os.environ.get("GITHUB_REPOSITORY") or "niniano/NiniTools"
COLOR = 0xFEF77B   # 왼쪽 줄 = NiniTools 노랑 (워드마크 「Nini」 색 · 12/04 사용자)
FLAVOR_TAG = {"forever": " (포에버)", "retail": " (본섭)"}


# ---- News.lua 읽기: NEWS 표만 잘라 Lua 로 돌림 (lupa) ----
# 줄 안에 「NT.FOREVER and "…" or "…"」 같은 식이 있어서 직접 Lua 로 계산한다 (본섭 글로 · 포에버 전용 카드는 소제목에 표시)
def _to_py(v):
    if hasattr(v, "items") and not isinstance(v, (str, bytes)):
        keys = list(v.keys())
        if keys and all(isinstance(k, (int, float)) for k in keys):
            return [_to_py(v[k]) for k in sorted(keys)]
        return {str(k): _to_py(v[k]) for k in keys}
    return v


def read_news(path: Path):
    from lupa import LuaRuntime   # pip install lupa
    src = path.read_text(encoding="utf-8")
    start = src.index("local NEWS = {")
    end = src.index("\n}\n", start) + 2
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("NT = { FOREVER = false, RETAIL = true }\n" + src[start + len("local "):end])
    return _to_py(lua.globals().NEWS)


def vkey(v):
    return tuple(int(x) for x in re.findall(r"\d+", str(v or "")))


def sections_for(news, version: str, since: str | None = None):
    """since 가 있으면 그 뒤 ~ version 까지 (따로 배포하지 않고 건너뛴 버전도 같이)."""
    out = []
    for entry in news:
        if not isinstance(entry, dict):
            continue
        v = entry.get("version")
        if v != version and not (since and vkey(since) < vkey(v) < vkey(version)):
            continue
        tag = FLAVOR_TAG.get(entry.get("flavor") or "", "")
        for card in entry.get("cards") or []:
            title = str(card.get("title") or "").strip()
            card_tag = FLAVOR_TAG.get(card.get("flavor") or "", "") or tag
            lines = [str(x).strip() for x in (card.get("lines") or []) if str(x).strip()]
            if title and lines:
                same = next((i for i, (_, t, _g, ln) in enumerate(out) if t == title and ln == lines), None)
                if same is not None:   # 본섭 · 포에버에 똑같은 카드 → 한 번만, 꼬리표 없이
                    out[same] = (title, title, "", lines)
                else:
                    out.append((title + card_tag, title, card_tag, lines))
    return [(shown, lines) for shown, _, _, lines in out]


def build_embed(version: str, sections, zip_url: str | None, day: str):
    parts = []
    for title, lines in sections:
        parts.append(f"**{title}**\n" + "\n".join(f"- {ln}" for ln in lines))
    desc = "\n\n".join(parts)
    if len(desc) > 4000:   # 디스코드 임베드 설명 한도 4096
        desc = desc[:3990].rsplit("\n", 1)[0] + "\n- …"
    embed = {
        "title": f"NiniTools {version}",
        "description": desc,
        "color": COLOR,
        "footer": {"text": f"{day} · 제목을 누르면 ZIP 받기 · 게임을 끄고 NiniTools 폴더를 통째로 교체"},
    }
    if zip_url:
        embed["url"] = zip_url
    return embed


def gh(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/vnd.github+json"})
    tok = os.environ.get("GITHUB_TOKEN")
    if tok:
        req.add_header("Authorization", f"Bearer {tok}")
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def previous_version(version: str):
    """ZIP 까지 붙어 실제로 나간 바로 앞 버전 (없거나 못 받으면 None → 이번 버전 카드만)."""
    try:
        rels = gh(f"https://api.github.com/repos/{REPO}/releases?per_page=30")
    except Exception as e:
        print(f"::warning::앞 릴리스를 못 찾음 ({e}) · 이번 버전 카드만 올림")
        return None
    tags = [r["tag_name"].lstrip("vV") for r in rels
            if not r.get("draft") and not r.get("prerelease")
            and re.fullmatch(r"[vV]?\d+(\.\d+)+", r.get("tag_name") or "")
            and any(a["name"].startswith("NiniTools_") and a["name"].endswith(".zip") for a in r.get("assets") or [])]
    tags = [t for t in tags if vkey(t) < vkey(version)]
    return max(tags, key=vkey) if tags else None


def release_info(tag: str):
    try:
        rel = gh(f"https://api.github.com/repos/{REPO}/releases/tags/{tag}")
    except Exception as e:   # 로컬 · 오프라인: 링크 없이
        print(f"::warning::릴리스 정보를 못 받음 ({e}) · 제목 링크 없이 만듦")
        return None, datetime.now(KST).strftime("%Y-%m-%d"), False
    zip_a = next((a for a in rel.get("assets") or [] if a["name"].startswith("NiniTools_") and a["name"].endswith(".zip")), None)
    try:
        day = datetime.fromisoformat(rel["published_at"].replace("Z", "+00:00")).astimezone(KST).strftime("%Y-%m-%d")
    except Exception:
        day = datetime.now(KST).strftime("%Y-%m-%d")
    return (zip_a["browser_download_url"] if zip_a else rel.get("html_url")), day, bool(rel.get("prerelease"))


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
    if not re.fullmatch(r"[vV]?\d+(\.\d+)+", tag):
        print("::error::태그를 알려 주세요 (예: v2.8.26)")
        return 1
    version = tag.lstrip("vV")
    news_path = Path(argv[2]) if len(argv) > 2 else ROOT / "NiniTools" / "News.lua"
    sections = sections_for(read_news(news_path), version, previous_version(version))
    if not sections:
        print(f"::warning::News.lua 에 {version} 카드가 없어 체인지로그를 안 올림")
        return 0
    zip_url, day, pre = release_info(tag)
    embed = build_embed(version, sections, zip_url, day)
    banner = attach_banner(embed, "changelog_ninitools.png")
    role = (os.environ.get("DISCORD_CHANGELOG_ROLE_ID") or "").strip()
    payload = {"embeds": [embed], "allowed_mentions": {"parse": []}}
    if role.isdigit():
        payload["content"] = f"<@&{role}>"
        payload["allowed_mentions"] = {"parse": [], "roles": [role]}
    print(f"NiniTools {version} · 소제목 {len(sections)}개 · 설명 {len(embed['description'])}자 · 링크 {'있음' if zip_url else '없음'}")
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
