'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const asset = name => fs.readFileSync(path.join(__dirname, '../../inst/app/www', name), 'utf8');
const editor = asset('quipu-studio.js');
const formatStart = editor.indexOf('  function applyTextFormat(field, value) {');
const formatEnd = editor.indexOf('  function beginInlineTextEdit(', formatStart);
const eventsStart = editor.indexOf("  document.addEventListener('input', e => {");
const eventsEnd = editor.indexOf("  document.addEventListener('dblclick',", eventsStart);
assert.ok(formatStart > 0 && formatEnd > formatStart);
assert.ok(eventsStart > formatEnd && eventsEnd > eventsStart);

const window = {};
vm.runInNewContext(asset('quipu-studio-state.js'), {window});
vm.runInNewContext(asset('quipu-studio-sync.js'), {window, setTimeout, clearTimeout});
const studioState = window.QuipuStudioState.create();
assert.equal(studioState.insert({id:'title', type:'text', revision:0, color:'#000000'}), true);
studioState.selected = 'title';
const sent = [];
const studioSync = window.QuipuStudioSync.create({
  send(input, payload) {sent.push({input, payload}); return true;},
  timeoutMs: 30000
});
const events = new Map();
let displayed = '';
const context = {
  studioState, studioSync,
  inlineEdit: null, pendingText: null,
  getCurrentText: () => studioState.get(studioState.selected),
  recordHistory() {},
  drawStudio() {displayed = studioState.get('title').color;},
  updateTextToolbar() {},
  document: {addEventListener(name, handler) {events.set(name, handler);}}
};
vm.runInNewContext(editor.slice(formatStart, formatEnd) + '\n' +
  editor.slice(eventsStart, eventsEnd), context);
const fire = (type, id, value) => events.get(type)({target:{id, value}});

// The visible text changes before the picker closes or an ACK arrives.
fire('input', 'studio_font_color', '#2345ab');
assert.equal(displayed, '#2345ab');
assert.equal(studioState.get('title').color, '#2345ab');
assert.equal(sent.length, 1);
assert.equal(sent[0].input, 'studio_format_action');
assert.equal(sent[0].payload.field, 'color');
assert.equal(sent[0].payload.value, '#2345ab');

// Subsequent choices update the canvas immediately and queue only the latest color.
fire('input', 'studio_font_color', '#114488');
fire('input', 'studio_font_color', '#36aaee');
assert.equal(displayed, '#36aaee');
assert.equal(sent.length, 1);
fire('change', 'studio_font_color', '#36aaee');
assert.equal(sent.length, 1, 'input and change must not duplicate the same edit');
studioSync.acknowledge({id:'title', nonce:sent[0].payload.nonce,
  accepted:true, state:{revision:1}});
assert.equal(sent.length, 2);
assert.equal(sent[1].payload.value, '#36aaee');
assert.equal(sent[1].payload.base_revision, 1);
studioSync.acknowledge({id:'title', nonce:sent[1].payload.nonce,
  accepted:true, state:{revision:2}});
assert.equal(studioSync.hasPending(), false);

// change remains a fallback for browsers that emit it without an input event.
fire('change', 'studio_font_color', '#123456');
assert.equal(displayed, '#123456');
assert.equal(sent.length, 3);
studioSync.acknowledge({id:'title', nonce:sent[2].payload.nonce,
  accepted:true, state:{revision:3}});
fire('input', 'unrelated_input', '#ffffff');
assert.equal(studioState.get('title').color, '#123456');
console.log('Quipu studio color: OK');
