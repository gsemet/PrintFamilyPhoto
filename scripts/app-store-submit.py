#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["pyjwt[crypto]>=2.8"]
# ///
"""Attach an uploaded build to its App Store version, and submit it for App Review.

Usage: scripts/app-store-submit.py X.Y.Z [--whats-new TEXT] [--wait MINUTES] [--submit]

Without --submit, the version is prepared (created or renamed, build attached) but nothing is
sent to App Review. The version keeps a manual release: once approved, a person publishes it.

Credentials (never printed), first match wins:
  1. Environment: ASC_API_KEY_ID, ASC_API_ISSUER_ID and ASC_API_KEY_PATH or ASC_API_KEY_BASE64.
  2. SOPS vault .secrets/apple.sops.yaml (git-ignored; keys key_id, issuer_id, key_p8_base64).
"""

import argparse
import base64
import json
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

ROOT = pathlib.Path(__file__).resolve().parent.parent
API = "https://api.appstoreconnect.apple.com"
EDITABLE = {
    "PREPARE_FOR_SUBMISSION",
    "DEVELOPER_REJECTED",
    "REJECTED",
    "METADATA_REJECTED",
    "INVALID_BINARY",
}


def vault(key):
    path = ROOT / ".secrets/apple.sops.yaml"
    if not path.exists():
        sys.exit(f"ERROR: no credentials in the environment and no {path.relative_to(ROOT)}")
    cmd = ["sops", "-d", "--extract", f'["{key}"]', str(path)]
    return subprocess.check_output(cmd, text=True).strip()


