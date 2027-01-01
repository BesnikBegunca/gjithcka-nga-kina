import base64, json, os, re, tempfile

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


def test_kodi_dhe_pajisja():
    main._hits.clear()
    e = ekip()
    p = {"pajisja_id": "f" * 32, "pajisja": "iPhone 15 Pro, iOS 26", "emri": "Klient", "mbiemri": "Prove"}
    a, b = (c.post("/kerkesat", json=K | p).json() for _ in range(2))
    assert a["kodi"] != b["kodi"] and "klienti" not in a and "pajisja" not in a
    l = {x["nr"]: x for x in c.get("/ekipi/kerkesat", headers=e).json()}
    assert l[a["nr"]]["klienti"] == l[b["nr"]]["klienti"] != "" and l[a["nr"]]["pajisja"] == "iPhone 15 Pro, iOS 26"
    assert "f" * 32 not in str(l)
    for t in (a["kodi"], a["kodi"].lower(), a["kodi"].replace("-", ""), a["kodi"][3:].replace("-", " ")):
        g = c.get("/gjurmo/" + t)
        assert g.json()["nr"] == a["nr"]
    assert "Prove" not in g.text and "044" not in g.text and "offers" not in g.text
    assert c.get("/gjurmo/GK-2222-2222").status_code == 404
    c.delete(f"/kerkesat/{a['nr']}", headers={"X-Token": a["token"]})
    assert c.get("/gjurmo/" + a["kodi"]).status_code == 404
    assert [c.get("/gjurmo/ABCD").status_code for _ in range(45)][-1] == 429


def test_njoftimet(monkeypatch):
    main._hits.clear()
    dal = []
    pergj = {}

    def dergo(token, p, live=False):
        dal.append((token, p, live))
        return pergj.get(token, (200, ""))

    n = main.Njoftimet(main.db, main.lock, dergo)
    n._shto = lambda f, *a: f(*a)
    monkeypatch.setattr(main, "njoftimet", n)
    e = ekip()
    tel, start, ekipa, kartat = "a" * 64, "b" * 80, "c" * 64, "d" * 90
    assert c.post("/pajisja", json={"token": ekipa}, headers=e).json()["ekipi"] is True
    k = c.post("/kerkesat", json=K).json()
    nr, kl = k["nr"], {"nr": k["nr"], "celesi": k["token"]}
    assert dal[-1][0] == ekipa and "Kërkesë e re" in dal[-1][1]["aps"]["alert"]["title"]
    assert c.post("/pajisja", json={"token": tel, "fillimi": start, "kerkesat": [kl, {"nr": nr, "celesi": "gabim"}]}).json()["kerkesat"] == [nr]
    assert c.post("/pajisja", json={"token": tel, "fillimi": start, "kerkesat": [{"nr": nr, "celesi": "gabim"}]}).json()["kerkesat"] == []
    c.post("/pajisja", json={"token": tel, "fillimi": start, "kerkesat": [kl]})
    dal.clear()
    c.put(f"/ekipi/kerkesat/{nr}/oferta", json={"offers": [{"price": 11800}], "transport": 4200, "customs": 3300}, headers=e)
    assert [x[0] for x in dal] == [tel] and "193 €" in dal[0][1]["aps"]["alert"]["body"]
    c.post(f"/kerkesat/{nr}/prano", json={"i": 0}, headers={"X-Token": k["token"]})
    dal.clear()
    st = lambda s: c.patch(f"/ekipi/kerkesat/{nr}", json={"status": s}, headers=e).status_code
    assert st("paid") == 200
    assert [(x[0], x[2]) for x in dal] == [(tel, False), (start, True)] and dal[1][1]["aps"]["event"] == "start"
    assert dal[1][1]["aps"]["attributes"] == {"nr": nr, "titulli": "Kolltuk bouclé"}
    assert c.post(f"/kerkesat/{nr}/karta", json={"token": kartat}).status_code == 404
    c.post(f"/kerkesat/{nr}/karta", json={"token": kartat}, headers={"X-Token": k["token"]})
    dal.clear()
    st("transit")
    assert dal[-1][0] == kartat and dal[-1][1]["aps"]["event"] == "update" and dal[-1][1]["aps"]["content-state"]["hapi"] == 2
    dal.clear()
    assert c.put(f"/ekipi/kerkesat/{nr}/arrin", json={"data": "2027-02-31"}, headers=e).status_code == 422
    c.put(f"/ekipi/kerkesat/{nr}/arrin", json={"data": "2027-01-30"}, headers=e)
    assert [x[2] for x in dal] == [True] and dal[0][1]["aps"]["content-state"]["arrin"] == "2027-01-30"
    dal.clear(); st("depot")  # Mbrapa: pa njoftim
    assert [x[2] for x in dal] == [True]
    pergj[kartat] = (410, "Unregistered"); dal.clear(); st("customs")
    assert [x[0] for x in dal] == [tel, kartat, start]
    c.post(f"/kerkesat/{nr}/karta", json={"token": "e" * 90}, headers={"X-Token": k["token"]})
    pergj[tel] = (410, "Unregistered"); dal.clear(); st("delivered")
    assert dal[-1][1]["aps"]["event"] == "end" and not main.db.execute("SELECT 1 FROM karta").fetchone()
    assert not main.db.execute("SELECT 1 FROM pajisja WHERE token=?", (tel,)).fetchone()


