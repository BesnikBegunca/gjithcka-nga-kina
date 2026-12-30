"""Serveri i Gjithçka nga Kina: kërkesat, ofertat dhe ndjekja e porosive.

Mjedisi:
  EKIPI_FJALEKALIMI  fjalëkalimi i ekipit (pa të, hyrja e ekipit është e mbyllur)
  SEKRETI            çelës i gjatë i rastit për nënshkrimin e hyrjeve
  DATA               dosja e databazës dhe e fotove (në Railway: volumi, p.sh. /data)
"""
import base64, hashlib, hmac, json, os, re, secrets, sqlite3, threading, time
from collections import defaultdict, deque
from datetime import datetime, timezone
from pathlib import Path

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse
from pydantic import BaseModel, Field

DATA = Path(os.environ.get("DATA", "./data"))
SEKRETI = os.environ.get("SEKRETI") or secrets.token_hex(32)
FOTO = DATA / "foto"
FOTO.mkdir(parents=True, exist_ok=True)

RRJEDHA = ["new", "searching", "offered", "accepted", "paid", "depot", "transit", "customs", "delivered"]
MAX_FOTO = 6 * 1024 * 1024

db = sqlite3.connect(DATA / "gjithcka.db", check_same_thread=False)
db.row_factory = sqlite3.Row
db.execute("PRAGMA journal_mode=WAL")
db.execute("CREATE TABLE IF NOT EXISTS req(nr INTEGER PRIMARY KEY AUTOINCREMENT, token TEXT NOT NULL, status TEXT NOT NULL, data TEXT NOT NULL)")
if not db.execute("SELECT 1 FROM sqlite_sequence WHERE name='req'").fetchone():
    db.execute("INSERT INTO sqlite_sequence(name,seq) VALUES('req',1000)")
db.commit()
lock = threading.RLock()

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
    if p:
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
    return out


def klienti(nr: int, x_token: str = Header("")) -> tuple[sqlite3.Row, dict]:
    r, d = merr(nr)
    if not hmac.compare_digest(r["token"], h(x_token)):
        raise HTTPException(404, "Kërkesa nuk u gjet.")
    return r, d


def ekipi(authorization: str = Header("")):
    try:
        exp, sig = authorization.removeprefix("Bearer ").split(".")
        ok = hmac.compare_digest(sig, hmac.new(SEKRETI.encode(), exp.encode(), "sha256").hexdigest()) and int(exp) > time.time()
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


@app.post("/kerkesat", status_code=201)
def krijo(k: Kerkese, request: Request):
    kufizo(request, "krijo", 20, 3600)
    if k.link and not re.match(r"https?://", k.link):
        raise HTTPException(422, "Linku duhet të fillojë me https://")
    d = k.model_dump(exclude={"photo"})
    d |= {"photo": ruaj_foto(k.photo), "depot_photo": None, "offers": [], "transport": 0, "customs": 0, "chosen": None, "dates": {"new": tani()}}
    token = secrets.token_urlsafe(24)
    with lock:
        cur = db.execute("INSERT INTO req(token,status,data) VALUES(?,?,?)", (h(token), "new", json.dumps(d, ensure_ascii=False)))
        db.commit()
    return {"token": token, **pamja(cur.lastrowid, "new", d, False)}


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
        return pamja(nr, "accepted", d, False)


@app.delete("/kerkesat/{nr}")
def fshi(nr: int, x_token: str = Header("")):
    """Klienti e fshin kërkesën me krejt të dhënat, përveç kur malli është duke u porositur."""
    with lock:
        r, d = klienti(nr, x_token)
        if r["status"] in ("paid", "depot", "transit", "customs"):
            raise HTTPException(409, "Porosia është në rrugë. Na telefono për ta ndryshuar.")
        fshi_foto(d["photo"]); fshi_foto(d["depot_photo"])
        db.execute("DELETE FROM req WHERE nr=?", (nr,)); db.commit()
    return {"ok": True}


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
    fj = os.environ.get("EKIPI_FJALEKALIMI", "")
    if len(fj) < 10 or not hmac.compare_digest(h(fj), h(b.password)):
        raise HTTPException(401, "Fjalëkalimi nuk është i saktë.")
    exp = str(int(time.time()) + 30 * 86400)
    return {"token": f"{exp}.{hmac.new(SEKRETI.encode(), exp.encode(), 'sha256').hexdigest()}"}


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
        return pamja(nr, "offered", d, True)


class Gjendja(BaseModel):
    status: str
    depot_photo: str | None = None


@app.patch("/ekipi/kerkesat/{nr}", dependencies=[Depends(ekipi)])
def gjendja(nr: int, g: Gjendja):
    with lock:
        r, d = merr(nr)
        st = r["status"]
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
        return pamja(nr, g.status, d, True)


# ---------- të tjera ----------
@app.get("/health")
def health():
    db.execute("SELECT 1")
    return {"ok": True}


@app.get("/privatesia", response_class=HTMLResponse)
def privatesia():
    return """<!doctype html><html lang=sq><meta charset=utf-8><meta name=viewport content="width=device-width"><title>Privatësia, Gjithçka nga Kina</title>
<body style="font:17px/1.6 system-ui;max-width:640px;margin:40px auto;padding:0 20px"><h1>Privatësia</h1>
<p>Ruajmë vetëm çka na duhet për porosinë: emrin, telefonin, qytetin, foton dhe përshkrimin e produktit. Nuk ka llogari, reklama ose gjurmim.</p>
<p>Të dhënat i sheh vetëm ekipi i Gjithçka nga Kina dhe nuk shiten.</p>
<p>Kërkesën e fshin vetë në aplikacion, te ekrani i porosisë. Gjatë transportit fshihet pasi të mbërrijë malli. Për pyetje: +383 46 998 000.</p>"""
