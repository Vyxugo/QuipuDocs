// Run optionally with: node tests/js/test-word-preview.cjs
// Simulates two overlapping Shiny responses. No browser or network needed.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const messages = {};
const callbacks = [];
const page = {offsetWidth: 1000};
const wrapper = {style: {}, querySelector: selector => selector === '.docx' ? page : null};
const viewer = {
  clientWidth: 650,
  children: [],
  replaceChildren(...children) { this.children = children; },
  querySelector: selector => selector === '.docx-wrapper' ? wrapper : null
};
const label = {textContent: ''};
const status = {textContent: '', classList: {toggle() {}}};
const nodes = {
  chasqui_docx_viewer: viewer,
  chasqui_zoom_label: label,
  chasqui_preview_status: status
};
const shiny = {addCustomMessageHandler(name, handler) {messages[name] = handler;}};
const context = {
  Shiny: shiny,
  window: {
    addEventListener() {},
    docx: {
      renderAsync(data, stage) {
        return new Promise(resolve => callbacks.push(() => {
          stage.childNodes = [{url: data.url}];
          resolve();
        }));
      }
    }
  },
  document: {
    getElementById(id) {return nodes[id] || null;},
    createElement() {return {childNodes: []};}
  },
  $() {return {on() {}};},
  fetch: async url => ({ok: true, arrayBuffer: async () => ({url})})
};
const script = path.resolve(__dirname, '../../inst/app/www/chasqui.js');
vm.runInNewContext(fs.readFileSync(script, 'utf8'), context);
const tick = () => new Promise(resolve => setTimeout(resolve, 0));

(async () => {
  const oldRequest = messages.chasqui_preview_load({mode: 'visual', url: 'old'});
  await tick();
  const newRequest = messages.chasqui_preview_load({mode: 'visual', url: 'new'});
  await tick();
  assert.equal(callbacks.length, 2);
  callbacks[1]();
  await newRequest;
  assert.equal(viewer.children[0].url, 'new');
  callbacks[0]();
  await oldRequest;
  assert.equal(viewer.children[0].url, 'new', 'an older render must not overwrite the current row');
  assert.equal(wrapper.style.zoom, '62%', 'zoom must be applied to the rendered document');
  assert.equal(label.textContent, '62%');
  console.log('Word preview race and Fit width: OK');
})().catch(error => {console.error(error); process.exitCode = 1;});
