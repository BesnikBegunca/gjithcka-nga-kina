"""Serveri i Gjithçka nga Kina: kërkesat, ofertat dhe ndjekja e porosive.

Mjedisi:
  EKIPI_FJALEKALIMI  fjalëkalimi i parë i ekipit, së paku 10 shenja (pastaj ndërrohet në aplikacion)
  SEKRETI            çelës i gjatë i rastit për nënshkrimin e hyrjeve
  RIVENDOS=1         nëse harrohet fjalëkalimi: në ndezje kthehet prapë EKIPI_FJALEKALIMI (hiqe pastaj)
  FATURA_P12, FATURA_P12_FJALEKALIMI  certifikata për nënshkrimin e faturave (base64); pa to krijohet një vetë
  DATA               dosja e databazës dhe e fotove (në Railway: volumi, p.sh. /data)
"""
import base64, hashlib, hmac, html, json, os, re, secrets, sqlite3, threading, time
from collections import defaultdict, deque
from datetime import datetime, timezone
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse, Response
from pydantic import BaseModel, Field

import fatura as fat
from njoftimet import Njoftimet, euro

DATA = Path(os.environ.get("DATA", "./data"))
FOTO = DATA / "foto"
FOTO.mkdir(parents=True, exist_ok=True)
FATURA = DATA / "fatura"
FATURA.mkdir(parents=True, exist_ok=True)

RRJEDHA = ["new", "searching", "offered", "accepted", "paid", "depot", "transit", "customs", "delivered"]
MAX_FOTO = 6 * 1024 * 1024

db = sqlite3.connect(DATA / "gjithcka.db", check_same_thread=False)
db.row_factory = sqlite3.Row
db.execute("PRAGMA journal_mode=WAL")
db.execute("CREATE TABLE IF NOT EXISTS req(nr INTEGER PRIMARY KEY AUTOINCREMENT, token TEXT NOT NULL, status TEXT NOT NULL, data TEXT NOT NULL)")
if not db.execute("SELECT 1 FROM sqlite_sequence WHERE name='req'").fetchone():
    db.execute("INSERT INTO sqlite_sequence(name,seq) VALUES('req',1000)")
db.execute("CREATE TABLE IF NOT EXISTS produkt(id INTEGER PRIMARY KEY AUTOINCREMENT, data TEXT NOT NULL)")
db.execute("CREATE TABLE IF NOT EXISTS fatura(nr TEXT PRIMARY KEY, req INTEGER NOT NULL, celesi TEXT NOT NULL UNIQUE, data TEXT NOT NULL)")
db.execute("CREATE TABLE IF NOT EXISTS cilesim(k TEXT PRIMARY KEY, v TEXT NOT NULL)")
db.commit()
lock = threading.RLock()


# ---------- cilësimet ----------
def cil(k: str, d: str = "") -> str:
    r = db.execute("SELECT v FROM cilesim WHERE k=?", (k,)).fetchone()
    return r["v"] if r else d


def vendos(k: str, v: str):
    db.execute("INSERT INTO cilesim(k,v) VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v", (k, v))


def fj_hash(p: str, salt: str | None = None) -> str:
    salt = salt or secrets.token_hex(16)
    return salt + ":" + hashlib.scrypt(p.encode(), salt=bytes.fromhex(salt), n=2**14, r=8, p=1).hex()


def fj_sakte(p: str) -> bool:
    v = cil("fjalekalimi")
    return bool(v) and hmac.compare_digest(fj_hash(p, v.split(":")[0]), v)


def nise():
    """Ndezja e parë: fjalëkalimi, çelësi dhe produktet që i kanë sot në Instagram."""
    fj = os.environ.get("EKIPI_FJALEKALIMI", "")
    if len(fj) >= 10 and (not cil("fjalekalimi") or os.environ.get("RIVENDOS") == "1"):
        vendos("fjalekalimi", fj_hash(fj))
        vendos("sesioni", secrets.token_hex(8))
    if not cil("sekreti"):
        vendos("sekreti", os.environ.get("SEKRETI") or secrets.token_hex(32))
    if not cil("produktet_u_vendosen"):
        for foto, emri, cmimi, shenim in [
            ("dent", "Set dentar R4", 290000, "Vjen i zhdoganuar"),
            ("solh", "Solarium horizontal", 430000, "Me doganë të paguar"),
            ("solv", "Solarium vertikal", 640000, "Me doganë të paguar"),
            ("tread", "Shirit për ecje", None, ""),
            ("proj", "Projektor", None, ""),
        ]:
            d = {"emri": emri, "cmimi": cmimi, "shenim": shenim, "aktiv": True, "foto": f"assets/foto/{foto}.jpg"}
            db.execute("INSERT INTO produkt(data) VALUES(?)", (json.dumps(d, ensure_ascii=False),))
        vendos("produktet_u_vendosen", "1")
    db.commit()


nise()
njoftimet = Njoftimet(db, lock)
vulosesi = fat.Vulosesi(DATA, cil("sekreti"))

# ---------- kodi i porosisë ----------
SHKRONJAT = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"  # pa 0/O dhe 1/I, që të mos ngatërrohen
db.execute("CREATE TABLE IF NOT EXISTS kodi(kodi TEXT PRIMARY KEY, nr INTEGER NOT NULL UNIQUE)")


