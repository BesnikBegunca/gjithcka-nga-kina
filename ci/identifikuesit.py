"""Regjistron Bundle ID-në e widget-it dhe ndez njoftimet (Push Notifications) te Apple Developer. Mjedisi: KID, ISS, çelësi te ~/private_keys."""
import json, os, pathlib, time, urllib.error, urllib.parse, urllib.request

import jwt

B = "com.besnikbegunca.gjithcka"
KID, ISS = os.environ["KID"], os.environ["ISS"]
KEY = (pathlib.Path.home() / f"private_keys/AuthKey_{KID}.p8").read_text()


def call(m, path, body=None):
    now = int(time.time())
    t = jwt.encode({"iss": ISS, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256", headers={"kid": KID, "typ": "JWT"})
    r = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=m, data=json.dumps(body).encode() if body else None, headers={"Authorization": f"Bearer {t}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            return json.loads(x.read() or b"{}")
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{m} {path.split('?')[0]}: {e.code} {e.read().decode()[:600]}")


for b, emri in ((B, "Gjithcka nga Kina"), (B + ".widget", "Gjithcka nga Kina Widget")):
    l = [x for x in call("GET", "/v1/bundleIds?" + urllib.parse.urlencode({"filter[identifier]": b, "limit": 50}))["data"] if x["attributes"]["identifier"] == b]
    if not l:
        l = [call("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": b, "name": emri, "platform": "IOS"}}})["data"]]
        print("U regjistrua", b)
    if b == B:
        kemi = {c["attributes"]["capabilityType"] for c in call("GET", f"/v1/bundleIds/{l[0]['id']}/bundleIdCapabilities")["data"]}
        if "PUSH_NOTIFICATIONS" not in kemi:
            call("POST", "/v1/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities", "attributes": {"capabilityType": "PUSH_NOTIFICATIONS", "settings": []}, "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": l[0]["id"]}}}}})
            print("Njoftimet u ndezën për", b)
print("Identifikuesit gati")
