"""Wikimedia Commons'tan SERBEST LİSANSLI görsel arar ve indirir (oyuncu, stat, arma vb.).
Kullanım: python commons_indir.py "Fares Ghedjemis" 5
Her görselin lisans ve yazar bilgisi yanına .txt olarak kaydedilir -> video açıklamasına kaynak olarak yaz.
Getty/AA/Reuters gibi ajans fotoğrafları telifli: onları kullanmadan önce Sefer'e sor.
"""
import sys, json, pathlib, urllib.request, urllib.parse
q, n = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 5
out = pathlib.Path(__file__).resolve().parents[2] / "girdiler" / "gorseller" / q.replace(" ", "_"); out.mkdir(parents=True, exist_ok=True)
api = "https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode({
    "action": "query", "format": "json", "generator": "search", "gsrsearch": f"filetype:bitmap {q}",
    "gsrnamespace": 6, "gsrlimit": n, "prop": "imageinfo", "iiprop": "url|extmetadata", "iiurlwidth": 1600})
H = {"User-Agent": "SeferIpciVideoKiti/1.0 (YouTube futbol analiz kanali)"}
data = json.loads(urllib.request.urlopen(urllib.request.Request(api, headers=H)).read())
for p in (data.get("query", {}).get("pages", {}) or {}).values():
    ii = p["imageinfo"][0]; md = ii.get("extmetadata", {})
    lis = md.get("LicenseShortName", {}).get("value", "?"); yazar = md.get("Artist", {}).get("value", "?")
    ad = p["title"].replace("File:", "").replace("/", "_")
    (out / ad).write_bytes(urllib.request.urlopen(urllib.request.Request(ii.get("thumburl", ii["url"]), headers=H)).read())
    (out / (ad + ".txt")).write_text(f"{p['title']}\nLisans: {lis}\nYazar: {yazar}\nKaynak: {ii['descriptionurl']}\n", encoding="utf-8")
    print("indirildi:", ad, "|", lis)
