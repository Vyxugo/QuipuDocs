// Run with: node tests/js/test-studio-geometry.cjs
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const source = fs.readFileSync(path.join(__dirname, '../../inst/app/www/quipu-studio.js'), 'utf8');
const begin = source.indexOf('function hasCurrentTextImage(');
const end = source.indexOf('\n  // Keep existing DOM', begin);
assert.ok(begin >= 0 && end > begin, 'studio geometry implementation must exist');
const implementation = source.slice(begin, end);
const move = vm.runInNewContext('(() => { const clamp = (n,a,b) => Math.max(a, Math.min(b,n)); ' +
  implementation + '; return getElementPosition; })()');
const stage = {clientWidth: 900};
const element = {x: 22.5, y: 43.25, size: 24, text_width: 30, text_height: 12,
    alignment: 'left', type: 'text', color: '#000000', font: 'serif', bold: false, italic: false};
function styles(alignment) {
  const node = {style: {}, classList: {toggle() {}}};
  move(node, {...element, alignment}, stage);
  return node.style;
}
const left = styles('left');
for (const alignment of ['center', 'right', 'justify']) {
  const next = styles(alignment);
  assert.equal(next.left, left.left, 'alignment must not move X');
  assert.equal(next.top, left.top, 'alignment must not move Y');
  assert.equal(next.transform, 'translate(-50%, -50%)');
  assert.equal(next.width, left.width, 'alignment must not resize the explicit text box');
  assert.equal(next.height, left.height, 'alignment must not resize the explicit text box');
}
assert.equal(styles('left').left, '22.5%');
assert.equal(styles('left').top, '43.25%');
console.log('Quipu studio text-frame geometry and alignment: OK');