def test_fatura(monkeypatch):
    import io
    from pyhanko.pdf_utils.reader import PdfFileReader
    from pyhanko.sign.validation import validate_pdf_signature

    main._hits.clear()
    monkeypatch.setenv("RAILWAY_PUBLIC_DOMAIN", "shembull.app")
    a = ekip()
    r = c.post("/kerkesat", json=K).json(); nr, t = r["nr"], {"X-Token": r["token"]}
    v = {"emri": "Arta B.", "vijat": [[[.1, .5], [.2, .2], [.3, .8], [.4, .4]], [[.5, .5], [.9, .6]]]}
    assert c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json={}).status_code == 409  # ende s'është dorëzuar
    c.put(f"/ekipi/kerkesat/{nr}/oferta", headers=a, json={"offers": [{"price": 11800, "supplier": "Fabrika 1"}], "transport": 4200, "customs": 3300})
    c.post(f"/kerkesat/{nr}/prano", headers=t, json={"i": 0})
    c.patch(f"/ekipi/kerkesat/{nr}", headers=a, json={"status": "delivered"})
    assert c.get(f"/kerkesat/{nr}/fatura.pdf", headers=t).status_code == 404
    assert c.put("/ekipi/biznesi", headers=a, json={"emri": "Biznesi Sh.p.k.", "nui": "123456789", "adresa": "Prishtinë"}).json()["nui"] == "123456789"
    assert c.put("/ekipi/biznesi", headers=a, json={"emri": "Biznesi", "nui": "12a"}).status_code == 422

    f = c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json={}).json()["fatura"]
    assert re.fullmatch(r"\d{4}-0001", f["nr"]) and f["totali"] == 19300 and not f["nenshkruar"]
    c.put("/ekipi/biznesi", headers=a, json={"emri": "Emër tjetër", "nui": "9"})  # fatura e bërë nuk ndryshon
    for gabim in ({"vijat": v["vijat"]}, v | {"vijat": [[[2, 0]] * 9]}, v | {"vijat": [[[0, 0]] * 7000]}):
        assert c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json=gabim).status_code == 422
    f2 = c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json=v).json()["fatura"]
    assert f2["nr"] == f["nr"] and f2["data"] == f["data"] and f2["nenshkruar"] and f2["marresi"] == "Arta B."
    assert c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json=v).status_code == 409
    assert c.patch(f"/ekipi/kerkesat/{nr}", headers=a, json={"status": "customs"}).status_code == 409

    pdf = c.get(f"/kerkesat/{nr}/fatura.pdf", headers=t)
    assert pdf.headers["content-type"] == "application/pdf" and c.get(f"/ekipi/faturat/{f['nr']}.pdf", headers=a).content == pdf.content
    assert c.get(f"/kerkesat/{nr}/fatura.png", headers=t).content[:4] == b"\x89PNG" and c.get(f"/kerkesat/{nr}/fatura.pdf").status_code == 404
    assert b"Fabrika" not in pdf.content
    import pypdfium2
    txt = pypdfium2.PdfDocument(pdf.content)[0].get_textpage().get_text_range()
    assert "Biznesi Sh.p.k." in txt and "NUI 123456789" in txt and "193 €" in txt and "Fabrika" not in txt

    sig = PdfFileReader(io.BytesIO(pdf.content)).embedded_signatures[0]
    s = validate_pdf_signature(sig)
    assert s.intact and s.valid and s.coverage.name == "ENTIRE_FILE"
    prish = pdf.content.replace(b"/Producer", b"/Producar", 1) if b"/Producer" in pdf.content else pdf.content.replace(b"/MediaBox", b"/MediaBux", 1)
    assert prish != pdf.content and not validate_pdf_signature(PdfFileReader(io.BytesIO(prish), strict=False).embedded_signatures[0]).intact

    celesi = main.db.execute("SELECT celesi FROM fatura WHERE nr=?", (f["nr"],)).fetchone()["celesi"]
    v_ = c.get(f"/fatura/{celesi}")
    assert "193 €" in v_.text and main.fat.gjurma(json.loads(main.db.execute("SELECT data FROM fatura").fetchone()["data"])) in v_.text
    assert "Arta" not in v_.text and "044" not in v_.text and c.get("/fatura/gabim").status_code == 404
    assert c.delete(f"/kerkesat/{nr}", headers=t).status_code == 200
    assert [x["nr"] for x in c.get("/ekipi/faturat", headers=a).json()] == [f["nr"]]  # fatura mbetet për kontabilitet