def kod_i_ri(nr: int) -> str:
    """GK-XXXX-XXXX: i rastit, prandaj nuk qëllohet duke provuar."""
    while True:
        k = "".join(secrets.choice(SHKRONJAT) for _ in range(8))
        if db.execute("INSERT OR IGNORE INTO kodi VALUES(?,?)", (k, nr)).rowcount:
            return f"GK-{k[:4]}-{k[4:]}"


def kod_paster(t: str) -> str:
    t = re.sub(r"[^A-Z0-9]", "", t.upper())
    return t[2:] if len(t) == 10 and t.startswith("GK") else t


for _r in db.execute("SELECT nr, data FROM req WHERE nr NOT IN (SELECT nr FROM kodi)").fetchall():
    db.execute("UPDATE req SET data=? WHERE nr=?", (json.dumps(json.loads(_r["data"]) | {"kodi": kod_i_ri(_r["nr"])}, ensure_ascii=False), _r["nr"]))
db.commit()
njoftimet.nis()

app = FastAPI(title="Gjithçka nga Kina", docs_url=None, redoc_url=None, openapi_url=None)


@app.middleware("http")
async def madhesia(request: Request, call_next):
    if int(request.headers.get("content-length") or 0) > 9 * 1024 * 1024:
        return HTMLResponse('{"detail":"Fotoja është shumë e madhe."}', 413, media_type="application/json")
    return await call_next(request)


# ---------- ndihmëse ----------
_hits: dict[str, deque] = defaultdict(deque)


def kufizo(request: Request, emri: str, n: int, sek: int):
    ip = (request.headers.get("x-forwarded-for") or (request.client.host if request.client else "?")).split(",")[-1].strip()
    d, now = _hits[f"{emri}|{ip}"], time.time()
    while d and d[0] < now - sek:
        d.popleft()
    if len(d) >= n:
        raise HTTPException(429, "Shumë përpjekje. Provo pas pak.")
    d.append(now)


def tani() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def h(t: str) -> str:
    return hashlib.sha256(t.encode()).hexdigest()


def ruaj_foto(b64: str | None) -> str | None:
    if not b64:
        return None
    try:
        raw = base64.b64decode(b64, validate=True)
    except ValueError:
        raise HTTPException(422, "Fotoja nuk u lexua.")
    if len(raw) > MAX_FOTO:
        raise HTTPException(413, "Fotoja është shumë e madhe.")
    ext = "jpg" if raw[:3] == b"\xff\xd8\xff" else "png" if raw[:8] == b"\x89PNG\r\n\x1a\n" else None
    if not ext:
        raise HTTPException(422, "Dërgo foto JPG ose PNG.")
    name = f"{secrets.token_urlsafe(18)}.{ext}"
    (FOTO / name).write_bytes(raw)
    return f"/foto/{name}"


def fshi_foto(p: str | None):
    if p and p.startswith("/foto/"):
        (FOTO / Path(p).name).unlink(missing_ok=True)


def merr(nr: int) -> tuple[sqlite3.Row, dict]:
    r = db.execute("SELECT * FROM req WHERE nr=?", (nr,)).fetchone()
    if not r:
        raise HTTPException(404, "Kërkesa nuk u gjet.")
    return r, json.loads(r["data"])


def shkruaj(nr: int, status: str, d: dict):
    db.execute("UPDATE req SET status=?, data=? WHERE nr=?", (status, json.dumps(d, ensure_ascii=False), nr))
    db.commit()


def pamja(nr: int, status: str, d: dict, ekipi: bool) -> dict:
    out = {"nr": nr, "status": status, **d}
    if not ekipi:  # Klienti nuk i sheh emrat e furnitorëve, vetëm çmimet.
        out["offers"] = [{"price": o["price"], "city": o.get("city", "")} for o in d["offers"]]
        for k in ("shenimi_ekipit", "klienti", "pajisja"):
            out.pop(k, None)
    return out


def klienti(nr: int, x_token: str = Header("")) -> tuple[sqlite3.Row, dict]:
    r, d = merr(nr)
    if not hmac.compare_digest(r["token"], h(x_token)):
        raise HTTPException(404, "Kërkesa nuk u gjet.")
    return r, d


def nenshkrim(exp: str) -> str:  # Sesioni ndërrohet me fjalëkalimin, prandaj hyrjet e vjetra bien.
    return hmac.new(cil("sekreti").encode(), f"{exp}|{cil('sesioni')}".encode(), "sha256").hexdigest()


def hyrje_re() -> dict:
    exp = str(int(time.time()) + 30 * 86400)
    return {"token": f"{exp}.{nenshkrim(exp)}"}


def ekipi(authorization: str = Header("")):
    try:
        exp, sig = authorization.removeprefix("Bearer ").split(".")
        ok = hmac.compare_digest(sig.encode(), nenshkrim(exp).encode()) and int(exp) > time.time()
    except ValueError:
        ok = False
    if not ok:
        raise HTTPException(401, "Hyr përsëri.")


