"""Checks that a Google AI Studio (Gemini) API key works before it is stored in Firebase.

Usage (PowerShell, from the repository folder; the key is never shown or saved):
  $k = Read-Host "Gemini key" -AsSecureString
  $env:GEMINI_API_KEY = [System.Net.NetworkCredential]::new("", $k).Password
  python tools\\test_gemini_key.py
  Remove-Item Env:GEMINI_API_KEY

Optional: --model <name> (the Cloud Functions use gemini-3.5-flash-lite by default).
"""
import argparse
import json
import os
import sys
import urllib.error
import urllib.request

API = "https://generativelanguage.googleapis.com/v1beta"


def call(url, key, body=None):
    req = urllib.request.Request(
        url,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Content-Type": "application/json", "x-goog-api-key": key},
        method="POST" if body is not None else "GET",
    )
    with urllib.request.urlopen(req, timeout=30) as res:
        return json.load(res)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--model", default="gemini-3.5-flash-lite")
    args = parser.parse_args()

    key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not key:
        sys.exit("GEMINI_API_KEY is not set. See the usage at the top of this file.")

    body = {
        "contents": [{"role": "user", "parts": [{"text": "Reply with the single word: ok"}]}],
        "generationConfig": {"maxOutputTokens": 256},
    }
    if "2.5" in args.model:
        body["generationConfig"]["thinkingConfig"] = {"thinkingBudget": 0}
    try:
        data = call(f"{API}/models/{args.model}:generateContent", key, body)
        text = "".join(p.get("text", "") for p in data["candidates"][0]["content"]["parts"]).strip()
        print(f"OK: the key works with {args.model}. Reply: {text!r}")
    except urllib.error.HTTPError as e:
        try:
            err = json.load(e).get("error", {})
        except ValueError:
            err = {}
        print(f"FAILED: HTTP {e.code}, status={err.get('status')}")
        print(f"Message: {err.get('message')}")
        if e.code in (400, 401, 403):
            print("Meaning: the key is wrong or not allowed. Copy it again from aistudio.google.com (API keys).")
        elif e.code == 404:
            print("Meaning: this model name is not available to your key. Models that are:")
            try:
                models = call(f"{API}/models?pageSize=200", key).get("models", [])
                for m in models:
                    if "generateContent" in m.get("supportedGenerationMethods", []):
                        print("  ", m["name"].removeprefix("models/"))
            except urllib.error.HTTPError:
                pass
            print("Run again with --model <name>, and put GEMINI_MODEL=<name> in havapaw/functions/.env")
        elif e.code == 429:
            print("Meaning: free-tier limit reached. Wait a minute (or until tomorrow for the daily limit).")
        sys.exit(1)


if __name__ == "__main__":
    main()