def test_nenshkrimi_nga_klienti():
    main._hits.clear()
    a = ekip()
    def porosi():
        r = c.post("/kerkesat", json=K).json(); nr, t = r["nr"], {"X-Token": r["token"]}
        c.put(f"/ekipi/kerkesat/{nr}/oferta", headers=a, json={"offers": [{"price": 11800, "supplier": "F"}], "transport": 4200, "customs": 3300})
        c.post(f"/kerkesat/{nr}/prano", headers=t, json={"i": 0})
        c.patch(f"/ekipi/kerkesat/{nr}", headers=a, json={"status": "delivered"})
        return nr, t
    v = {"emri": "Arta B.", "vijat": [[[.1, .5], [.2, .2], [.3, .8], [.4, .4], [.9, .6]]]}
    nr, t = porosi(); u = f"/kerkesat/{nr}/fatura/nenshkrimi"
    assert c.post(u, headers=t, json=v).status_code == 404  # ekipi ende s'e ka bërë
    f = c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json={}).json()["fatura"]
    para = c.get(f"/kerkesat/{nr}/fatura.pdf", headers=t).content
    assert c.post(u, json=v).status_code == 404 and c.post(u, headers={"X-Token": "gabim"}, json=v).status_code == 404
    for gabim in ({}, {"emri": "Arta B."}, v | {"emri": ""}, v | {"vijat": [[[.1, .1]]]}, v | {"vijat": [[[3, 0]] * 9]}):
        assert c.post(u, headers=t, json=gabim).status_code == 422
    r = c.post(u, headers=t, json=v)
    assert r.status_code == 200 and r.json()["nenshkruar"] and r.json()["nr"] == f["nr"] and r.json()["data"] == f["data"]
    assert c.get(f"/kerkesat/{nr}", headers=t).json()["fatura"]["marresi"] == "Arta B."
    assert c.get(f"/kerkesat/{nr}/fatura.pdf", headers=t).content != para
    assert c.post(u, headers=t, json=v).status_code == 409
    assert c.post(f"/ekipi/faturat/{f['nr']}/nenshkrimi", headers=a, json=v).status_code == 409

    # Te ekipi, edhe kur klienti e ka fshirë porosinë.
    nr, t = porosi()
    f = c.post(f"/ekipi/kerkesat/{nr}/fatura", headers=a, json={}).json()["fatura"]; u = f"/ekipi/faturat/{f['nr']}/nenshkrimi"
    c.delete(f"/kerkesat/{nr}", headers=t)
    assert c.post(u, json=v).status_code == 401 and c.post("/ekipi/faturat/2000-0001/nenshkrimi", headers=a, json=v).status_code == 404
    assert c.post(u, headers=a, json=v).json()["nenshkruar"]


def test_apns_jwt(monkeypatch):
    import jwt, njoftimet
    from cryptography.hazmat.primitives.asymmetric import ec
    from cryptography.hazmat.primitives import serialization as s
    k = ec.generate_private_key(ec.SECP256R1())
    pem = k.private_bytes(s.Encoding.PEM, s.PrivateFormat.PKCS8, s.NoEncryption()).decode()
    for p in (pem, pem.replace("\n", " "), pem.replace("\n", "\\n")):
        monkeypatch.setenv("APNS_KEY", p); monkeypatch.setenv("APNS_KEY_ID", "ABC1234567")
        assert jwt.decode(njoftimet.Apns()._jwt(), k.public_key(), algorithms=["ES256"])["iss"] == "BZLY382S54"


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
                assert c.request(m, r.path.replace("{nr}", "1").replace("{pid}", "1").replace("{fnr}.{lloji}", "2027-0001.pdf"), json={}).status_code == 401, r.path


def test_sherbimi():
    assert c.get("/health").json() == {"ok": True} and c.get("/privatesia").status_code == 200