# ---------- klienti ----------
class Kerkese(BaseModel):
    title: str = Field(min_length=2, max_length=160)
    qty: int = Field(1, ge=1, le=1_000_000)
    biz: bool = False
    container: bool = False
    link: str = Field("", max_length=1000)
    note: str = Field("", max_length=2000)
    name: str = Field(min_length=2, max_length=100)
    phone: str = Field(min_length=6, max_length=40)
    city: str = Field(min_length=2, max_length=100)
    photo: str | None = None
    catalog: str = Field("", max_length=40)
    emri: str = Field("", max_length=60)
    mbiemri: str = Field("", max_length=60)
    # S'ka llogari: klienti është pajisja. Numri i saj krijohet në telefon dhe ruhet vetëm i koduar.
    pajisja_id: str = Field("", max_length=100)
    pajisja: str = Field("", max_length=100)


def foto_produkti(pid: str) -> str | None:
    """Kërkesa e mban foton e vet, që të mbetet edhe kur produkti ndryshon."""
    r = db.execute("SELECT data FROM produkt WHERE id=?", (pid,)).fetchone() if pid.isdigit() else None
    p = json.loads(r["data"])["foto"] if r else None
    if p and p.startswith("/foto/"):
        src = FOTO / Path(p).name
        if not src.is_file():
            return None
        name = secrets.token_urlsafe(18) + src.suffix
        (FOTO / name).write_bytes(src.read_bytes())
        return f"/foto/{name}"
    return p


@app.post("/kerkesat", status_code=201)
def krijo(k: Kerkese, request: Request):
    kufizo(request, "krijo", 20, 3600)
    return shto(k, False)


def shto(k: Kerkese, e: bool) -> dict:
    if k.link and not re.match(r"https?://", k.link):
        raise HTTPException(422, "Linku duhet të fillojë me https://")
    d = k.model_dump(exclude={"photo", "pajisja_id"})
    d["klienti"] = h("pajisja|" + k.pajisja_id)[:20] if len(k.pajisja_id) >= 16 and not e else ""
    if e:
        d["pajisja"] = ""
    d |= {"photo": ruaj_foto(k.photo) or foto_produkti(k.catalog), "shenimi_ekipit": "", "depot_photo": None, "offers": [], "transport": 0, "customs": 0, "chosen": None, "arrin": "", "dates": {"new": tani()}}
    token = secrets.token_urlsafe(24)
    with lock:
        cur = db.execute("INSERT INTO req(token,status,data) VALUES(?,?,?)", (h(token), "new", json.dumps(d, ensure_ascii=False)))
        d["kodi"] = kod_i_ri(cur.lastrowid)
        shkruaj(cur.lastrowid, "new", d)
    if not e:
        njoftimet.ekipit(cil("sesioni"), f"Kërkesë e re nga {k.name}", f"{k.title}, {k.qty} copë, {k.city}", cur.lastrowid)
    return {"token": token, **pamja(cur.lastrowid, "new", d, e)}


@app.get("/kerkesat/{nr}")
def shiko(nr: int, rd=Depends(klienti)):
    return pamja(nr, rd[0]["status"], rd[1], False)


class Zgjedhja(BaseModel):
    i: int = Field(ge=0, le=9)


@app.post("/kerkesat/{nr}/prano")
def prano(nr: int, z: Zgjedhja, x_token: str = Header("")):
    with lock:
        r, d = klienti(nr, x_token)
        if r["status"] != "offered":
            raise HTTPException(409, "Kjo ofertë nuk pranohet më.")
        if z.i >= len(d["offers"]):
            raise HTTPException(422, "Oferta nuk ekziston.")
        d["chosen"] = z.i
        d["dates"]["accepted"] = tani()
        shkruaj(nr, "accepted", d)
        njoftimet.ekipit(cil("sesioni"), f"{d['name']} e pranoi ofertën", f"{d['title']}: {euro(d['offers'][z.i]['price'] + d['transport'] + d['customs'])}", nr)
        return pamja(nr, "accepted", d, False)


@app.delete("/kerkesat/{nr}")
def fshi(nr: int, x_token: str = Header("")):
    """Klienti e fshin kërkesën me krejt të dhënat, përveç kur malli është duke u porositur."""
    with lock:
        r, d = klienti(nr, x_token)
        if r["status"] in ("paid", "depot", "transit", "customs"):
            raise HTTPException(409, "Porosia është në rrugë. Na telefono për ta ndryshuar.")
        fshi_foto(d["photo"]); fshi_foto(d["depot_photo"])
        njoftimet.fshi_kerkesen(nr)
        db.execute("DELETE FROM kodi WHERE nr=?", (nr,))
        db.execute("DELETE FROM req WHERE nr=?", (nr,)); db.commit()
    return {"ok": True}


@app.get("/gjurmo/{kodi}")
def gjurmo(kodi: str, request: Request):
    """Me kod sheh kushdo ku është malli, por jo kush e ka porositur dhe sa ka paguar."""
    kufizo(request, "gjurmo", 40, 600)
    r = db.execute("SELECT req.* FROM req JOIN kodi ON kodi.nr=req.nr WHERE kodi.kodi=?", (kod_paster(kodi),)).fetchone()
    if not r:
        raise HTTPException(404, "Ky kod nuk ekziston. Kontrollo shkronjat.")
    d = json.loads(r["data"])
    return {"nr": r["nr"], "status": r["status"], **{k: d.get(k) for k in ("kodi", "title", "qty", "container", "photo", "depot_photo", "dates", "arrin")}}


