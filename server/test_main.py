import base64, os, tempfile

os.environ["DATA"] = tempfile.mkdtemp()
os.environ["EKIPI_FJALEKALIMI"] = "vetem-per-teste"
from fastapi.testclient import TestClient
import main

c = TestClient(main.app)
JPG = base64.b64encode(b"\xff\xd8\xff" + b"0" * 50).decode()
K = dict(title="Kolltuk bouclé", qty=1, name="Klient Prove", phone="044000000", city="Prishtinë", photo=JPG)


def ekip():
    return {"Authorization": "Bearer " + c.post("/ekipi/hyrja", json={"password": "vetem-per-teste"}).json()["token"]}


def test_rrjedha_e_plote():
    r = c.post("/kerkesat", json=K).json()
    nr, t = r["nr"], {"X-Token": r["token"]}
    assert nr > 1000 and c.get(r["photo"]).status_code == 200
    assert c.get(f"/kerkesat/{nr}").status_code == 404
    e = ekip()
    assert c.patch(f"/ekipi/kerkesat/{nr}", json={"status": "searching"}, headers=e).status_code == 200
    assert c.patch(f"/ekipi/kerkesat/{nr}", json={"status": "paid"}, headers=e).status_code == 409
    o = {"offers": [{"price": 12600, "supplier": "Emri sekret"}, {"price": 11800}], "transport": 4200, "customs": 3300}
    assert c.put(f"/ekipi/kerkesat/{nr}/oferta", json=o, headers=e).json()["status"] == "offered"
    v = c.get(f"/kerkesat/{nr}", headers=t)
    assert "sekret" not in v.text and len(v.json()["offers"]) == 2
    assert c.post(f"/kerkesat/{nr}/prano", json={"i": 7}, headers=t).status_code == 422
    assert c.post(f"/kerkesat/{nr}/prano", json={"i": 1}, headers=t).json()["chosen"] == 1
    assert c.post(f"/kerkesat/{nr}/prano", json={"i": 0}, headers=t).status_code == 409
    assert c.put(f"/ekipi/kerkesat/{nr}/oferta", json=o, headers=e).status_code == 409
    for s in ("paid", "depot", "transit"):
        assert c.patch(f"/ekipi/kerkesat/{nr}", json={"status": s, "depot_photo": JPG if s == "depot" else None}, headers=e).status_code == 200
    assert c.delete(f"/kerkesat/{nr}", headers=t).status_code == 409
    d = c.patch(f"/ekipi/kerkesat/{nr}", json={"status": "depot"}, headers=e).json()
    assert "transit" not in d["dates"] and d["depot_photo"]
    c.patch(f"/ekipi/kerkesat/{nr}", json={"status": "delivered"}, headers=e)
    assert c.delete(f"/kerkesat/{nr}", headers=t).status_code == 200
    assert c.get(r["photo"]).status_code == 404 and c.get(f"/kerkesat/{nr}", headers=t).status_code == 404


def test_produktet_dhe_kontakti():
    e = ekip()
    assert len(c.get("/dyqani").json()["produktet"]) == 5
    assert c.post("/ekipi/produktet", json={"emri": "Pa foto"}, headers=e).status_code == 422
    p = c.post("/ekipi/produktet", json={"emri": "Llambë", "cmimi": 4500, "foto_re": JPG}, headers=e).json()
    r = c.post("/kerkesat", json=K | {"photo": None, "catalog": p["id"]}).json()
    assert r["photo"].startswith("/foto/") and r["photo"] != p["foto"]
    assert c.put(f"/ekipi/produktet/{p['id']}", json={"emri": "Llambë e re", "aktiv": False}, headers=e).json()["foto"] == p["foto"]
    assert len(c.get("/dyqani").json()["produktet"]) == 5 and len(c.get("/ekipi/produktet", headers=e).json()) == 6
    assert c.delete(f"/ekipi/produktet/{p['id']}", headers=e).status_code == 200
    assert c.get(p["foto"]).status_code == 404 and c.get(r["photo"]).status_code == 200
    assert c.put("/ekipi/kontakti", json={"telefoni": "+383 44 111 222", "instagram": "prove.ks"}, headers=e).status_code == 200
    assert c.get("/dyqani").json()["telefoni"] == "+38344111222"
    assert c.put("/ekipi/kontakti", json={"telefoni": "x", "instagram": "a/b"}, headers=e).status_code == 422


def test_ekipi_shton_kerkese():
    e = ekip()
    r = c.post("/ekipi/kerkesat", json=K, headers=e).json()
    assert "token" not in r
    nr = r["nr"]
    c.put(f"/ekipi/kerkesat/{nr}/shenimi", json={"text": "vetëm për ne"}, headers=e)
    c.put(f"/ekipi/kerkesat/{nr}/oferta", json={"offers": [{"price": 100}], "transport": 0, "customs": 0}, headers=e)
    assert c.delete(f"/ekipi/kerkesat/{nr}", headers=e).status_code == 409
    assert c.post(f"/ekipi/kerkesat/{nr}/prano", json={"i": 0}, headers=e).json()["status"] == "accepted"
    c.patch(f"/ekipi/kerkesat/{nr}", json={"status": "cancelled"}, headers=e)
    assert c.delete(f"/ekipi/kerkesat/{nr}", headers=e).status_code == 200
    k = c.post("/kerkesat", json=K).json()
    c.put(f"/ekipi/kerkesat/{k['nr']}/shenimi", json={"text": "sekret"}, headers=e)
    assert "sekret" not in c.get(f"/kerkesat/{k['nr']}", headers={"X-Token": k["token"]}).text


def test_fjalekalimi():
    e = ekip()
    f = lambda a, b: c.post("/ekipi/fjalekalimi", json={"vjetri": a, "riu": b}, headers=e)
    assert f("gabim", "krejt-i-ri-123").status_code == 422 and f("vetem-per-teste", "shkurt").status_code == 422
    n = f("vetem-per-teste", "krejt-i-ri-123").json()["token"]
    assert c.get("/ekipi/kerkesat", headers=e).status_code == 401
    e = {"Authorization": "Bearer " + n}
    assert c.get("/ekipi/kerkesat", headers=e).status_code == 200
    main.nise()  # Rindezja nuk e kthen fjalëkalimin e vjetër.
    assert main.fj_sakte("krejt-i-ri-123")
    main._hits.clear()
    assert f("krejt-i-ri-123", "vetem-per-teste").status_code == 200


def test_mbrojtja():
    main._hits.clear()
    for h in ({}, {"Authorization": "Bearer 9999999999.abc"}, {"Authorization": "x"}):
        assert c.get("/ekipi/kerkesat", headers=h).status_code == 401
    assert c.post("/kerkesat", json=K | {"photo": base64.b64encode(b"<svg>").decode()}).status_code == 422
    assert c.post("/kerkesat", json=K | {"link": "javascript:x"}).status_code == 422
    assert c.get("/foto/..%2Fgjithcka.db").status_code == 404
    assert [c.post("/ekipi/hyrja", json={"password": "gabim"}).status_code for _ in range(9)][-1] == 429


def test_krejt_ekipi_kerkon_hyrje():
    for r in main.app.routes:
        if r.path.startswith("/ekipi/") and r.path != "/ekipi/hyrja":
            for m in r.methods - {"HEAD"}:
                assert c.request(m, r.path.replace("{nr}", "1").replace("{pid}", "1"), json={}).status_code == 401, r.path


def test_sherbimi():
    assert c.get("/health").json() == {"ok": True} and c.get("/privatesia").status_code == 200
