"""Panorama store frames: 1320x2868 frames cut from one wide canvas.

Six frames.
Usage: python3 panorama.py <raw_dir> <out_dir> [lang ...]
raw_dir holds <lang>/6.9/<screen>.png from the appstore-shots branch.
Writes <out_dir>/<lang>/6.9/pNN-*.jpg and a contact sheet <out_dir>/<lang>-panorama.jpg.
"""
import base64, os, sys
from playwright.sync_api import sync_playwright
from PIL import Image

W, H, FW = 7920, 2868, 1320
LIME, INK = "#D7FF3A", "#0A0A0A"
HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = "/usr/share/fonts/truetype/google-fonts/ofl"

COPY = {
    "en": dict(
        h1=["YOUR", "SHOT,", "AT A", "<em>GLANCE.</em>"], s1="Dose day, estimated level<br>and weight. One screen.",
        st1="NO<br>ACCOUNT", k2="REMINDER", h2=["NEVER", "MISS", "<em>DOSE DAY.</em>"],
        nt="Dose day.", nb="You're ready. Press and hold the core to log.", na="Log dose",
        lh=0.93, big="–7.4 KG", k3="PROGRESS", h3=["WATCH", "THE SCALE", "<em>MOVE.</em>"], st3="PEN OR VIAL", now="now",
        k4="DOCTOR SUMMARY", h4=["TAKE IT", "TO YOUR", "<em>DOCTOR.</em>"], s4="Doses and weight change<br>on one PDF page.", st4="1 PAGE<br>PDF",
        k5="PHASE", h5=["SPOT THE", "<em>PLATEAU.</em>"], st5="A PHASE, NOT A FAILURE",
        k6="PRIVACY", h6=["YOUR LOG", "STAYS", "<em>HERE.</em>"], s6="No sign-up. Your records stay<br>on this phone. Serum does<br>not recommend doses."),
    "tr": dict(
        h1=["İĞNEN,", "TEK", "<em>BAKIŞTA.</em>"], s1="Doz günü, tahmini seviye<br>ve kilo. Tek ekranda.",
        st1="HESAP<br>YOK", k2="HATIRLATMA", h2=["DOZ", "GÜNÜNÜ", "<em>KAÇIRMA.</em>"],
        nt="Doz günü.", nb="Hazırsın. Çekirdeğe basılı tutup kaydet.", na="Dozu kaydet",
        lh=1.06, big="–7,4 KG", k3="İLERLEME", h3=["KİLONUN", "YÖNÜNÜ", "<em>GÖR.</em>"], st3="KALEM YA DA FLAKON", now="şimdi",
        k4="DOKTOR ÖZETİ", h4=["DOKTORUNA", "<em>GÖTÜR.</em>"], s4="Dozlar ve kilo değişimi<br>tek sayfa PDF’te.", st4="TEK<br>SAYFA",
        k5="EVRE", h5=["PLATOYU", "<em>TANI.</em>"], st5="BİR EVRE, HATA DEĞİL",
        k6="GİZLİLİK", h6=["GÜNLÜĞÜN", "TELEFONDA", "<em>KALIR.</em>"], s6="Üyelik yok. Kayıtların bu<br>telefonda kalır. Serum<br>doz önermez."),
}


def b64(path):
    return base64.b64encode(open(path, "rb").read()).decode()


def phone(img, x, y, w, rot):
    h = w * 2868 / 1320
    return (f'<div class="ph" style="left:{x}px;top:{y}px;width:{w}px;height:{h:.0f}px;transform:rotate({rot}deg)">'
            f'<img src="data:image/png;base64,{img}"></div>')


def cut(img, box, x, y, scale, rot, extra=""):
    """A piece of the real screen, lifted out of the phone."""
    x0, y0, x1, y1 = box
    w, h = (x1 - x0) * scale, (y1 - y0) * scale
    return (f'<div class="cut {extra}" style="left:{x}px;top:{y}px;width:{w:.0f}px;height:{h:.0f}px;transform:rotate({rot}deg);'
            f'background-image:url(data:image/png;base64,{img});background-size:{1320*scale:.0f}px auto;'
            f'background-position:-{x0*scale:.0f}px -{y0*scale:.0f}px"></div>')


