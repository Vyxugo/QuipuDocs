'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const base = path.join(__dirname, '../..');
const css = fs.readFileSync(path.join(base, 'inst/app/www/quipu.css'), 'utf8');
const renderer = fs.readFileSync(path.join(base, 'R/certificate_render.R'), 'utf8');
const studio = fs.readFileSync(path.join(base, 'inst/app/www/quipu-studio.js'), 'utf8');
const studioRule = css.match(/\.qp-studio-object-text\s*\{[^}]*\}/);
assert.ok(studioRule, 'studio text style must exist');
const cssHeight = Number(studioRule[0].match(/line-height\s*:\s*([0-9.]+)/)?.[1]);
const renderHeight = Number(renderer.match(/\.certificate_text_line_height <- function\(size\) \{[^}]*ceiling\(size \* ([0-9.]+)\)/)?.[1]);
assert.ok(Number.isFinite(cssHeight) && cssHeight > 1);
assert.equal(renderHeight, cssHeight,
  'Edit and Preview must use the same relative text line spacing');
assert.match(renderer, /row_height <- max\(line_height, as.integer\(ceiling\(font_size \* 1\.8\)\)\)/,
  'Preview must allocate extra glyph space independently of line spacing');
assert.match(studio, /\(el\.size \|\| 24\) \* stage\.clientWidth \/ 1000/,
  'studio font size must remain relative to the template width');
console.log('Quipu certificate typography contracts: OK');
