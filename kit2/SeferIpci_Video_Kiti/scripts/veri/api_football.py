"""API-Football (api-sports.io) istemcisi - ÜCRETSİZ PLAN: günde 100 istek.
Her cevap veri_cache/ içine kaydedilir; aynı istek tekrar gelirse internete çıkmadan cache'ten okunur.
Kurulum: https://dashboard.api-football.com adresinden ücretsiz kayıt ol, anahtarı .env dosyasına yaz:
    API_FOOTBALL_KEY=xxxxxxxx
Kimlik numaralarını ilk kullanımda /leagues ve /teams aramasıyla DOĞRULA (aşağıdakiler tahmini).
"""
import os, json, time, hashlib, pathlib, urllib.request, urllib.parse
ROOT = pathlib.Path(__file__).resolve().parents[2]
CACHE = ROOT / "veri_cache"; CACHE.mkdir(exist_ok=True)
BASE = "https://v3.football.api-sports.io"
SUPER_LIG = 203      # doğrula: lig(search="Super Lig", country="Turkey")
BESIKTAS = 549       # doğrula: takim(search="Besiktas")

def _key():
    k = os.environ.get("API_FOOTBALL_KEY")
    env = ROOT / ".env"
    if not k and env.exists():
        for line in env.read_text().splitlines():
            if line.startswith("API_FOOTBALL_KEY="): k = line.split("=", 1)[1].strip()
    if not k: raise SystemExit("API_FOOTBALL_KEY yok (.env dosyasına ekle)")
    return k

def get(path, max_age_h=12, **params):
    """max_age_h: cache bu kadar saatten eskiyse yeniden çek. Biten sezon verisi için büyük ver."""
    q = urllib.parse.urlencode(sorted(params.items()))
    f = CACHE / (path.strip("/").replace("/", "_") + "_" + hashlib.md5(q.encode()).hexdigest()[:10] + ".json")
    if f.exists() and time.time() - f.stat().st_mtime < max_age_h * 3600:
        return json.loads(f.read_text(encoding="utf-8"))
    req = urllib.request.Request(f"{BASE}/{path.strip('/')}?{q}", headers={"x-apisports-key": _key()})
    with urllib.request.urlopen(req, timeout=30) as r:
        kalan = r.headers.get("x-ratelimit-requests-remaining")
        data = json.loads(r.read().decode("utf-8"))
    f.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"[api-football] {path} {params} -> kalan günlük istek: {kalan}")
    return data

def lig(**kw):            return get("leagues", 720, **kw)
def takim(**kw):          return get("teams", 720, **kw)
def puan_durumu(sezon, lig_id=SUPER_LIG):            return get("standings", 6, league=lig_id, season=sezon)
def fikstur(sezon, takim_id=BESIKTAS, **kw):        return get("fixtures", 6, team=takim_id, season=sezon, **kw)
def oyuncu(oyuncu_id, sezon):                       return get("players", 24, id=oyuncu_id, season=sezon)
def oyuncu_ara(isim, lig_id, sezon):                return get("players", 720, search=isim, league=lig_id, season=sezon)
def kadro(takim_id=BESIKTAS):                        return get("players/squads", 72, team=takim_id)
def mac_istatistik(fikstur_id):                      return get("fixtures/statistics", 9999, fixture=fikstur_id)
def mac_oyuncular(fikstur_id):                       return get("fixtures/players", 9999, fixture=fikstur_id)
def transferler(takim_id=BESIKTAS):                  return get("transfers", 24, team=takim_id)

if __name__ == "__main__":
    # Örnek: python api_football.py  -> Süper Lig puan durumu
    d = puan_durumu(2026)
    for t in d["response"][0]["league"]["standings"][0]:
        print(t["rank"], t["team"]["name"], t["points"])