def page(c, home, dose, journey, icon, dossier, phase, onb):
    o2, o3, o4, o5, o6 = FW, 2 * FW, 3 * FW, 4 * FW, 5 * FW
    # Drug-level sawtooth running under all three frames: black on lime, lime on black.
    pts = ("M -60 2330 L 640 2470 L 700 2190 L 1640 2360 L 1700 2110 L 2640 2300 L 2700 2080 L 3700 2260 L 3760 2060 L 4700 2240 L 4760 2040 L 5700 2230 L 5760 2020 L 6700 2210 L 6760 2000 L 7980 2200")
    return f'''<!DOCTYPE html><html><head><meta charset="utf-8"><style>
@font-face{{font-family:Anton;src:url(file://{FONTS}/anton/Anton-Regular.ttf)}}
@font-face{{font-family:Mono;src:url(file://{FONTS}/anonymouspro/AnonymousPro-Bold.ttf)}}
html,body{{margin:0;width:{W}px;height:{H}px;overflow:hidden;background:{INK}}}
.bg1{{position:absolute;left:0;top:0;width:{FW}px;height:{H}px;background:{LIME}}}
.glow{{position:absolute;width:1500px;height:1500px;border-radius:50%;background:radial-gradient(circle,rgba(215,255,58,.20),rgba(215,255,58,0) 65%)}}
svg{{position:absolute;left:0;top:0}}
.h{{position:absolute;font-family:Anton;font-size:262px;line-height:{c["lh"]};letter-spacing:-2px;text-transform:uppercase}}
.h em{{font-style:normal}}
.h.d em{{color:{LIME}}}
.k{{position:absolute;font-family:Mono;font-size:46px;letter-spacing:10px;color:{LIME}}}
.s{{position:absolute;font-family:Mono;font-size:52px;line-height:1.25;color:{INK}}}
.ph{{position:absolute;border-radius:150px;overflow:hidden;border:16px solid #1c1c1c;box-shadow:0 0 0 6px #3a3a3a,0 60px 160px rgba(0,0,0,.55);background:#000}}
.ph img{{width:100%;height:100%;display:block}}
.cut{{position:absolute;border-radius:52px;background-repeat:no-repeat;box-shadow:0 40px 120px rgba(0,0,0,.6)}}
.ring{{outline:8px solid {LIME};outline-offset:-2px}}
.orb{{border-radius:50%;box-shadow:0 0 180px 40px rgba(255,170,40,.35)}}
.paper{{border-radius:28px;box-shadow:0 60px 140px rgba(0,0,0,.45)}}
.round{{border-radius:50%;box-shadow:0 0 0 14px {INK},0 0 0 22px {LIME},0 40px 160px rgba(215,255,58,.45)}}
.st{{position:absolute;font-family:Anton;text-align:center;display:flex;align-items:center;justify-content:center}}
.nt{{position:absolute;width:1040px;border-radius:64px;background:#F4F4F4;padding:44px 48px;box-sizing:border-box;
 font-family:-apple-system,"Inter",sans-serif;color:#111;box-shadow:0 50px 140px rgba(0,0,0,.65)}}
.nt .top{{display:flex;align-items:center;gap:24px;font-size:38px;color:#555;letter-spacing:1px}}
.nt .top img{{width:76px;height:76px;border-radius:18px}}
.nt .top b{{flex:1;color:#333}}
.nt .t{{font-size:50px;font-weight:700;margin-top:26px}}
.nt .b{{font-size:46px;margin-top:8px;line-height:1.25}}
.nt .a{{margin-top:30px;border-top:2px solid #ddd;padding-top:26px;font-size:44px;font-weight:600;color:#111;text-align:center}}
</style></head><body>
<div class="bg1"></div><div class="bg1" style="left:{o4}px"></div>
<div class="glow" style="left:{o2+200}px;top:1300px"></div>
<div class="glow" style="left:{o3+100}px;top:1250px"></div>
<svg width="{W}" height="{H}"><defs>
<clipPath id="a"><rect x="0" y="0" width="{FW}" height="{H}"/><rect x="{o4}" y="0" width="{FW}" height="{H}"/></clipPath>
<clipPath id="b"><rect x="{FW}" y="0" width="{2*FW}" height="{H}"/><rect x="{o5}" y="0" width="{2*FW}" height="{H}"/></clipPath></defs>
<path d="{pts}" fill="none" stroke="{INK}" stroke-width="44" stroke-linejoin="round" clip-path="url(#a)"/>
<path d="{pts}" fill="none" stroke="{LIME}" stroke-width="44" stroke-linejoin="round" clip-path="url(#b)"/>
</svg>

<!-- 1 -->
<div class="h" style="left:84px;top:150px;color:{INK}">{"<br>".join(c["h1"])}</div>
<div class="s" style="left:92px;top:{150 + int(262*c["lh"])*len(c["h1"]) + 80}px">{c["s1"]}</div>
<div class="st" style="left:930px;top:250px;width:330px;height:330px;border-radius:50%;background:{INK};color:{LIME};font-size:78px;line-height:.95;transform:rotate(12deg)">{c["st1"]}</div>
{phone(home, 300, 1420, 880, -7)}
{cut(home, (72, 666, 1248, 1335), 40, 1640, 0.92, 4)}

<!-- 2 -->
<div class="k" style="left:{o2+92}px;top:170px">— {c["k2"]}</div>
<div class="h d" style="left:{o2+84}px;top:280px;color:#fff">{"<br>".join(c["h2"])}</div>
{phone(dose, o2+330, 1330, 860, 6)}
<div class="nt" style="left:{o2+150}px;top:1150px;transform:rotate(-3deg)">
 <div class="top"><img src="data:image/png;base64,{icon}"><b>SERUM</b><span>{c["now"]}</span></div>
 <div class="t">{c["nt"]}</div><div class="b">{c["nb"]}</div><div class="a">{c["na"]}</div></div>
{cut(dose, (255, 858, 1065, 1668), o2+420, 1800, 0.86, -8, "round")}

<!-- 3 -->
<div class="k" style="left:{o3+92}px;top:170px">— {c["k3"]}</div>
<div class="h d" style="left:{o3+84}px;top:280px;color:#fff">{"<br>".join(c["h3"])}</div>
<div class="st" style="right:{W-o3-FW+60}px;top:{280 + int(262*c["lh"])*3 - 150}px;white-space:nowrap;padding:18px 36px;background:{LIME};color:{INK};font-size:62px;transform:rotate(-6deg)">{c["st3"]}</div>
{phone(journey, o3+380, 1400, 860, -5)}
<div class="h" style="left:{o3+70}px;top:1330px;color:{LIME};font-size:300px;line-height:1;transform:rotate(-3deg)">{c["big"]}</div>
{cut(journey, (24, 770, 1296, 1200), o3+20, 1690, 1.0, 3, "ring")}
<!-- 4 -->
<div class="k" style="left:{o4+92}px;top:170px;color:{INK}">— {c["k4"]}</div>
<div class="h" style="left:{o4+84}px;top:280px;color:{INK}">{"<br>".join(c["h4"])}</div>
<div class="s" style="left:{o4+92}px;top:{280 + int(262*c["lh"])*len(c["h4"]) + 60}px">{c["s4"]}</div>
{phone(dossier, o4+250, 1520, 860, 7)}
{cut(dossier, (72, 396, 1248, 1218), o4+60, 1700, 1.0, -5, "paper")}
<div class="st" style="left:{o4+930}px;top:1520px;width:300px;height:300px;border-radius:50%;background:{INK};color:{LIME};font-size:74px;line-height:.95;transform:rotate(-12deg)">{c["st4"]}</div>

<!-- 5 -->
<div class="k" style="left:{o5+92}px;top:170px;color:#FFB020">— {c["k5"]}</div>
<div class="h d" style="left:{o5+84}px;top:280px;color:#fff">{"<br>".join(c["h5"])}</div>
{cut(phase, (480, 315, 840, 675), o5+860, 880, 1.05, 0, "orb")}
{phone(phase, o5+260, 1260, 860, -6)}
{cut(phase, (72, 1254, 1248, 1446), o5+40, 2040, 1.05, 4, "ring")}
<div class="st" style="left:{o5+90}px;top:{280 + int(262*c["lh"])*len(c["h5"]) + 70}px;white-space:nowrap;padding:18px 36px;background:#FFB020;color:{INK};font-size:62px;transform:rotate(-4deg)">{c["st5"]}</div>

<!-- 6 -->
<div class="k" style="left:{o6+92}px;top:170px">— {c["k6"]}</div>
<div class="h d" style="left:{o6+84}px;top:280px;color:#fff">{"<br>".join(c["h6"])}</div>
<div class="s" style="left:{o6+92}px;top:{280 + int(262*c["lh"])*len(c["h6"]) + 60}px;color:#BDBDBD;font-size:46px">{c["s6"]}</div>
{phone(onb, o6+360, 1560, 860, 6)}
{cut(onb, (330, 345, 990, 1005), o6+584, 1735, 0.78, -6, "round")}
</body></html>'''


