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


def test_mbrojtja():
    for h in ({}, {"Authorization": "Bearer 9999999999.abc"}, {"Authorization": "x"}):
        assert c.get("/ekipi/kerkesat", headers=h).status_code == 401
    assert c.post("/kerkesat", json=K | {"photo": base64.b64encode(b"<svg>").decode()}).status_code == 422
    assert c.post("/kerkesat", json=K | {"link": "javascript:x"}).status_code == 422
    assert c.get("/foto/..%2Fgjithcka.db").status_code == 404
    assert [c.post("/ekipi/hyrja", json={"password": "gabim"}).status_code for _ in range(9)][-1] == 429


def test_sherbimi():
    assert c.get("/health").json() == {"ok": True} and c.get("/privatesia").status_code == 200
