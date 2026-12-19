// Renders AppIcon.svg into AppIcon.iconset/ (the ten PNGs iconutil expects).
// Run after editing the SVG: node macos/WerkbankPro/icon/render.mjs
// Needs Playwright with Chromium (developer machines and cloud sessions); CI uses the committed PNGs.
import { readFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const { chromium } = createRequire(import.meta.url)('playwright');
const here = dirname(fileURLToPath(import.meta.url));
const svg = readFileSync(join(here, 'AppIcon.svg'), 'utf8');
const out = join(here, 'AppIcon.iconset');
mkdirSync(out, { recursive: true });

// [file, pixels]; 16 px and 16@2x show the #small group (no badge).
const sizes = [16, 32, 128, 256, 512].flatMap((s) => [
  [`icon_${s}x${s}.png`, s],
  [`icon_${s}x${s}@2x.png`, 2 * s],
]);

const browser = await chromium.launch();
const page = await browser.newPage();
for (const [file, px] of sizes) {
  const small = file.startsWith('icon_16x16');
  await page.setViewportSize({ width: px, height: px });
  await page.setContent(
    `<style>html,body{margin:0;background:transparent}svg{display:block;width:${px}px;height:${px}px}` +
      (small ? '#large{display:none}#small{display:inline}' : '') +
      `</style>${svg}`,
  );
  await page.screenshot({ path: join(out, file), omitBackground: true });
  console.log(file, px);
}
await browser.close();
