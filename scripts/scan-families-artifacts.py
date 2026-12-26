"""Offline screening of Families archives. Report categories and counts only."""
import base64
from collections import Counter
import json
from pathlib import Path
import re
import sys
from zipfile import ZipFile

PATTERNS = {
    "supabase_secret": rb"sb_secret_[\w-]{18,}",
    "google_api": rb"AIza[0-9A-Za-z_-]{35}",
    "private_block": rb"-----BEGIN (?:RSA |OPENSSH |EC |DSA |ENCRYPTED )?PRIVATE KEY-----",
    "oauth_secret": rb"GOCSPX-[A-Za-z0-9_-]{18,}",
    "provider_token": rb"(?:sk-(?:live-|proj-)?[A-Za-z0-9_-]{25,}|gh[pousr]_[a-zA-Z0-9]{36}|AKIA[A-Z0-9]{16})",
    "private_uri": rb"postgres(?:ql)?://[^\s:/]{1,100}:[^\s@]{1,100}@",
}
PRIVATE_FILE = re.compile(
    r"(?:^|/)(?:\.env(?:\..+)?|key\.properties|google-services\.json|.*\.(?:p12|jks|keystore|pem))$",
    re.I,
)
JWT = re.compile(rb"eyJ[\w-]{8,}\.(eyJ[\w-]{8,})\.[\w-]{16,}")


def inspect_archive(path):
    counts = Counter()
    with ZipFile(path) as archive:
        for entry in archive.infolist():
            if PRIVATE_FILE.search(entry.filename):
                counts["private_filename"] += 1
            data = archive.read(entry)
            for category, pattern in PATTERNS.items():
                if re.search(pattern, data):
                    counts[category] += 1
            for encoded in JWT.findall(data):
                try:
                    payload = json.loads(base64.urlsafe_b64decode(
                        encoded + b"=" * (-len(encoded) % 4)))
                    if not isinstance(payload, dict) or payload.get("role") != "anon":
                        counts["non_anon_jwt"] += 1
                except ValueError:
                    counts["ambiguous_jwt"] += 1
        return len(archive.infolist()), counts


if __name__ == "__main__":
    if not sys.argv[1:]:
        raise SystemExit("Provide APK or AAB paths")
    failed = False
    for name in sys.argv[1:]:
        size, findings = inspect_archive(name)
        print(Path(name).suffix, "entries", size, "findings", sum(findings.values()),
              dict(findings))
        failed |= bool(findings)
    sys.exit(int(failed))
