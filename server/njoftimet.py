"""Njoftimet në iPhone (APNs) dhe karta e porosisë (Live Activity: ekrani i kyçur dhe Dynamic Island).

Variablat: APNS_KEY (përmbajtja e AuthKey_XXXX.p8 për APNs) dhe APNS_KEY_ID. Pa to, serveri punon njësoj pa njoftime.
"""
import json, logging, os, queue, re, threading, time

EKIPI = os.environ.get("APPLE_TEAM_ID", "BZLY382S54")
TEMA = "com.besnikbegunca.gjithcka"
ADRESA = os.environ.get("APNS_ADRESA", "https://api.push.apple.com")
HAPAT = ["paid", "depot", "transit", "customs", "delivered"]
KARTA_GJALLE = 8 * 3600  # iOS e mbyll kartën vetë pas 8 orësh
VDEKUR = {"BadDeviceToken", "DeviceTokenNotForTopic", "Unregistered", "ExpiredToken"}
log = logging.getLogger("uvicorn.error")

TEKSTET = {
    "offered": "Erdhi oferta",
    "paid": "Porosia u pagua",
    "depot": "Malli është te depoja në Kinë",
    "transit": "Porosia u nis për Kosovë",
    "customs": "Porosia është te dogana",
    "delivered": "Porosia mbërriti në Kosovë",
    "cancelled": "Kërkesa u anulua",
}


def euro(c: int) -> str:
    s = f"{c // 100:,}".replace(",", ".")
    return f"{s} €" if c % 100 == 0 else f"{s},{c % 100:02d} €"


def gati() -> bool:
    return bool(os.environ.get("APNS_KEY") and os.environ.get("APNS_KEY_ID"))


class Apns:
    def __init__(self):
        self._c, self._j, self._koha = None, "", 0.0

    def _jwt(self) -> str:
        if time.time() - self._koha > 2700:
            import jwt

            # Pranohet edhe kur rreshtat e çelësit janë prishur gjatë kopjimit.
            t = re.sub(r"-----[^-]+-----|\\n|\s", "", os.environ["APNS_KEY"])
            k = "-----BEGIN PRIVATE KEY-----\n" + "\n".join(t[i:i + 64] for i in range(0, len(t), 64)) + "\n-----END PRIVATE KEY-----\n"
            self._j = jwt.encode({"iss": EKIPI, "iat": int(time.time())}, k, algorithm="ES256", headers={"kid": os.environ["APNS_KEY_ID"].strip()})
            self._koha = time.time()
        return self._j

    def __call__(self, token: str, payload: dict, live: bool = False) -> tuple[int, str]:
        import httpx

        self._c = self._c or httpx.Client(http2=True, timeout=15)
        for prova in range(3):
            try:
                r = self._c.post(f"{ADRESA}/3/device/{token}", content=json.dumps(payload, ensure_ascii=False), headers={
                    "authorization": f"bearer {self._jwt()}",
                    "apns-topic": TEMA + (".push-type.liveactivity" if live else ""),
                    "apns-push-type": "liveactivity" if live else "alert",
                    "apns-priority": "10",
                    "apns-expiration": str(int(time.time()) + 86400),
                })
                if r.status_code < 500 and r.status_code != 429:
                    return r.status_code, "" if r.status_code == 200 else (r.json().get("reason", "") if r.content else "")
            except httpx.HTTPError as e:
                log.warning("apns: %s", type(e).__name__)
            time.sleep(2 ** prova)
        return 0, "pa lidhje"


