import argparse
import asyncio
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from google import genai
from google.genai import types
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

SYSTEM_PROMPT = (
    "You are the Voice DJ for a Linux gaming overlay. "
    "The user will request a song, artist, genre, or mood (by audio or text). "
    "Use the kiosktunes-mcp MCP tools to search, create a short playlist "
    "(3 to 6 tracks for a mood/playlist request, or the exact track for a specific song) "
    "and start playback immediately. "
    "Reply in the user's language with ONE short sentence summarizing what started playing."
)


async def run_gemini_mcp(audio_path: str | None, prompt_text: str | None, api_key: str) -> dict:
    mcp_bin = shutil.which("kiosktunes-mcp")
    if not mcp_bin:
        venv_bin = Path(sys.executable).parent / "kiosktunes-mcp"
        mcp_bin = str(venv_bin) if venv_bin.exists() else "kiosktunes-mcp"

    server_params = StdioServerParameters(command=mcp_bin, args=[])
    client = genai.Client(api_key=api_key)

    contents: list = []
    if audio_path:
        audio_bytes = Path(audio_path).read_bytes()
        contents.append(types.Part.from_bytes(data=audio_bytes, mime_type="audio/wav"))
        contents.append("Listen to the user's music request in this audio and use kiosktunes-mcp tools to play it now.")
    elif prompt_text:
        contents.append(prompt_text)

    async with stdio_client(server_params) as (read, write):
        async with ClientSession(read, write) as session:
            await session.initialize()
            response = await client.aio.models.generate_content(
                model=os.environ.get("GEMINI_DJ_MODEL", "gemini-2.5-flash"),
                contents=contents,
                config=types.GenerateContentConfig(
                    system_instruction=SYSTEM_PROMPT,
                    temperature=0.4,
                    tools=[session],
                ),
            )
            text = (response.text or "Playlist started in KioskTunes!").strip()
            return {"ok": True, "summary": text}


def fallback_direct_play(prompt_text: str) -> dict:
    mcp_bin = shutil.which("kiosktunes-mcp")
    if not mcp_bin:
        venv_bin = Path(sys.executable).parent / "kiosktunes-mcp"
        mcp_bin = str(venv_bin) if venv_bin.exists() else None
    if not mcp_bin:
        return {"ok": False, "summary": "kiosktunes-mcp not found in Voice DJ environment."}
    try:
        proc = subprocess.run([mcp_bin, "music", "play", prompt_text], capture_output=True, text=True, timeout=45)
    except FileNotFoundError:
        return {"ok": False, "summary": "kiosktunes-mcp not found in Voice DJ environment."}
    if proc.returncode == 0:
        return {"ok": True, "summary": f"Playing via KioskTunes: {prompt_text}"}
    err = (proc.stderr or proc.stdout).strip()[:160]
    return {"ok": False, "summary": f"KioskTunes error: {err}"}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--audio", help="Path to recorded WAV audio")
    parser.add_argument("--prompt", help="Direct text music request")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()

    if not api_key:
        if args.prompt:
            result = fallback_direct_play(args.prompt)
        else:
            result = {
                "ok": False,
                "summary": "Configure GEMINI_API_KEY in System settings to use voice requests (or type a request).",
            }
        print(json.dumps(result, ensure_ascii=False))
        sys.exit(0 if result["ok"] else 1)

    try:
        result = asyncio.run(run_gemini_mcp(args.audio, args.prompt, api_key))
        print(json.dumps(result, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"ok": False, "summary": f"AI DJ error: {exc}"}, ensure_ascii=False))
        sys.exit(1)


if __name__ == "__main__":
    main()