class Client:
    def __init__(self):
        env = os.environ
        self.key_id = env.get("ASC_API_KEY_ID") or vault("key_id")
        self.issuer = env.get("ASC_API_ISSUER_ID") or vault("issuer_id")
        if env.get("ASC_API_KEY_PATH"):
            self.key = pathlib.Path(env["ASC_API_KEY_PATH"]).read_bytes()
        else:
            self.key = base64.b64decode(env.get("ASC_API_KEY_BASE64") or vault("key_p8_base64"))

    def call(self, method, path, body=None):
        now = int(time.time())
        claims = {"iss": self.issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
        token = jwt.encode(claims, self.key, algorithm="ES256", headers={"kid": self.key_id})
        request = urllib.request.Request(
            API + path,
            data=json.dumps(body).encode() if body else None,
            method=method,
            headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                raw = response.read()
        except urllib.error.HTTPError as error:
            sys.exit(f"ERROR: {method} {path}: HTTP {error.code}\n{describe(error.read())}")
        return json.loads(raw) if raw else {}

    def get(self, path, **params):
        query = urllib.parse.urlencode(params)
        return self.call("GET", f"{path}?{query}" if query else path)["data"]


def describe(raw):
    try:
        errors = json.loads(raw)["errors"]
    except (ValueError, KeyError):
        return raw.decode(errors="replace")
    lines = []
    for error in errors:
        lines.append(f"- {error.get('title')}: {error.get('detail')}")
        for related in (error.get("meta") or {}).get("associatedErrors", {}).values():
            lines += [f"  - {item.get('title')}: {item.get('detail')}" for item in related]
    return "\n".join(lines)


def ref(kind, identifier):
    return {"data": {"type": kind, "id": identifier}}


def find_app(client):
    text = (ROOT / "project.yml").read_text(encoding="utf-8")
    bundle_id = re.search(r"PRODUCT_BUNDLE_IDENTIFIER:\s*\"?([\w.]+)", text).group(1)
    apps = client.get("/v1/apps", **{"filter[bundleId]": bundle_id})
    apps = [app for app in apps if app["attributes"]["bundleId"] == bundle_id]
    if not apps:
        sys.exit(f"ERROR: no App Store Connect app for {bundle_id}")
    return apps[0]["id"]


def wait_for_build(client, app, version, minutes):
    deadline = time.time() + minutes * 60
    while True:
        builds = client.get(
            "/v1/builds",
            **{
                "filter[app]": app,
                "filter[preReleaseVersion.version]": version,
                "filter[preReleaseVersion.platform]": "IOS",
                "sort": "-uploadedDate",
                "limit": 1,
            },
        )
        state = builds[0]["attributes"]["processingState"] if builds else "NOT FOUND"
        if state == "VALID":
            print(f"Build {builds[0]['attributes']['version']} of {version} is ready.")
            return builds[0]["id"]
        if state in ("FAILED", "INVALID") or time.time() > deadline:
            sys.exit(f"ERROR: build of {version}: {state}")
        print(f"Build of {version}: {state}, waiting...", flush=True)
        time.sleep(30)


def prepare_version(client, app, version):
    versions = client.get(f"/v1/apps/{app}/appStoreVersions", **{"filter[platform]": "IOS"})
    editable = [v for v in versions if v["attributes"]["appVersionState"] in EDITABLE]
    if editable:
        current = editable[0]
        if current["attributes"]["versionString"] != version:
            data = {
                "type": "appStoreVersions",
                "id": current["id"],
                "attributes": {"versionString": version},
            }
            client.call("PATCH", f"/v1/appStoreVersions/{current['id']}", {"data": data})
            print(f"Renamed version {current['attributes']['versionString']} to {version}.")
        return current["id"], len(versions) == 1
    for existing in versions:
        if existing["attributes"]["versionString"] == version:
            sys.exit(f"ERROR: {version} is already {existing['attributes']['appVersionState']}")
    data = {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version, "releaseType": "MANUAL"},
        "relationships": {"app": ref("apps", app)},
    }
    created = client.call("POST", "/v1/appStoreVersions", {"data": data})
    print(f"Created version {version} (manual release).")
    return created["data"]["id"], False


def set_whats_new(client, version_id, text):
    path = f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations"
    for item in client.get(path):
        data = {"type": item["type"], "id": item["id"], "attributes": {"whatsNew": text}}
        client.call("PATCH", f"/v1/appStoreVersionLocalizations/{item['id']}", {"data": data})
    print("Set the What's New text.")


def submit(client, app, version_id):
    filters = {"filter[app]": app, "filter[platform]": "IOS", "filter[state]": "READY_FOR_REVIEW"}
    pending = client.get("/v1/reviewSubmissions", **filters)
    if pending:
        submission = pending[0]["id"]
    else:
        data = {
            "type": "reviewSubmissions",
            "attributes": {"platform": "IOS"},
            "relationships": {"app": ref("apps", app)},
        }
        submission = client.call("POST", "/v1/reviewSubmissions", {"data": data})["data"]["id"]
    if not client.get(f"/v1/reviewSubmissions/{submission}/items"):
        data = {
            "type": "reviewSubmissionItems",
            "relationships": {
                "reviewSubmission": ref("reviewSubmissions", submission),
                "appStoreVersion": ref("appStoreVersions", version_id),
            },
        }
        client.call("POST", "/v1/reviewSubmissionItems", {"data": data})
    data = {"type": "reviewSubmissions", "id": submission, "attributes": {"submitted": True}}
    result = client.call("PATCH", f"/v1/reviewSubmissions/{submission}", {"data": data})
    print(f"Submitted for App Review: {result['data']['attributes']['state']}.")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("version", help="released version, for example 1.0.2")
    parser.add_argument("--whats-new", help="What's New text (required except for the first version)")
    parser.add_argument("--wait", type=int, default=0, help="minutes to wait for the build")
    parser.add_argument("--submit", action="store_true", help="send the version to App Review")
    args = parser.parse_args()
    version = args.version.removeprefix("v")

    client = Client()
    app = find_app(client)
    build = wait_for_build(client, app, version, args.wait)
    version_id, first = prepare_version(client, app, version)
    if args.whats_new and not first:
        set_whats_new(client, version_id, args.whats_new)
    elif args.submit and not first:
        sys.exit("ERROR: --whats-new is required to submit an update")
    client.call(
        "PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build", ref("builds", build)
    )
    print(f"Attached the build to version {version}.")
    if args.submit:
        submit(client, app, version_id)
    else:
        print("Prepared only; pass --submit to send it to App Review.")


if __name__ == "__main__":
    main()