@app.get("/foto/{name}")
def foto(name: str):
    if not re.fullmatch(r"[\w-]{20,40}\.(jpg|png)", name) or not (FOTO / name).is_file():
        raise HTTPException(404)
    return FileResponse(FOTO / name, headers={"Cache-Control": "private, max-age=86400", "X-Content-Type-Options": "nosniff"})


# ---------- ekipi ----------
class Hyrja(BaseModel):
    password: str = Field(max_length=200)


@app.post("/ekipi/hyrja")
def hyrja(b: Hyrja, request: Request):
    kufizo(request, "hyrja", 8, 900)
    if not fj_sakte(b.password):
        raise HTTPException(401, "Fjalëkalimi nuk është i saktë.")
    return hyrje_re()


class FjalekalimiRi(BaseModel):
    vjetri: str = Field(max_length=200)
    riu: str = Field(max_length=200)


@app.post("/ekipi/fjalekalimi", dependencies=[Depends(ekipi)])
def ndrro_fjalekalimin(b: FjalekalimiRi, request: Request):
    kufizo(request, "hyrja", 8, 900)
    if not fj_sakte(b.vjetri):
        raise HTTPException(422, "Fjalëkalimi i tashëm nuk është i saktë.")
    if len(b.riu) < 10:
        raise HTTPException(422, "Fjalëkalimi i ri duhet së paku 10 shenja.")
    with lock:
        vendos("fjalekalimi", fj_hash(b.riu))
        vendos("sesioni", secrets.token_hex(8))
        db.commit()
    return hyrje_re()  # Kjo pajisje mbetet brenda, të tjerat dalin.


# ---------- produktet dhe kontakti ----------
def produkti(r: sqlite3.Row) -> dict:
    return {"id": str(r["id"]), **json.loads(r["data"])}


@app.get("/dyqani")
def dyqani():
    l = [produkti(r) for r in db.execute("SELECT * FROM produkt ORDER BY id")]
    return {"produktet": [p for p in l if p["aktiv"]], "telefoni": cil("telefoni", "+38346998000"), "instagram": cil("instagram", "gjithckangakina")}


@app.get("/ekipi/produktet", dependencies=[Depends(ekipi)])
def produktet():
    return [produkti(r) for r in db.execute("SELECT * FROM produkt ORDER BY id")]


class Produkt(BaseModel):
    emri: str = Field(min_length=2, max_length=80)
    cmimi: int | None = Field(None, gt=0, le=1_000_000_000)
    shenim: str = Field("", max_length=300)
    aktiv: bool = True
    foto_re: str | None = None


@app.post("/ekipi/produktet", status_code=201, dependencies=[Depends(ekipi)])
def shto_produkt(p: Produkt):
    foto = ruaj_foto(p.foto_re)
    if not foto:
        raise HTTPException(422, "Shto një foto të produktit.")
    d = p.model_dump(exclude={"foto_re"}) | {"foto": foto}
    with lock:
        i = db.execute("INSERT INTO produkt(data) VALUES(?)", (json.dumps(d, ensure_ascii=False),)).lastrowid
        db.commit()
    return {"id": str(i), **d}


@app.put("/ekipi/produktet/{pid}", dependencies=[Depends(ekipi)])
def ndrysho_produkt(pid: int, p: Produkt):
    with lock:
        r = db.execute("SELECT * FROM produkt WHERE id=?", (pid,)).fetchone()
        if not r:
            raise HTTPException(404, "Produkti nuk u gjet.")
        foto = json.loads(r["data"])["foto"]
        if p.foto_re:
            e_re = ruaj_foto(p.foto_re)
            fshi_foto(foto)
            foto = e_re
        d = p.model_dump(exclude={"foto_re"}) | {"foto": foto}
        db.execute("UPDATE produkt SET data=? WHERE id=?", (json.dumps(d, ensure_ascii=False), pid)); db.commit()
    return {"id": str(pid), **d}


@app.delete("/ekipi/produktet/{pid}", dependencies=[Depends(ekipi)])
def fshi_produkt(pid: int):
    with lock:
        r = db.execute("SELECT * FROM produkt WHERE id=?", (pid,)).fetchone()
        if not r:
            raise HTTPException(404, "Produkti nuk u gjet.")
        fshi_foto(json.loads(r["data"])["foto"])
        db.execute("DELETE FROM produkt WHERE id=?", (pid,)); db.commit()
    return {"ok": True}


class Kontakti(BaseModel):
    telefoni: str = Field(pattern=r"^\+?[0-9 ]{6,20}$")
    instagram: str = Field(pattern=r"^[A-Za-z0-9._]{1,30}$")


@app.put("/ekipi/kontakti", dependencies=[Depends(ekipi)])
def kontakti(k: Kontakti):
    with lock:
        vendos("telefoni", k.telefoni.replace(" ", "")); vendos("instagram", k.instagram); db.commit()
    return {"telefoni": cil("telefoni"), "instagram": cil("instagram")}


