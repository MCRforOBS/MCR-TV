"""Writes the App Store Connect key from the ASC_KEY_P8 secret to a file,
whatever pasting did to its line breaks. Never prints any of it."""
import base64
import os
import re
import sys

raw = os.environ["ASC_KEY_P8"].strip()
if "PRIVATE KEY" not in raw:
    try:
        raw = base64.b64decode(raw).decode()
    except ValueError:
        pass
raw = raw.replace("\u2014", "-----").replace("\u2013", "--")
body = re.sub(r"-+\s*(BEGIN|END)\s+PRIVATE\s+KEY\s*-+", "", raw, flags=re.I)
body = re.sub(r"[^A-Za-z0-9+/=]", "", body)
if len(body) < 100:
    sys.exit("ASC_KEY_P8 doesn't look like an App Store Connect .p8 key.")
lines = [body[i : i + 64] for i in range(0, len(body), 64)]
fd = os.open(sys.argv[1], os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f:
    f.write("-----BEGIN PRIVATE KEY-----\n" + "\n".join(lines) + "\n-----END PRIVATE KEY-----\n")
