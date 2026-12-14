# Checks that your OpenAI key works for the same model the Virtual Vet function uses.
# Nothing is sent to Firebase. The key is read from an environment variable and never printed.
#
#   PowerShell:   $env:OPENAI_API_KEY = "sk-..."
#                 python tools\test_openai_key.py
#                 Remove-Item Env:OPENAI_API_KEY        (clear it afterwards)
#
# Optional: python tools\test_openai_key.py gpt-4o-mini   (test another model)
import json
import os
import sys
import urllib.error
import urllib.request

MODEL = sys.argv[1] if len(sys.argv) > 1 else "gpt-4o"  # same model as functions/index.js
key = os.environ.get("OPENAI_API_KEY", "").strip()
if not key:
    raise SystemExit("OPENAI_API_KEY is not set in this PowerShell window.")

body = json.dumps({"model": MODEL, "max_tokens": 5,
                   "messages": [{"role": "user", "content": "Say OK"}]}).encode()
req = urllib.request.Request("https://api.openai.com/v1/chat/completions", data=body,
                             headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"})
HINTS = {
    401: "The key is wrong, revoked or has extra characters or spaces. Create a new key and reset the Firebase secret.",
    403: "The key's project or account has no access to this model or region.",
    404: "The model name is not available to this key. Try another model, e.g. gpt-4o-mini.",
    429: "Rate limit or no credit left. If the message says insufficient_quota, add credit on the OpenAI billing page "
         "(a ChatGPT subscription does not cover the API).",
}
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        data = json.load(r)
        print(f"OK ({r.status}). Model {data.get('model')} replied: {data['choices'][0]['message']['content']!r}")
        print("The key and model work. If the app still fails, the Firebase secret holds a different value or "
              "the function was not redeployed after changing it.")
except urllib.error.HTTPError as e:
    detail = {}
    try:
        detail = json.load(e).get("error", {})
    except Exception:
        pass
    print(f"FAILED: HTTP {e.code}, type={detail.get('type')}, code={detail.get('code')}")
    print(f"Message: {detail.get('message')}")
    print("Meaning:", HINTS.get(e.code, "See the message above."))
except Exception as e:
    print("FAILED before reaching OpenAI:", e)
