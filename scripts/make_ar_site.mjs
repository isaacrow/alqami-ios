// Builds the "no app needed" AR site: scan a QR label with the iPhone Camera and the object opens in AR Quick Look,
// Apple's built-in viewer, with its name, period and museum in the banner. A button opens it in Alqami when the
// app is installed (alqami://artifact/<id>).
//
// Usage: node scripts/make_ar_site.mjs <site_url> <out_dir>
//   <out_dir>/models/ must already hold the real-size USDZ files (scripts/usdz_real_size.py).
// Writes: index.html, ar/<id>/index.html for every object and monument, qr/<id>.svg, and labels.html to print.
import fs from 'node:fs';
import path from 'node:path';
import QRCode from 'qrcode';

const [siteArg, out] = process.argv.slice(2);
const site = siteArg.replace(/\/$/, '');
const artifacts = JSON.parse(fs.readFileSync('Alqami/Resources/Data/artifacts.json', 'utf8'));
const monuments = JSON.parse(fs.readFileSync('Alqami/Resources/Data/iraq-monuments.json', 'utf8'));
const safe = (id) => id.replace(/[^A-Za-z0-9._-]/g, '_');
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

const items = [
  ...artifacts.map((a) => ({
    id: a.id, kind: 'artifact', file: `${safe(a.id)}.usdz`, image: a.image,
    titleAr: a.title.ar, titleEn: a.title.en, lineAr: a.period.ar, lineEn: a.period.en,
    placeAr: a.institution.ar, placeEn: a.institution.en, textAr: a.description.ar, textEn: a.description.en,
    rows: [a.dimensions, a.material?.ar, a.itemCode].filter(Boolean),
  })),
  ...monuments.map((m) => ({
    id: m.id, kind: 'monument', file: m.model, image: m.imageURL,
    titleAr: m.nameAr ?? m.nameEn, titleEn: m.nameEn ?? m.nameAr, lineAr: `الارتفاع ${Math.round(m.height ?? 0)} م`,
    lineEn: `${Math.round(m.height ?? 0)} m tall`, placeAr: 'العراق', placeEn: 'Iraq', textAr: m.summaryAr, textEn: m.summaryEn,
    rows: [m.isWorldHeritage ? 'UNESCO World Heritage Site' : null].filter(Boolean),
  })),
].filter((item) => fs.existsSync(path.join(out, 'models', item.file)));

const style = `
  :root { color-scheme: dark; --gold: #d9b062; --ink: #0d0b08; --card: #1c1812; }
  * { box-sizing: border-box; }
  body { margin: 0; font: 17px/1.5 -apple-system, "SF Arabic", system-ui, sans-serif; background: var(--ink); color: #f3ede2; }
  main { max-width: 680px; margin: 0 auto; padding: 24px 18px 48px; }
  .brand { color: var(--gold); font-weight: 700; letter-spacing: .02em; }
  h1 { font-size: 30px; line-height: 1.2; margin: 10px 0 4px; }
  .line { color: #c9bfae; margin: 0; }
  .ar { display: block; position: relative; margin: 20px 0; border-radius: 22px; overflow: hidden; background: var(--card); }
  .ar img { display: block; width: 100%; aspect-ratio: 4 / 3; object-fit: cover; }
  .ar span { position: absolute; inset: auto 12px 12px auto; background: var(--gold); color: var(--ink);
             font-weight: 700; padding: 10px 16px; border-radius: 999px; }
  .rows { background: var(--card); border-radius: 18px; padding: 14px 18px; color: #d8cfbf; font-size: 15px; }
  .open { display: block; text-align: center; margin: 18px 0; padding: 14px; border-radius: 16px; border: 1px solid var(--gold);
          color: var(--gold); text-decoration: none; font-weight: 600; }
  .en { direction: ltr; text-align: left; color: #bdb3a3; }
  ul.grid { list-style: none; padding: 0; display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 12px; }
  ul.grid a { display: block; color: inherit; text-decoration: none; background: var(--card); border-radius: 16px; padding: 10px; }
  ul.grid img { width: 100%; aspect-ratio: 1; object-fit: cover; border-radius: 10px; }
`;

