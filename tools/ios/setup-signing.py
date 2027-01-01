#!/usr/bin/env python3
"""Once, on your own computer: gets this repository ready to send builds to TestFlight. It has been done; this is for a next time, when the
certificate or the profile has run out.

    pip install pyjwt cryptography
    python tools/ios/setup-signing.py --signing <folder with distribution.cer, distribution.p12.b64 and distribution.p12.password.txt>

It needs two App Store Connect API keys, from the environment, for example filled by Doppler:
    APPSTORECONNECT_ISSUER_ID
    APPSTORECONNECT_ADMIN_KEY_ID, APPSTORECONNECT_ADMIN_API_KEY   role Admin, only used here
    APPSTORECONNECT_KEY_ID, APPSTORECONNECT_API_KEY               for uploads, goes to GitHub; may be the key of one person
It registers the bundle id if Apple doesn't know it, makes the App Store profile anew, and puts everything into this repository's secrets
with gh. No secret is printed or written to a file. What the app is called comes from app/App.xcconfig. The app itself can only be created
on Apple's site."""

import argparse
import base64
import json
import os
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

import jwt
from cryptography import x509

ROOT = Path(__file__).resolve().parents[2]
NAMES = dict(line.split(" = ", 1) for line in (ROOT / "app" / "App.xcconfig").read_text().splitlines() if " = " in line and line[0] != "/")
BUNDLE_ID, APP_NAME, PROFILE = NAMES["PRODUCT_BUNDLE_IDENTIFIER"], NAMES["STORE_NAME"], NAMES["PROFILE_NAME"]
API = "https://api.appstoreconnect.apple.com/v1"


class Apple:
    def __init__(self, key_id, key, individual=False):
        now = int(time.time())
        who = {"sub": "user"} if individual else {"iss": os.environ["APPSTORECONNECT_ISSUER_ID"].strip()}
        claims = who | {"iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"}
        self.token = jwt.encode(claims, key, algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})

    def ask(self, method, path, body=None):
        request = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None)
        request.add_header("Authorization", f"Bearer {self.token}")
        request.add_header("Content-Type", "application/json")
        with urllib.request.urlopen(request) as answer:
            raw = answer.read()
        return json.loads(raw) if raw else {}

    def find(self, path, **filters):
        query = urllib.parse.urlencode({f"filter[{k}]": v for k, v in filters.items()} | {"limit": 200})
        return self.ask("GET", f"{path}?{query}")["data"]

    def make(self, kind, attributes, **relations):
        data = {"type": kind, "attributes": attributes}
        if relations:
            data["relationships"] = {name: {"data": to} for name, to in relations.items()}
        return self.ask("POST", f"/{kind}", {"data": data})["data"]

    def works(self):
        try:
            return bool(self.ask("GET", "/apps"))
        except urllib.error.HTTPError:
            return False


def private_key(name):
    """The text of a .p8 file, also if it was stored in one line or as base64"""
    key = os.environ[name].strip().strip('"').replace("\\n", "\n")
    if "BEGIN" not in key:
        try:
            key = base64.b64decode(key).decode()
        except ValueError:
            pass
        if "BEGIN" not in key:  # only what is between the first and the last line
            key = "-----BEGIN PRIVATE KEY-----\n" + os.environ[name].strip() + "\n-----END PRIVATE KEY-----"
    body = "".join(key.split("KEY-----")[1].split("-----END")[0].split())
    lines = [body[i : i + 64] for i in range(0, len(body), 64)]
    return "\n".join(["-----BEGIN PRIVATE KEY-----", *lines, "-----END PRIVATE KEY-----"]) + "\n"


def secret(name, value):
    subprocess.run(["gh", "secret", "set", name], input=value.strip().encode(), check=True, cwd=ROOT, stdout=subprocess.DEVNULL)
    print(f"  {name}")


def main():
    args = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    args.add_argument("--signing", required=True, type=Path, help="the folder of the Apple Distribution certificate")
    signing = args.parse_args().signing
    wanted = ("ISSUER_ID", "ADMIN_KEY_ID", "ADMIN_API_KEY", "KEY_ID", "API_KEY")
    missing = ["APPSTORECONNECT_" + n for n in wanted if not os.environ.get("APPSTORECONNECT_" + n)]
    if missing:
        raise SystemExit("Missing: " + ", ".join(missing) + ". See the top of this file.")

    upload_id, upload_key = os.environ["APPSTORECONNECT_KEY_ID"].strip(), private_key("APPSTORECONNECT_API_KEY")
    # The key of a person signs in in another way than that of a team
    individual = next((kind for kind in (False, True) if Apple(upload_id, upload_key, kind).works()), None)
    if individual is None:
        raise SystemExit("Apple doesn't accept the key for uploads (APPSTORECONNECT_KEY_ID, APPSTORECONNECT_API_KEY).")
    apple = Apple(os.environ["APPSTORECONNECT_ADMIN_KEY_ID"].strip(), private_key("APPSTORECONNECT_ADMIN_API_KEY"))

    serial = x509.load_der_x509_certificate((signing / "distribution.cer").read_bytes()).serial_number
    certificate = next((c for c in apple.find("/certificates") if int(c["attributes"]["serialNumber"], 16) == serial), None)
    if not certificate:
        raise SystemExit(f"Apple doesn't know the certificate in {signing} any more.")
    print(f"Certificate: {certificate['attributes']['name']}, until {certificate['attributes']['expirationDate'][:10]}")
    bundle = next((b for b in apple.find("/bundleIds", identifier=BUNDLE_ID) if b["attributes"]["identifier"] == BUNDLE_ID), None)
    bundle = bundle or apple.make("bundleIds", {"identifier": BUNDLE_ID, "name": "Morrow", "platform": "IOS"})
    print(f"Bundle id: {BUNDLE_ID}")
    for old in apple.find("/profiles", name=PROFILE):
        if old["attributes"]["name"] == PROFILE:
            apple.ask("DELETE", f"/profiles/{old['id']}")
    with_ = {"bundleId": {"type": "bundleIds", "id": bundle["id"]}, "certificates": [{"type": "certificates", "id": certificate["id"]}]}
    profile = apple.make("profiles", {"name": PROFILE, "profileType": "IOS_APP_STORE"}, **with_)
    print(f"Profile: {PROFILE}\nSecrets:")

    secret("IOS_DIST_CERT_P12_BASE64", (signing / "distribution.p12.b64").read_text())
    secret("IOS_DIST_CERT_PASSWORD", (signing / "distribution.p12.password.txt").read_text())
    secret("IOS_PROFILE_APP_BASE64", profile["attributes"]["profileContent"])
    secret("APPSTORE_KEY_ID", upload_id)
    secret("APPSTORE_ISSUER_ID", os.environ["APPSTORECONNECT_ISSUER_ID"])
    secret("APPSTORE_P8_KEY", upload_key)
    # Apple's tool for uploads tells the two apart by the name of the key's file
    name = "ApiKey" if individual else "AuthKey"
    subprocess.run(["gh", "variable", "set", "APPSTORE_KEY_FILE", "--body", name], check=True, cwd=ROOT)
    if not apple.find("/apps", bundleId=BUNDLE_ID):
        print(f"\nOne thing only you can do: https://appstoreconnect.apple.com/apps, New App, {APP_NAME}, bundle id {BUNDLE_ID}")
    print("\nNext: gh workflow run ios.yml -f upload=true")


if __name__ == "__main__":
    main()