# ---------- kërkesat, nga ekipi ----------
@app.post("/ekipi/kerkesat", status_code=201, dependencies=[Depends(ekipi)])
def krijo_nga_ekipi(k: Kerkese):
    r = shto(k, True)
    r.pop("token")
    return r


@app.delete("/ekipi/kerkesat/{nr}", dependencies=[Depends(ekipi)])
def fshi_nga_ekipi(nr: int):
    with lock:
        r, d = merr(nr)
        if r["status"] not in ("delivered", "cancelled"):
            raise HTTPException(409, "Anuloje ose dorëzoje së pari, pastaj fshihet.")
        fshi_foto(d["photo"]); fshi_foto(d["depot_photo"])
        njoftimet.fshi_kerkesen(nr)
        db.execute("DELETE FROM kodi WHERE nr=?", (nr,))
        db.execute("DELETE FROM req WHERE nr=?", (nr,)); db.commit()
    return {"ok": True}


class Arrin(BaseModel):
    data: str = Field(pattern=r"^(\d{4}-\d{2}-\d{2})?$")


@app.put("/ekipi/kerkesat/{nr}/arrin", dependencies=[Depends(ekipi)])
def arrin(nr: int, a: Arrin):
    if a.data:
        try:
            datetime.strptime(a.data, "%Y-%m-%d")
        except ValueError:
            raise HTTPException(422, "Data nuk është e saktë.")
    with lock:
        r, d = merr(nr)
        d["arrin"] = a.data
        shkruaj(nr, r["status"], d)
        njoftimet.levize(nr, r["status"], d)
        return pamja(nr, r["status"], d, True)


class Shenimi(BaseModel):
    text: str = Field(max_length=2000)


@app.put("/ekipi/kerkesat/{nr}/shenimi", dependencies=[Depends(ekipi)])
def shenimi(nr: int, s: Shenimi):
    with lock:
        r, d = merr(nr)
        d["shenimi_ekipit"] = s.text.strip()
        shkruaj(nr, r["status"], d)
        return pamja(nr, r["status"], d, True)


# Kërkesat që i shton ekipi s'kanë telefon klienti, prandaj pranimin e shënon ekipi.
@app.post("/ekipi/kerkesat/{nr}/prano", dependencies=[Depends(ekipi)])
def prano_nga_ekipi(nr: int, z: Zgjedhja):
    with lock:
        r, d = merr(nr)
        if r["status"] != "offered" or z.i >= len(d["offers"]):
            raise HTTPException(409, "Kjo ofertë nuk pranohet më.")
        d["chosen"] = z.i
        d["dates"]["accepted"] = tani()
        shkruaj(nr, "accepted", d)
        return pamja(nr, "accepted", d, True)


@app.get("/ekipi/kerkesat", dependencies=[Depends(ekipi)])
def lista():
    return [pamja(r["nr"], r["status"], json.loads(r["data"]), True) for r in db.execute("SELECT * FROM req ORDER BY nr DESC LIMIT 1000")]


class Oferta(BaseModel):
    price: int = Field(gt=0, le=1_000_000_000)
    city: str = Field("", max_length=60)
    supplier: str = Field("", max_length=100)


class OfertaPlote(BaseModel):
    offers: list[Oferta] = Field(min_length=1, max_length=5)
    transport: int = Field(ge=0, le=1_000_000_000)
    customs: int = Field(ge=0, le=1_000_000_000)


@app.put("/ekipi/kerkesat/{nr}/oferta", dependencies=[Depends(ekipi)])
def oferta(nr: int, o: OfertaPlote):
    with lock:
        r, d = merr(nr)
        if r["status"] not in ("new", "searching", "offered"):
            raise HTTPException(409, "Oferta është pranuar dhe nuk ndryshohet më.")
        d |= o.model_dump()
        d["dates"]["offered"] = tani()
        shkruaj(nr, "offered", d)
        njoftimet.klientit(nr, "offered", d)
        return pamja(nr, "offered", d, True)


class Gjendja(BaseModel):
    status: str
    depot_photo: str | None = None


@app.patch("/ekipi/kerkesat/{nr}", dependencies=[Depends(ekipi)])
def gjendja(nr: int, g: Gjendja):
    with lock:
        r, d = merr(nr)
        st = r["status"]
        if d.get("fatura") and g.status != st:
            raise HTTPException(409, "Kjo porosi ka faturë, prandaj gjendja nuk ndryshohet më.")
        if g.status == "cancelled":
            d["dates"]["cancelled"] = tani()
        elif g.status not in RRJEDHA or g.status in ("new", "offered", "accepted") and g.status != st:
            raise HTTPException(422, "Kjo gjendje nuk vendoset me dorë.")
        elif g.status == "searching" and st not in ("new", "searching"):
            raise HTTPException(409, "Oferta është dërguar tashmë.")
        elif RRJEDHA.index(g.status) > 3:
            if st == "cancelled" or RRJEDHA.index(st) < 3:
                raise HTTPException(409, "Klienti ende s'e ka pranuar ofertën.")
            i = RRJEDHA.index(g.status)
            for s in RRJEDHA[i + 1:]:  # Kthimi mbrapa i heq datat e hapave të mëvonshëm.
                d["dates"].pop(s, None)
        if g.status != st:
            d["dates"][g.status] = tani()
        if g.depot_photo:
            fshi_foto(d["depot_photo"])
            d["depot_photo"] = ruaj_foto(g.depot_photo)
        shkruaj(nr, g.status, d)
        para = RRJEDHA.index(st) if st in RRJEDHA else -1
        if g.status == "cancelled" and st != "cancelled" or g.status in RRJEDHA and RRJEDHA.index(g.status) > para:
            njoftimet.klientit(nr, g.status, d)
        elif g.status != st:  # Kthim mbrapa: karta rregullohet pa njoftim.
            njoftimet.levize(nr, g.status, d)
        return pamja(nr, g.status, d, True)