function page(item) {
  const ql = new URLSearchParams({
    checkoutTitle: item.titleAr,
    checkoutSubtitle: [item.lineAr, item.placeAr].filter(Boolean).join(' · '),
    callToAction: 'افتح في علقمي',
    canonicalWebPageURL: `${site}/ar/${safe(item.id)}/`,
  });
  return `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(item.titleAr)} · علقمي</title>
<meta property="og:title" content="${esc(item.titleAr)}"><meta property="og:image" content="${esc(item.image)}">
<style>${style}</style></head><body><main>
<div class="brand">علقمي · Alqami</div>
<h1>${esc(item.titleAr)}</h1>
<p class="line">${esc([item.lineAr, item.placeAr].filter(Boolean).join(' · '))}</p>
<a class="ar" rel="ar" href="../../models/${item.file}#${ql.toString().replace(/\+/g, '%20')}">
  <img src="${esc(item.image)}" alt="${esc(item.titleAr)}"><span>شاهده بالواقع المعزز</span></a>
${item.textAr ? `<p>${esc(item.textAr)}</p>` : ''}
${item.rows.length ? `<div class="rows">${item.rows.map(esc).join('<br>')}</div>` : ''}
<a class="open" id="open" href="alqami://${item.kind}/${encodeURIComponent(item.id)}">افتح في تطبيق علقمي · Open in Alqami</a>
<div class="en"><h2>${esc(item.titleEn)}</h2><p>${esc([item.lineEn, item.placeEn].filter(Boolean).join(' · '))}</p>
${item.textEn ? `<p>${esc(item.textEn)}</p>` : ''}</div>
</main>
<script>
// AR Quick Look's banner button: open the record in the app when it's installed.
document.querySelector('a[rel=ar]').addEventListener('message', (e) => {
  if (e.data === '_apple_ar_quicklook_button_tapped') location.href = document.getElementById('open').href;
}, false);
</script></body></html>`;
}

fs.mkdirSync(path.join(out, 'qr'), { recursive: true });
for (const item of items) {
  const dir = path.join(out, 'ar', safe(item.id));
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'index.html'), page(item));
  fs.writeFileSync(path.join(out, 'qr', `${safe(item.id)}.svg`),
    await QRCode.toString(`${site}/ar/${safe(item.id)}/`, { type: 'svg', margin: 1, errorCorrectionLevel: 'M' }));
}

fs.writeFileSync(path.join(out, 'index.html'), `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>علقمي · AR</title><style>${style}</style></head>
<body><main><div class="brand">علقمي · Alqami</div><h1>المتحف بالواقع المعزز</h1>
<p class="line">${items.length} قطعة ومعلماً. اضغط على أي منها لتراه في غرفتك، بلا تطبيق.</p>
<ul class="grid">${items.map((i) => `<li><a href="ar/${safe(i.id)}/"><img src="${esc(i.image)}" alt=""><div>${esc(i.titleAr)}</div></a></li>`).join('')}</ul>
<p><a class="open" href="labels.html">ملصقات QR للطباعة · Printable QR labels</a></p></main></body></html>`);

fs.writeFileSync(path.join(out, 'labels.html'), `<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8">
<title>ملصقات علقمي</title><style>
  body { font: 12px -apple-system, system-ui, sans-serif; margin: 10mm; }
  .sheet { display: grid; grid-template-columns: repeat(3, 1fr); gap: 6mm; }
  .label { border: 1px solid #ccc; border-radius: 3mm; padding: 4mm; text-align: center; break-inside: avoid; }
  .label img { width: 38mm; height: 38mm; } .t { font-weight: 700; margin-top: 2mm; } .s { color: #555; }
</style></head><body><div class="sheet">${items.map((i) => `<div class="label"><img src="qr/${safe(i.id)}.svg" alt="">
<div class="t">${esc(i.titleAr)}</div><div class="s">${esc(i.titleEn)}</div><div class="s">امسح بكاميرا iPhone · Scan with your iPhone camera</div></div>`).join('')}
</div></body></html>`);

console.log('pages', items.length);