def main():
    raw, out = sys.argv[1], sys.argv[2]
    langs = sys.argv[3:] or ["en", "tr"]
    icon = b64(os.path.join(HERE, "../../Serum/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))
    with sync_playwright() as p:
        b = p.chromium.launch()
        for lang in langs:
            d = f"{raw}/{lang}/6.9"
            html = page(COPY[lang], *[b64(f"{d}/{n}.png") for n in ("08-home-rich", "01-dose-day", "09-journey")], icon,
                        *[b64(f"{d}/{n}.png") for n in ("03-dossier", "04-phase", "07-onboarding")])
            pg = b.new_page(viewport={"width": W, "height": H}, device_scale_factor=1)
            tmp = os.path.abspath(f"{out}/.{lang}.html")
            os.makedirs(out, exist_ok=True)
            open(tmp, "w").write(html)
            pg.goto(f"file://{tmp}")
            pg.wait_for_timeout(400)
            full = f"{out}/.{lang}-full.png"
            pg.screenshot(path=full)
            pg.close()
            os.remove(tmp)
            im = Image.open(full).convert("RGB")
            names = ["glance", "reminder", "progress", "doctor", "plateau", "privacy"]
            frames = [im.crop((i * FW, 0, (i + 1) * FW, H)) for i in range(len(names))]
            for size, (w, h) in {"6.9": (1320, 2868), "6.5": (1242, 2688)}.items():
                os.makedirs(f"{out}/{lang}/{size}", exist_ok=True)
                for i, (name, fr) in enumerate(zip(names, frames)):
                    if size != "6.9":  # same width ratio; trim the few extra rows at the bottom
                        fr = fr.resize((w, round(H * w / FW))).crop((0, 0, w, h))
                    fr.save(f"{out}/{lang}/{size}/p{i+1:02d}-{name}.jpg", quality=92)
            # Contact sheet with store-like gaps.
            g, sw = 40, 600
            sh = Image.new("RGB", (len(frames) * (sw + g) + g, int(sw * H / FW) + 2 * g), "#e9e9e9")
            for i, fr in enumerate(frames):
                sh.paste(fr.resize((sw, int(sw * H / FW))), (g + i * (sw + g), g))
            sh.save(f"{out}/{lang}-panorama.jpg", quality=88)
            os.remove(full)
        b.close()


if __name__ == "__main__":
    main()