# ---------- faturat ----------
class Biznesi(BaseModel):
    emri: str = Field(min_length=2, max_length=80)
    nui: str = Field("", pattern=r"^[0-9]{0,15}$")
    adresa: str = Field("", max_length=120)
    llogaria: str = Field("", max_length=60)


def biznesi() -> dict:
    return {"emri": "Gjithçka nga Kina", "nui": "", "adresa": "", "llogaria": "", **json.loads(cil("biznesi", "{}"))}


@app.get("/ekipi/biznesi", dependencies=[Depends(ekipi)])
def shiko_biznesin():
    return biznesi()


@app.put("/ekipi/biznesi", dependencies=[Depends(ekipi)])
def ruaj_biznesin(b: Biznesi):
    with lock:
        vendos("biznesi", json.dumps({k: v.strip() for k, v in b.model_dump().items()}, ensure_ascii=False)); db.commit()
    return biznesi()


class Nenshkrimi(BaseModel):
    """Vijat e gishtit, pikat nga 0 deri në 1. Pa vija fatura printohet dhe nënshkruhet me laps."""
    emri: str = Field("", max_length=80)
    vijat: list[list[tuple[float, float]]] = Field([], max_length=60)


def permbledhje(f: dict) -> dict:
    p = f["produkti"]
    return {"nr": f["nr"], "data": f["data"], "kodi": f["kodi"], "klienti": f["klienti"]["emri"], "titulli": p["emri"], "totali": p["cmimi"] + p["transporti"] + p["dogana"],
            "marresi": (f.get("nenshkrimi") or {}).get("emri", ""), "nenshkruar": bool(f.get("nenshkrimi"))}


def ruaj_faturen(f: dict):
    pdf = vulosesi.vulos(fat.vizato(f), f["nr"])
    (FATURA / f"{f['nr']}.png").write_bytes(fat.foto(pdf))
    (FATURA / f"{f['nr']}.pdf").write_bytes(pdf)


def kontrollo_vijat(n: Nenshkrimi):
    pikat = sum(map(len, n.vijat))
    if pikat > 6000 or any(not (0 <= x <= 1 and 0 <= y <= 1) for v in n.vijat for x, y in v):
        raise HTTPException(422, "Nënshkrimi nuk u lexua. Provo prapë.")
    if n.vijat and (pikat < 5 or len(n.emri.strip()) < 2):
        raise HTTPException(422, "Duhen emri dhe nënshkrimi i marrësit.")


def nga_vijat(n: Nenshkrimi, ku: str) -> dict:
    return {"emri": n.emri.strip(), "vijat": [[(round(x, 4), round(y, 4)) for x, y in v] for v in n.vijat if v], "data": tani(), "ku": ku}


def nenshkruaj(rr: sqlite3.Row, n: Nenshkrimi, ku: str) -> dict:
    """I shton faturës nënshkrimin e marrësit, një herë të vetme, dhe e vulos prapë. Thirret me `lock`."""
    f = json.loads(rr["data"])
    if f.get("nenshkrimi"):
        raise HTTPException(409, "Fatura është nënshkruar tashmë.")
    if not n.vijat:
        raise HTTPException(422, "Duhen emri dhe nënshkrimi i marrësit.")
    f["nenshkrimi"] = nga_vijat(n, ku)
    ruaj_faturen(f)
    db.execute("UPDATE fatura SET data=? WHERE nr=?", (json.dumps(f, ensure_ascii=False), f["nr"]))
    r = db.execute("SELECT * FROM req WHERE nr=?", (rr["req"],)).fetchone()
    if r:
        d = json.loads(r["data"])
        d["fatura"] = permbledhje(f)
        shkruaj(rr["req"], r["status"], d)
    db.commit()
    return f


