// Draws the Apple TV icons and top shelf pictures into App/Assets.xcassets.
// Needs Playwright: NODE_PATH=$(npm root -g) node tools/icons.mjs <MCR_MainLogo.svg> <heavy font.ttf>
import { createRequire } from "node:module";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
const { chromium } = createRequire(import.meta.url)("playwright");
const [logo, font] = process.argv.slice(2);
let mark = readFileSync(logo, "utf8")
  .replace(/^[\s\S]*?<svg/, "<svg")
  .replace(/width="100%" height="100%" viewBox="[^"]*"/, 'viewBox="0 0 3840 2160" class="mark"')
  .replace(/style="fill-rule:nonzero;"/g, 'fill="#fff"');
const face = `@font-face{font-family:L;src:url(data:font/ttf;base64,${readFileSync(font).toString("base64")})}`;
const root = "App/Assets.xcassets";
const info = { info: { author: "xcode", version: 1 } };
const json = (dir, o = {}) => {
  mkdirSync(dir, { recursive: true });
  writeFileSync(`${dir}/Contents.json`, JSON.stringify({ ...o, ...info }, null, 2) + "\n");
};
const browser = await chromium.launch();
{
  // Cut to the mark itself.
  const page = await browser.newPage();
  await page.setContent(mark);
  const box = await page.evaluate(() => {
    const svg = document.querySelector("svg");
    const all = [...svg.querySelectorAll("path")].map((p) => {
      const m = svg.getScreenCTM().inverse().multiply(p.getScreenCTM());
      const pts = Array.from({ length: 200 }, (_, i) => p.getPointAtLength((p.getTotalLength() * i) / 199).matrixTransform(m));
      return [Math.min(...pts.map((q) => q.x)), Math.min(...pts.map((q) => q.y)), Math.max(...pts.map((q) => q.x)), Math.max(...pts.map((q) => q.y))];
    });
    const [l, t, r, b] = [0, 1, 2, 3].map((i) => Math[i < 2 ? "min" : "max"](...all.map((a) => a[i])));
    return `${l - 8} ${t - 8} ${r - l + 16} ${b - t + 16}`;
  });
  mark = mark.replace('viewBox="0 0 3840 2160"', `viewBox="${box}"`);
  await page.close();
}
async function draw(file, w, h, scale, what) {
  const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
  const front = `<div class="f">${mark}<b>TV</b></div>`;
  await page.setContent(`<style>${face}*{margin:0}body{width:${w}px;height:${h}px;overflow:hidden;
    ${what === "front" || what === "mark" ? "" : "background:linear-gradient(160deg,#273443,#10151b 62%)"}}
    .f{height:100%;display:flex;align-items:center;justify-content:center;gap:${h * 0.07}px}
    .mark{height:${what === "mark" ? h : h * 0.56}px;width:auto;flex:none}
    b{font:400 ${h * 0.5}px/1 L;color:#fff;letter-spacing:.01em}</style>${what === "back" ? "" : what === "mark" ? `<div class="f">${mark}</div>` : front}`);
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: file, omitBackground: what === "front" || what === "mark" });
  await page.close();
}
json(root);
json(`${root}/Mark.imageset`, { images: [1, 2].map((s) => ({ idiom: "universal", filename: `mark@${s}x.png`, scale: `${s}x` })) });
for (const s of [1, 2]) await draw(`${root}/Mark.imageset/mark@${s}x.png`, 127, 120, s, "mark");
const brand = `${root}/Brand.brandassets`;
json(brand, {
  assets: [
    { filename: "App Icon - App Store.imagestack", idiom: "tv", role: "primary-app-icon", size: "1280x768" },
    { filename: "App Icon.imagestack", idiom: "tv", role: "primary-app-icon", size: "400x240" },
    { filename: "Top Shelf Image Wide.imageset", idiom: "tv", role: "top-shelf-image-wide", size: "2320x720" },
    { filename: "Top Shelf Image.imageset", idiom: "tv", role: "top-shelf-image", size: "1920x720" },
  ],
});
for (const [name, w, h, scales] of [["App Icon - App Store", 1280, 768, [1]], ["App Icon", 400, 240, [1, 2]]]) {
  const stack = `${brand}/${name}.imagestack`;
  json(stack, { layers: [{ filename: "Front.imagestacklayer" }, { filename: "Back.imagestacklayer" }] });
  for (const layer of ["Front", "Back"]) {
    json(`${stack}/${layer}.imagestacklayer`);
    const set = `${stack}/${layer}.imagestacklayer/Content.imageset`;
    json(set, { images: scales.map((s) => ({ idiom: "tv", filename: `${layer.toLowerCase()}@${s}x.png`, scale: `${s}x` })) });
    for (const s of scales) await draw(`${set}/${layer.toLowerCase()}@${s}x.png`, w, h, s, layer.toLowerCase());
  }
}
for (const [name, w] of [["Top Shelf Image Wide", 2320], ["Top Shelf Image", 1920]]) {
  const set = `${brand}/${name}.imageset`;
  json(set, { images: [1, 2].map((s) => ({ idiom: "tv", filename: `shelf@${s}x.png`, scale: `${s}x` })) });
  for (const s of [1, 2]) await draw(`${set}/shelf@${s}x.png`, w, 720, s, "shelf");
}
await browser.close();
