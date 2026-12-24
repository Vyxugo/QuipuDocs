'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '../..');
const editor = fs.readFileSync(path.join(root, 'inst/app/www/quipu-studio.js'), 'utf8');
const ui = fs.readFileSync(path.join(root, 'inst/app/ui.R'), 'utf8');
const css = fs.readFileSync(path.join(root, 'inst/app/www/quipu.css'), 'utf8');
const start = editor.indexOf('  function updateSaveStatus() {');
const end = editor.indexOf('  function notifyMappingWaiters()', start);
assert.ok(start >= 0 && end > start);
assert.match(ui, /quipu_asset\("quipu-studio\.js"\)/);
assert.match(ui, /tags\$span\(id = "studio_save_status", class = "qp-studio-save-status",\s*hidden = "hidden"/);
assert.match(css, /\.qp-studio-save-status\[hidden\] \{display:none;\}/);

function setup() {
  const status = {hidden: true, textContent: '', dataset: {}};
  const retry = {hidden: true};
  let pending = false;
  const context = {
    syncStatus: 'saved',
    disconnected: false,
    pendingGuard: false,
    pendingSources: new Map(),
    pendingManual: new Map(),
    studioSync: {hasPending() {return pending;}},
    $id(id) {return id === 'studio_save_status' ? status : id === 'studio_retry' ? retry : null;},
    tr(key) {return ({'ui.browser.studio_saving':'Saving…',
      'ui.browser.studio_error':'Save failed',
      'ui.browser.studio_saved':'Saved'})[key] ?? key;}
  };
  vm.runInNewContext(editor.slice(start, end), context);
  return {context, status, retry, setPending(value) {pending = value;}};
}

test('A confirmed design leaves the toolbar status empty', () => {
  const {context, status, retry} = setup();
  context.updateSaveStatus();
  assert.equal(status.hidden, true);
  assert.equal(status.textContent, '');
  assert.equal(status.dataset.status, 'saved');
  assert.equal(retry.hidden, true);
});

test('Active edits show Saving and disappear after confirmation', () => {
  const {context, status, setPending} = setup();
  setPending(true);
  context.updateSaveStatus();
  assert.equal(status.hidden, false);
  assert.equal(status.textContent, 'Saving…');
  setPending(false);
  context.updateSaveStatus();
  assert.equal(status.hidden, true);
  assert.equal(status.textContent, '');
});

test('Pending mappings and confirmed exports show Saving', () => {
  const {context, status} = setup();
  context.pendingSources.set('fecha', {value:'fecha'});
  context.updateSaveStatus();
  assert.equal(status.textContent, 'Saving…');
  context.pendingSources.clear();
  context.pendingGuard = true;
  context.updateSaveStatus();
  assert.equal(status.hidden, false);
  context.pendingGuard = false;
  context.updateSaveStatus();
  assert.equal(status.hidden, true);
});

test('A synchronization error remains visible with Retry save', () => {
  const {context, status, retry} = setup();
  context.syncStatus = 'error';
  context.updateSaveStatus();
  assert.equal(status.hidden, false);
  assert.equal(status.textContent, 'Save failed');
  assert.equal(retry.hidden, false);
  context.syncStatus = 'saved';
  context.updateSaveStatus();
  assert.equal(status.hidden, true);
  assert.equal(retry.hidden, true);
});

test('A disconnected editor displays an error', () => {
  const {context, status, retry} = setup();
  context.disconnected = true;
  context.updateSaveStatus();
  assert.equal(status.hidden, false);
  assert.equal(status.textContent, 'Save failed');
  assert.equal(retry.hidden, false);
});
