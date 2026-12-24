// Run with: node tests/js/test-studio-drag-confirmation.cjs
// A confirmation that arrives during a drag must not move the object back.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {test} = require('node:test');

const www = path.join(__dirname, '../../inst/app/www');
const window = {};
vm.runInNewContext(fs.readFileSync(path.join(www, 'quipu-studio-state.js'), 'utf8'), {window});
const source = fs.readFileSync(path.join(www, 'quipu-studio.js'), 'utf8');
const slice = (from, to) => {
  const start = source.indexOf(from);
  const end = source.indexOf(to, start);
  assert.ok(start >= 0 && end > start, from);
  return source.slice(start, end);
};

function harness(drag) {
  const studioState = window.QuipuStudioState.create();
  studioState.insert({id: 'qr', type: 'qr', x: 60, y: 60, size: 110, revision: 1});
  const context = vm.createContext({studioState, elements: studioState.elements,
    pendingCopies: new Map(), applied: [], drag,
    studioSync: {hasPending: () => false}});
  vm.runInContext(`let deferred = {revision: 9}, inlineEdit = null;
    const drawStudio = () => {}, updateTextToolbar = () => {};
    const applyStudioMessage = message => applied.push(message);
    ${slice('function applyServerState(', '\n  function isPreviewMode(')}
    const handlers = {${slice('onSettled(message, hasMore) {', '\n    onRebase(')}};`, context);
  const settle = () => vm.runInContext(`handlers.onSettled({id: 'qr', state: {id: 'qr',
    type: 'qr', x: 40, y: 40, size: 110, revision: 2}}, false)`, context);
  return {studioState, context, settle};
}

test('The object being dragged keeps its newer position', () => {
  const {studioState, context, settle} = harness({id: 'qr'});
  settle();
  assert.equal(studioState.get('qr').x, 60);
  assert.equal(studioState.get('qr').revision, 2);
  assert.equal(context.applied.length, 0, 'the canvas waits until the drag ends');
});

test('Without a drag the confirmed state is applied', () => {
  const {studioState, context, settle} = harness(null);
  settle();
  assert.equal(studioState.get('qr').x, 40);
  assert.equal(context.applied.length, 1);
});
