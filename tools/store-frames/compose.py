import asyncio, sys, json, os, base64
from playwright.async_api import async_playwright

TPL = '''<!DOCTYPE html><html><head><meta charset="utf-8"><style>
html,body{{margin:0;padding:0;background:{bg}}}
.c{{width:{W}px;height:{H}px;box-sizing:border-box;padding:{top}px {pad}px {bot}px;display:flex;flex-direction:column;align-items:stretch;
 position:relative;overflow:hidden;background:{bg};font-family:Inter,sans-serif}}
.glow{{position:absolute;left:50%;top:{gy}px;width:{gw}px;height:{gw}px;margin-left:-{gh}px;border-radius:50%;
 background:{glow}}}
.k{{position:relative;font-size:{ks}px;font-weight:600;letter-spacing:{kl}px;color:{kc}}}
h1{{position:relative;margin:{hm}px 0 0;font-family:Roboto,sans-serif;font-stretch:75%;font-weight:800;font-size:{hs}px;line-height:.96;color:{hc};letter-spacing:-1px}}
h1 em{{font-style:normal;color:{ec}}}
.s{{position:relative;margin-top:{sm}px;font-size:{ss}px;line-height:1.28;font-weight:500;color:{sc}}}
.dw{{position:relative;flex:1;min-height:0;margin-top:{dm}px;display:flex;justify-content:center;align-items:flex-start}}
.d{{height:100%;aspect-ratio:{ar};border-radius:{dr}px;overflow:hidden;border:{db}px solid #2E2E2E;
 box-shadow:0 0 0 {db2}px #121212,0 50px 140px rgba(0,0,0,{sh});background:#0A0A0A}}
.d img{{display:block;width:100%;height:100%;object-fit:cover}}
</style></head><body><div class="c"><div class="glow"></div>
<div class="k">{kicker}</div><h1>{title}</h1><div class="s">{sub}</div>
<div class="dw"><div class="d"><img src="data:image/png;base64,{img}"></div></div></div></body></html>'''

async def main(jobs):
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for j in jobs:
            W, H = j['w'], j['h']
            f = W / 1320
            from PIL import Image
            iw, ih = Image.open(j['src']).size
            lime = j.get('theme') == 'lime'
            colors = dict(bg='#D7FF3A' if lime else '#0A0A0A',
                glow='radial-gradient(circle,rgba(255,255,255,.35) 0%,rgba(255,255,255,0) 60%)' if lime else 'radial-gradient(circle,rgba(215,255,58,.22) 0%,rgba(215,255,58,.07) 36%,rgba(215,255,58,0) 66%)',
                kc='#14180A' if lime else '#D7FF3A', hc='#0A0A0A' if lime else '#fff', ec='#0A0A0A' if lime else '#D7FF3A',
                sc='#2D3310' if lime else '#B8B8B8', sh='.35' if lime else '.85')
            html = TPL.format(**colors, W=W, H=H, top=int(150*f), pad=int(92*f), bot=int(110*f),
                ks=int(38*f), kl=int(8*f), hm=int(26*f), hs=int(156*f), sm=int(30*f), ss=int(50*f), dm=int(80*f),
                ar=f"{iw}/{ih}", dr=int(92*f), db=int(5*f), db2=int(12*f),
                gy=int(900*f), gw=int(2100*f), gh=int(1050*f),
                kicker=j['kicker'], title=j['title'], sub=j['sub'],
                img=base64.b64encode(open(j['src'],'rb').read()).decode())
            pg = await b.new_page(viewport={'width': W, 'height': H}, device_scale_factor=1)
            await pg.set_content(html)
            await pg.wait_for_timeout(250)
            os.makedirs(os.path.dirname(j['out']), exist_ok=True)
            await pg.screenshot(path=j['out'], type='jpeg', quality=92, clip={'x':0,'y':0,'width':W,'height':H})
            await pg.close()
        await b.close()

asyncio.run(main(json.load(open(sys.argv[1]))))
