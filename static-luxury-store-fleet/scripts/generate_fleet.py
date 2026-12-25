#!/usr/bin/env python3
import argparse, hashlib, json, random, re
from pathlib import Path

ADJ=["Aurelia","Velour","Sable","Nocturne","Elysian","Opaline","Vesper","Lumiere","Citrine","Marcelline","Solenne","Astral","Ivory","Calista","Seraphine"]
NOUN=["Maison","Atelier","Collective","Gallery","House","Edit","Vault","Society","Mercantile","Studio","Archive","Boutique"]
PALETTES=[("#111111","#f6f0e8","#b79b62"),("#15211d","#f2eadf","#9b7c4b"),("#241b25","#f7f1ea","#c1a06c"),("#0f1c2e","#f5f2ec","#a98a55"),("#2a1714","#f4ece3","#c49a6c")]
FONTS=[("Cormorant Garamond","Inter"),("Playfair Display","Source Sans 3"),("Bodoni Moda","Manrope"),("DM Serif Display","DM Sans")]

def slugify(s): return re.sub(r'[^a-z0-9]+','-',s.lower()).strip('-')
def stable_rng(seed, i): return random.Random(int(hashlib.sha256(f"{seed}:{i}".encode()).hexdigest()[:16],16))

def main():
 p=argparse.ArgumentParser(); p.add_argument('--count',type=int,default=100); p.add_argument('--seed',default='luxury-fleet-2026'); p.add_argument('--domain',default='shops.example.com'); p.add_argument('--catalog',default='catalog/catalog.json'); p.add_argument('--out',default='dist'); a=p.parse_args()
 catalog=json.loads(Path(a.catalog).read_text()); out=Path(a.out); out.mkdir(parents=True,exist_ok=True)
 stores=[]; used=set()
 for i in range(a.count):
  r=stable_rng(a.seed,i); name=f"{r.choice(ADJ)} {r.choice(NOUN)}"; base=slugify(name); slug=base
  n=2
  while slug in used: slug=f"{base}-{n}"; n+=1
  used.add(slug); bg,fg,accent=r.choice(PALETTES); heading,body=r.choice(FONTS); layout=r.choice(['editorial','gallery','minimal'])
  store={'id':slug,'name':name,'host':f'{slug}.{a.domain}','theme':{'background':bg,'foreground':fg,'accent':accent,'heading':heading,'body':body,'layout':layout}}
  stores.append(store); d=out/'sites'/slug; d.mkdir(parents=True,exist_ok=True)
  (d/'store.json').write_text(json.dumps(store,indent=2))
  (d/'catalog.json').write_text(json.dumps(catalog,indent=2))
  (d/'index.html').write_text(render(store))
 (out/'stores.json').write_text(json.dumps(stores,indent=2))
 (out/'host-map.json').write_text(json.dumps({s['host']:s['id'] for s in stores},indent=2))
 Path('terraform/generated-stores.auto.tfvars.json').write_text(json.dumps({'store_host_map':{s['host']:s['id'] for s in stores}},indent=2))
 print(f'Generated {len(stores)} stores in {out}')

def render(s):
 t=s['theme']; return f"""<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{s['name']}</title><link rel="preconnect" href="https://fonts.googleapis.com"><link href="https://fonts.googleapis.com/css2?family={t['heading'].replace(' ','+')}:wght@500;600&family={t['body'].replace(' ','+')}:wght@400;600&display=swap" rel="stylesheet"><style>body{{margin:0;background:{t['background']};color:{t['foreground']};font-family:'{t['body']}'}}header{{padding:28px 5vw;border-bottom:1px solid {t['accent']}}}h1,h2{{font-family:'{t['heading']}'}}main{{padding:5vw}}#products{{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:28px}}article{{background:#fff;color:#171717;padding:18px}}img{{width:100%;aspect-ratio:1;object-fit:cover}}button{{background:{t['accent']};border:0;padding:12px 18px;font-weight:600;cursor:pointer}}</style></head><body><header><h1>{s['name']}</h1></header><main><h2>Private Collection</h2><div id="products"></div></main><script>
const STORE={json.dumps(s)};
fetch('./catalog.json').then(r=>r.json()).then(c=>{{document.querySelector('#products').innerHTML=c.products.map(p=>`<article><img src="${{p.image}}" alt=""><h2>${{p.name}}</h2><p>${{p.description}}</p><p>$${{(p.price_cents/100).toLocaleString()}}</p><button onclick="checkout('${{p.sku}}')">Purchase</button></article>`).join('')}});
async function checkout(sku){{const r=await fetch(window.CHECKOUT_API||'/api/checkout',{{method:'POST',headers:{{'content-type':'application/json'}},body:JSON.stringify({{store_id:STORE.id,sku,quantity:1,success_url:location.origin+'/?paid=1',cancel_url:location.href}})}}); const x=await r.json(); if(!r.ok) return alert(x.message||'Checkout unavailable'); location.href=x.checkout_url;}}
</script></body></html>"""
if __name__=='__main__': main()