@app.post("/ekipi/kerkesat/{nr}/fatura", dependencies=[Depends(ekipi)])
def be_fature(nr: int, n: Nenshkrimi, request: Request):
    """Herën e parë krijon faturën; të dhënat e saj nuk ndryshojnë më, i shtohet vetëm nënshkrimi i marrësit."""
    kontrollo_vijat(n)
    with lock:
        r, d = merr(nr)
        if r["status"] != "delivered":
            raise HTTPException(409, "Fatura bëhet kur malli të jetë dorëzuar.")
        rr = db.execute("SELECT * FROM fatura WHERE req=?", (nr,)).fetchone()
        if rr:
            nenshkruaj(rr, n, "ekipi")
        else:
            koha = tani()
            viti = koha[:4]
            i = db.execute("SELECT COALESCE(MAX(CAST(substr(nr,6) AS INTEGER)),0)+1 i FROM fatura WHERE nr LIKE ?", (viti + "-%",)).fetchone()["i"]
            o, celesi = d["offers"][d["chosen"] or 0], secrets.token_urlsafe(15)
            baza = "https://" + os.environ["RAILWAY_PUBLIC_DOMAIN"] if os.environ.get("RAILWAY_PUBLIC_DOMAIN") else str(request.base_url).rstrip("/")
            f = {"nr": f"{viti}-{i:04d}", "data": koha, "dorezuar": d["dates"].get("delivered"), "kodi": d["kodi"],
                 "klienti": {"emri": d["name"], "telefoni": d["phone"], "qyteti": d["city"]},
                 "produkti": {"emri": d["title"], "sasia": d["qty"], "kontejner": d["container"], "cmimi": o["price"], "transporti": d["transport"], "dogana": d["customs"]},
                 "biznesi": biznesi() | {"telefoni": cil("telefoni", "+383 46 998 000"), "instagram": cil("instagram", "gjithckangakina")},
                 "url": f"{baza}/fatura/{celesi}", "nenshkrimi": None}
            if n.vijat:
                f["nenshkrimi"] = nga_vijat(n, "ekipi")
            ruaj_faturen(f)
            db.execute("INSERT INTO fatura VALUES(?,?,?,?)", (f["nr"], nr, celesi, json.dumps(f, ensure_ascii=False)))
            d["fatura"] = permbledhje(f)
            shkruaj(nr, r["status"], d)
            njoftimet.fatura(nr, f["nr"], d["title"], bool(n.vijat))
        r, d = merr(nr)
        return pamja(nr, r["status"], d, True)


@app.post("/ekipi/faturat/{fnr}/nenshkrimi", dependencies=[Depends(ekipi)])
def nenshkrimi_te_ekipi(fnr: str, n: Nenshkrimi):
    """Marrësi nënshkruan në pajisjen e ekipit. Punon edhe kur klienti e ka fshirë porosinë nga telefoni i vet."""
    kontrollo_vijat(n)
    with lock:
        rr = db.execute("SELECT * FROM fatura WHERE nr=?", (fnr,)).fetchone()
        if not rr:
            raise HTTPException(404, "Fatura nuk u gjet.")
        return permbledhje(nenshkruaj(rr, n, "ekipi"))


@app.post("/kerkesat/{nr}/fatura/nenshkrimi")
def nenshkrimi_te_klienti(nr: int, n: Nenshkrimi, request: Request, rd=Depends(klienti)):
    """Marrësi nënshkruan në telefonin e vet."""
    kufizo(request, "nenshkrimi", 20, 3600)
    kontrollo_vijat(n)
    with lock:
        rr = db.execute("SELECT * FROM fatura WHERE req=?", (nr,)).fetchone()
        if not rr:
            raise HTTPException(404, "Fatura nuk u gjet.")
        f = nenshkruaj(rr, n, "klienti")
        njoftimet.ekipit(cil("sesioni"), f"{f['nenshkrimi']['emri']} e nënshkroi faturën", f"Nr. {f['nr']}, {f['produkti']['emri']}", nr)
        return permbledhje(f)


def skedari(fnr: str, lloji: str) -> Response:
    p = FATURA / f"{fnr}.{lloji}"
    if lloji not in ("pdf", "png") or not re.fullmatch(r"\d{4}-\d{4,}", fnr) or not p.is_file():
        raise HTTPException(404, "Fatura nuk u gjet.")
    return Response(p.read_bytes(), media_type="application/pdf" if lloji == "pdf" else "image/png",
                    headers={"Cache-Control": "no-store", "Content-Disposition": f'inline; filename="Fatura {fnr}.{lloji}"'})


@app.get("/ekipi/faturat", dependencies=[Depends(ekipi)])
def faturat():
    return [permbledhje(json.loads(r["data"])) for r in db.execute("SELECT data FROM fatura ORDER BY nr DESC LIMIT 1000")]


@app.get("/ekipi/faturat/{fnr}.{lloji}", dependencies=[Depends(ekipi)])
def fatura_ekipit(fnr: str, lloji: str):
    return skedari(fnr, lloji)


@app.get("/kerkesat/{nr}/fatura.{lloji}")
def fatura_klientit(nr: int, lloji: str, rd=Depends(klienti)):
    return skedari((rd[1].get("fatura") or {}).get("nr", ""), lloji)


