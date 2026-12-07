import { readFileSync } from "node:fs";

const page = readFileSync(new URL("../app/page.tsx", import.meta.url), "utf8");
const hero = readFileSync(new URL("../components/MotionHero.tsx", import.meta.url), "utf8");
const playground = readFileSync(new URL("../components/NotebookPlayground.tsx", import.meta.url), "utf8");
const css = readFileSync(new URL("../app/brand-overrides.css", import.meta.url), "utf8");

const required = [
  ["homepage renders the product-led showcase", /<MotionHero\s*\/?\s*>/.test(page)],
  ["homepage metadata describes the digital notebook", /open-source, local-first digital notebook/i.test(page)],
  ["homepage includes the feature story", /goodnotes-feature-grid/.test(hero) && /Natural handwriting/.test(hero)],
  ["homepage includes real workflow explanations", /goodnotes-workflow-grid/.test(hero) && /PDF reading & annotation/.test(hero)],
  ["interactive notebook demo is present and labelled honestly", /NotebookPlayground/.test(hero) && /not a live connection to the Snotee app/.test(playground)],
  ["privacy and local-first positioning is visible", /goodnotes-privacy/.test(hero) && /User-controlled encrypted/.test(hero)],
  ["responsive Goodnotes-inspired design tokens are present", /--sage:\s*#6e8768/.test(css) && /\.goodnotes-hero/.test(css) && /@media\(max-width:760px\)/.test(css)],
  ["reduced-motion preferences are respected", /prefers-reduced-motion:reduce/.test(css)]
];
const forbidden = [
  ["legacy espresso theme is still enforced", /--bg:\s*#160f0b/.test(css)],
  ["old homepage-only hero is still required", /template-hero/.test(hero)]
];
let failed = false;
for (const [label, ok] of required) {
  console.log((ok ? "PASS " : "FAIL ") + label);
  if (!ok) failed = true;
}
for (const [label, found] of forbidden) {
  console.log((found ? "FAIL " : "PASS ") + label);
  if (found) failed = true;
}
if (failed) {
  console.error("Build blocked: Snotee showcase requirements are not satisfied.");
  process.exit(1);
}