class Njoftimet:
    """Radha dërgohet në sfond, që kërkesa e klientit ose e ekipit të mos presë Apple-in."""

    def __init__(self, db, lock, dergo=None):
        self.db, self.lock, self.dergo = db, lock, dergo or Apns()
        self.radha: queue.Queue = queue.Queue()
        with lock:
            db.execute("CREATE TABLE IF NOT EXISTS pajisja(token TEXT PRIMARY KEY, fillimi TEXT NOT NULL DEFAULT '', sesioni TEXT NOT NULL DEFAULT '', pare REAL NOT NULL)")
            db.execute("CREATE TABLE IF NOT EXISTS pajisja_req(token TEXT NOT NULL, nr INTEGER NOT NULL, PRIMARY KEY(token,nr))")
            db.execute("CREATE TABLE IF NOT EXISTS karta(token TEXT PRIMARY KEY, nr INTEGER NOT NULL, pare REAL NOT NULL)")
            db.commit()

    def nis(self):
        threading.Thread(target=self._puno, daemon=True).start()

    def _puno(self):
        if gati():
            try:
                k, a = self.dergo("0" * 64, {"aps": {"alert": "prova"}})
                log.info("apns: çelësi u pranua" if a == "BadDeviceToken" else f"apns: çelësi NUK u pranua ({k} {a})")
            except Exception as e:
                log.error("apns: çelësi nuk lexohet (%s)", type(e).__name__)
        else:
            log.info("apns: pa çelës, njoftimet janë të fikura")
        while True:
            f, a = self.radha.get()
            try:
                f(*a)
            except Exception:
                log.exception("njoftimet")

    def _shto(self, f, *a):
        if gati():
            self.radha.put((f, a))

    # ---------- regjistrimi ----------
    def regjistro(self, token: str, fillimi: str, sesioni: str, nrs: list[int]):
        with self.lock:
            self.db.execute("INSERT INTO pajisja VALUES(?,?,?,?) ON CONFLICT(token) DO UPDATE SET fillimi=excluded.fillimi, sesioni=excluded.sesioni, pare=excluded.pare", (token, fillimi, sesioni, time.time()))
            self.db.execute("DELETE FROM pajisja_req WHERE token=?", (token,))
            self.db.executemany("INSERT OR IGNORE INTO pajisja_req VALUES(?,?)", [(token, n) for n in nrs])
            self.db.commit()

    def harro(self, token: str):
        with self.lock:
            for t in ("pajisja", "pajisja_req", "karta"):
                self.db.execute(f"DELETE FROM {t} WHERE token=?", (token,))
            self.db.commit()

    def karta(self, nr: int, token: str):
        with self.lock:
            self.db.execute("INSERT INTO karta VALUES(?,?,?) ON CONFLICT(token) DO UPDATE SET nr=excluded.nr", (token, nr, time.time()))
            self.db.commit()

    def fshi_kerkesen(self, nr: int):
        with self.lock:
            self.db.execute("DELETE FROM pajisja_req WHERE nr=?", (nr,))
            self.db.execute("DELETE FROM karta WHERE nr=?", (nr,))

    def _q(self, sql: str, *a) -> list:
        with self.lock:
            return self.db.execute(sql, a).fetchall()

    # ---------- ngjarjet ----------
    def klientit(self, nr: int, status: str, d: dict):
        """Gjendja e re: njoftim te klienti dhe lëvizja e kartës."""
        if status in TEKSTET:
            trupi = d["title"]
            if status == "offered":
                trupi += f": {euro(min(o['price'] for o in d['offers']) + d['transport'] + d['customs'])} deri në Kosovë."
            self._shto(self._njofto_klientin, nr, TEKSTET[status], trupi)
        self.levize(nr, status, d)

    def fatura(self, nr: int, fnr: str, titulli: str, nenshkruar: bool):
        self._shto(self._njofto_klientin, nr, "Fatura është gati" if nenshkruar else "Nënshkruaje faturën", f"Nr. {fnr}, {titulli}")

    def levize(self, nr: int, status: str, d: dict):
        if status in HAPAT or status == "cancelled":
            self._shto(self._karta, nr, status, d["title"], d.get("arrin", ""))

    def ekipit(self, sesioni: str, titulli: str, trupi: str, nr: int):
        self._shto(self._njofto_ekipin, sesioni, titulli, trupi, nr)

    # ---------- dërgimi (në sfond) ----------
    def _alert(self, token: str, titulli: str, trupi: str, lloji: str, nr: int):
        k, a = self.dergo(token, {"aps": {"alert": {"title": titulli, "body": trupi[:200]}, "sound": "default", "thread-id": f"{lloji}-{nr}"}, "lloji": lloji, "nr": nr})
        if k == 410 or a in VDEKUR:
            self.harro(token)
        elif k != 200:
            log.warning("apns: %s %s", k, a)

    def _njofto_klientin(self, nr, titulli, trupi):
        for r in self._q("SELECT token FROM pajisja_req WHERE nr=?", nr):
            self._alert(r["token"], titulli, trupi, "porosia", nr)

    def _njofto_ekipin(self, sesioni, titulli, trupi, nr):
        for r in self._q("SELECT token FROM pajisja WHERE sesioni=? AND sesioni<>''", sesioni):
            self._alert(r["token"], titulli, trupi, "ekipi", nr)

    def _karta(self, nr, status, titulli, arrin):
        fund = status in ("delivered", "cancelled")
        tani = int(time.time())
        gjendja = {"hapi": HAPAT.index(status) if status in HAPAT else 0, "arrin": arrin}
        gjalle = 0
        for r in self._q("SELECT * FROM karta WHERE nr=?", nr):
            aps = {"timestamp": tani, "event": "end" if fund else "update", "content-state": gjendja}
            if fund:
                aps["dismissal-date"] = tani + (4 * 3600 if status == "delivered" else 0)
            k, a = self.dergo(r["token"], {"aps": aps}, True)
            vjeter = time.time() - r["pare"] > KARTA_GJALLE
            if fund or vjeter or k == 410 or a in VDEKUR:
                self.harro(r["token"])
            elif k == 200:
                gjalle += 1
        if fund or gjalle:
            return
        # Karta e mëparshme u mbyll (ose s'ka pasur): iOS 17.2+ e hap prapë edhe kur aplikacioni është i mbyllur.
        for r in self._q("SELECT p.token, p.fillimi FROM pajisja p JOIN pajisja_req q ON q.token=p.token WHERE q.nr=? AND p.fillimi<>''", nr):
            k, a = self.dergo(r["fillimi"], {"aps": {
                "timestamp": tani, "event": "start", "content-state": gjendja, "attributes-type": "PorosiaAttributes",
                "attributes": {"nr": nr, "titulli": titulli[:60]}, "alert": {"title": TEKSTET[status], "body": titulli[:100]},
            }}, True)
            if k == 410 or a in VDEKUR:
                with self.lock:
                    self.db.execute("UPDATE pajisja SET fillimi='' WHERE token=?", (r["token"],)); self.db.commit()
            elif k != 200:
                log.warning("apns karta: %s %s", k, a)
