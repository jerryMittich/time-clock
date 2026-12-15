"""Stops the TestFlight upload early when the version in project.yml can't be uploaded.

App Store Connect closes a version for new builds once it is approved for the App Store,
and then also refuses lower versions. Run with the App Store Connect API key in
ASC_KEY_ID, ASC_ISSUER_ID and KEY_PATH:

    python3 check_version.py <bundle id> <version>

Exit 1 when the version must be raised. Problems talking to the API only print a
warning, so the upload itself still decides.
"""
import base64
import json
import os
import sys
import time
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"

# Version states after which App Store Connect accepts no new builds for that version.
CLOSED_STATES = {
    # appVersionState
    "ACCEPTED", "PENDING_DEVELOPER_RELEASE", "PROCESSING_FOR_DISTRIBUTION",
    "READY_FOR_DISTRIBUTION", "REPLACED_WITH_NEW_VERSION",
    # appStoreState (older field)
    "PENDING_APPLE_RELEASE", "PROCESSING_FOR_APP_STORE", "READY_FOR_SALE",
}


def parse(version):
    return tuple(int(part) for part in version.split("."))


def blocking_version(version, store_versions):
    """The highest closed version that is not lower than `version`, or None."""
    closed = [v["versionString"] for v in store_versions
              if v.get("appVersionState") in CLOSED_STATES or v.get("appStoreState") in CLOSED_STATES]
    blocking = [v for v in closed if parse(v) >= parse(version)]
    return max(blocking, key=parse) if blocking else None


def b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token(key_id, issuer, key_path):
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature

    header = {"alg": "ES256", "kid": key_id, "typ": "JWT"}
    now = int(time.time())
    payload = {"iss": issuer, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}
    signing_input = f"{b64(json.dumps(header).encode())}.{b64(json.dumps(payload).encode())}"
    with open(key_path, "rb") as f:
        key = serialization.load_pem_private_key(f.read(), password=None)
    r, s = decode_dss_signature(key.sign(signing_input.encode(), ec.ECDSA(hashes.SHA256())))
    return f"{signing_input}.{b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


def get(path, params, jwt):
    url = f"{API}/{path}?{urllib.parse.urlencode(params)}"
    request = urllib.request.Request(url, headers={"Authorization": f"Bearer {jwt}"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def main(bundle_id, version):
    try:
        jwt = token(os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"], os.environ["KEY_PATH"])
        apps = get("apps", {"filter[bundleId]": bundle_id}, jwt)["data"]
        if not apps:
            print(f"::warning::No app with bundle ID {bundle_id} in App Store Connect; skipping the version check.")
            return 0
        versions = get(f"apps/{apps[0]['id']}/appStoreVersions",
                       {"filter[platform]": "IOS", "limit": 200,
                        "fields[appStoreVersions]": "versionString,appStoreState,appVersionState"}, jwt)["data"]
    except Exception as error:  # noqa: BLE001 - the upload still decides
        print(f"::warning::Could not check the version with App Store Connect ({error}).")
        return 0

    blocking = blocking_version(version, [v["attributes"] for v in versions])
    if blocking:
        print(f"::error::Version {version} can't be uploaded: version {blocking} is already approved "
              f"for the App Store. Raise MARKETING_VERSION in project.yml above {blocking}.")
        return 1
    print(f"Version {version} is open for new builds.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
