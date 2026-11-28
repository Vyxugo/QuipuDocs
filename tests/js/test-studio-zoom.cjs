'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname,
  '../../inst/app/www/quipu-studio.js'), 'utf8');
const positionStart = source.indexOf('  function hasCurrentTextImage(');
const positionEnd = source.indexOf('  // Keep existing DOM', positionStart);
assert.ok(positionStart >= 0 && positionEnd > positionStart);
const getElementPosition = vm.runInNewContext('(() => { const clamp = (n,a,b) => ' +
  'Math.max(a, Math.min(b,n)); ' + source.slice(positionStart, positionEnd) +
  '; return getElementPosition; })()');

const element = {type:'text',x:50,y:40,size:42,color:'#000000',
  text_width:0,text_height:0,alignment:'center',font:'serif'};
const node = {style:{}, classList:{toggle() {}}};
getElementPosition(node, element, {clientWidth:900});
assert.equal(node.style.fontSize, '37.8px');
getElementPosition(node, element, {clientWidth:0});
assert.equal(node.style.fontSize, '37.8px',
  'hidden canvas must not replace the font size with the minimum');
getElementPosition(node, element, {clientWidth:780});
assert.equal(node.style.fontSize, '32.76px');

const modeStart = source.indexOf('  function isPreviewMode() {');
const modeEnd = source.indexOf('  function getFittedWidth() {', modeStart);
assert.ok(modeStart >= 0 && modeEnd > modeStart);
const shell = {style:{display:''}};
const preview = {style:{display:'none'}};
let mode = 'preview';
let zoomUpdates = 0;
const context = {
  document:{querySelector() {return {value:mode};}},
  $id(id) {return id === 'studio_canvas_shell' ? shell :
    id === 'studio_exact_preview' ? preview : null;},
  inlineEdit:null,
  endInlineTextEdit() {},
  updateTextToolbar() {},
  applyCanvasZoom() {zoomUpdates++;}
};
vm.runInNewContext(source.slice(modeStart, modeEnd), context);
vm.runInNewContext('isPreviewMode()', context);
assert.equal(shell.style.display, 'none');
assert.equal(preview.style.display, 'block');
assert.equal(zoomUpdates, 0);
mode = 'edit';
vm.runInNewContext('isPreviewMode()', context);
assert.equal(shell.style.display, '');
assert.equal(preview.style.display, 'none');
assert.equal(zoomUpdates, 1,
  'returning to Edit must recalculate text sizes on the visible canvas');
console.log('Quipu studio zoom and hidden-canvas font sizes: OK');