@app.get("/fatura/{celesi}", response_class=HTMLResponse)
def verifiko_faturen(celesi: str, request: Request):
    """Kodi QR i faturës: tregon që fatura është e vërtetë, pa emër dhe telefon."""
    kufizo(request, "fatura", 60, 600)
    r = db.execute("SELECT data FROM fatura WHERE celesi=?", (celesi,)).fetchone()
    f = json.loads(r["data"]) if r else None
    if f:
        p = permbledhje(f)
        rr = [("Numri", p["nr"]), ("Data", fat.dita(p["data"])), ("Produkti", p["titulli"]), ("Totali", euro(p["totali"])),
              ("Marrësi", "E ka nënshkruar" if p["nenshkruar"] else "Pa nënshkrim digjital"), ("Gjurma", fat.gjurma(f))]
        trupi = "<h1>Fatura është<br>e vërtetë.</h1><dl>" + "".join(f"<div><dt>{a}<dd>{html.escape(b)}</div>" for a, b in rr) + "</dl><p>Krahasoje gjurmën, numrin dhe totalin me letrën që ke në dorë.</p>"
    else:
        trupi = "<h1>Kjo faturë<br>nuk ekziston.</h1><p>Kontrollo adresën ose na telefono: +383 46 998 000.</p>"
    g = "M" + "L".join(f"{a} {b}" for a, b in fat.SHENJA_G) + "Z"
    return HTMLResponse(f"""<!doctype html><html lang=sq><meta charset=utf-8><meta name=viewport content="width=device-width"><meta name=robots content=noindex><title>Verifikimi i faturës, Gjithçka nga Kina</title>
<style>*{{box-sizing:border-box;margin:0}}body{{font:17px/1.45 system-ui,sans-serif;color:#111;background:#f0f1ec;min-height:100vh}}header{{background:{'#d1fe03' if f else '#111'};color:{'#111' if f else '#fff'};padding:28px 24px 34px}}header svg{{height:44px;display:block;margin-bottom:44px}}main{{max-width:560px;margin:auto}}h1{{font-size:clamp(38px,11vw,60px);line-height:.98;font-weight:900;letter-spacing:-.04em}}dl{{padding:14px 24px}}dl div{{display:flex;justify-content:space-between;gap:20px;padding:13px 0;border-bottom:1.5px solid #d9dad3}}dt{{color:#55564f}}dd{{font-weight:700;text-align:right}}main>p{{padding:6px 24px 40px;color:#55564f}}</style>
<header><div style="max-width:560px;margin:auto"><svg viewBox="10 10 308 340"><path fill="{'#1c3aff' if f else '#d1fe03'}" d="{g}"/></svg>{trupi.split('</h1>')[0]}</h1></div></header><main>{trupi.split('</h1>')[1]}</main>""", 200 if f else 404)


# ---------- telefonat ----------
TOKEN = r"^[0-9a-f]{64,400}$"


class Celesi(BaseModel):
    nr: int
    celesi: str = Field(max_length=100)


class Pajisja(BaseModel):
    token: str = Field(pattern=TOKEN)
    fillimi: str = Field("", pattern=r"^[0-9a-f]{0,400}$")
    kerkesat: list[Celesi] = Field([], max_length=100)


@app.post("/pajisja")
def pajisja(p: Pajisja, request: Request, authorization: str = Header("")):
    """Telefoni e dërgon gjendjen e plotë; çka mungon këtu nuk ndiqet më."""
    kufizo(request, "pajisja", 240, 3600)
    nrs = []
    for k in p.kerkesat:
        r = db.execute("SELECT token FROM req WHERE nr=?", (k.nr,)).fetchone()
        if r and hmac.compare_digest(r["token"], h(k.celesi)):
            nrs.append(k.nr)
    sesioni = ""
    if authorization:
        try:
            ekipi(authorization)
            sesioni = cil("sesioni")
        except HTTPException:
            pass
    njoftimet.regjistro(p.token, p.fillimi, sesioni, nrs)
    return {"ok": True, "kerkesat": nrs, "ekipi": bool(sesioni)}


class Karta(BaseModel):
    token: str = Field(pattern=TOKEN)


@app.post("/kerkesat/{nr}/karta")
def karta(nr: int, k: Karta, rd=Depends(klienti)):
    njoftimet.karta(nr, k.token)
    return {"ok": True}


# ---------- të tjera ----------
@app.get("/health")
def health():
    db.execute("SELECT 1")
    return {"ok": True}


@app.get("/privatesia", response_class=HTMLResponse)
def privatesia():
    return """<!doctype html><html lang=sq><meta charset=utf-8><meta name=viewport content="width=device-width"><title>Privatësia, Gjithçka nga Kina</title>
<body style="font:17px/1.6 system-ui;max-width:640px;margin:40px auto;padding:0 20px"><h1>Privatësia</h1>
<p>Ruajmë vetëm çka na duhet për porosinë: emrin, telefonin, qytetin, modelin e telefonit, foton dhe përshkrimin e produktit. Pajisja merr një numër të rastit që ta njohim si të njëjtin klient. Nuk ka llogari, reklama ose gjurmim.</p>
<p>Kush e ka kodin e porosisë sheh vetëm produktin dhe ku ndodhet, jo të dhënat tuaja.</p>
<p>Të dhënat i sheh vetëm ekipi i Gjithçka nga Kina dhe nuk shiten.</p>
<p>Kërkesën e fshin vetë në aplikacion, te ekrani i porosisë. Gjatë transportit fshihet pasi të mbërrijë malli. Fatura ruhet te shitësi edhe pasi ta fshish porosinë, sepse kërkohet për kontabilitet. Për pyetje: +383 46 998 000.</p>"""
