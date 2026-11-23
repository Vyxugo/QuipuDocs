'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const file = path.join(__dirname, '../../inst/app/www/quipu-studio-sync.js');
const window = {};
vm.runInNewContext(fs.readFileSync(file, 'utf8'),
  {window, setTimeout, clearTimeout}, {filename: file});

function harness() {
  const sent = [];
  const settled = [];
  const failures = [];
  const rebases = [];
  const sync = window.QuipuStudioSync.create({
    send(input, payload) {sent.push({input, payload}); return true;},
    onSettled(message, more) {settled.push({message, more});},
    onRebase(message) {rebases.push(message);},
    onFailure(detail) {failures.push(detail);},
    timeoutMs: 30000
  });
  return {sent, settled, failures, rebases, sync};
}

// Only the last queued full geometry wins. An intervening format is preserved.
{
  const h = harness();
  const g = (x, y) => ({kind: 'resize', x, y, text_width: 40, text_height: 10});
  h.sync.enqueue('text-1', 0, 'studio_action', g(10, 20), 'geometry');
  h.sync.enqueue('text-1', 0, 'studio_action', g(20, 30), 'geometry');
  h.sync.enqueue('text-1', 0, 'studio_action', g(35, 55), 'geometry');
  h.sync.enqueue('text-1', 0, 'studio_format_action',
    {field: 'alignment', value: 'justify'}, 'format:alignment');
  assert.equal(h.sent.length, 1);
  assert.equal(h.sync.hasPending('text-1'), true);
  const first = h.sent[0].payload;
  assert.equal(first.base_revision, 0);
  h.sync.acknowledge({id:'text-1',nonce:first.nonce,accepted:true,state:{revision:1}});
  assert.equal(h.sent.length, 2);
  assert.equal(h.sent[1].payload.x, 35);
  assert.equal(h.sent[1].payload.y, 55);
  assert.equal(h.sent[1].payload.base_revision, 1);
  assert.equal(h.sync.acknowledge({id:'text-1',nonce:first.nonce,accepted:true,
    state:{revision:1}}), false); // delayed duplicate
  const second = h.sent[1].payload;
  h.sync.acknowledge({id:'text-1',nonce:second.nonce,accepted:true,state:{revision:2}});
  assert.equal(h.sent.length, 3);
  assert.equal(h.sent[2].input, 'studio_format_action');
  assert.equal(h.sent[2].payload.value, 'justify');
  assert.equal(h.sent[2].payload.base_revision, 2);
  h.sync.acknowledge({id:'text-1',nonce:h.sent[2].payload.nonce,
    accepted:true,state:{revision:3}});
  assert.equal(h.sync.hasPending(), false);
  assert.equal(h.settled.length, 3);
  assert.equal(h.failures.length, 0);
}

// Different properties and object identities must never overwrite one another.
{
  const h = harness();
  h.sync.enqueue('a', 0, 'studio_format_action',
    {field:'color',value:'#123456'}, 'format:color');
  h.sync.enqueue('a', 0, 'studio_property_action',
    {field:'text',value:'Updated'}, 'property:text');
  h.sync.enqueue('a', 0, 'studio_format_action',
    {field:'italic',value:true}, 'format:italic');
  h.sync.enqueue('b', 7, 'studio_action',
    {kind:'resize',x:25,y:30,size:80}, 'geometry');
  assert.equal(h.sent.length, 2);
  assert.equal(h.sent[1].payload.base_revision, 7);
  h.sync.acknowledge({id:'b',nonce:h.sent[1].payload.nonce,
    accepted:true,state:{revision:8}});
  assert.equal(h.sync.hasPending('b'), false);
  assert.equal(h.sync.hasPending('a'), true);
  h.sync.acknowledge({id:'a',nonce:h.sent[0].payload.nonce,
    accepted:true,state:{revision:1}});
  assert.equal(h.sent[2].payload.field, 'text');
  h.sync.acknowledge({id:'a',nonce:h.sent[2].payload.nonce,
    accepted:true,state:{revision:2}});
  assert.equal(h.sent[3].payload.field, 'italic');
  h.sync.acknowledge({id:'a',nonce:h.sent[3].payload.nonce,
    accepted:true,state:{revision:3}});
  assert.equal(h.sync.hasPending(), false);
}

// Conflicts rebase without losing the oldest unconfirmed edit or its successors.
{
  const h = harness();
  h.sync.enqueue('a', 3, 'studio_format_action',
    {field:'bold',value:true}, 'format:bold');
  h.sync.enqueue('a', 3, 'studio_action',
    {kind:'resize',x:40,y:60,text_width:20,text_height:10}, 'geometry');
  const first = h.sent[0].payload;
  h.sync.acknowledge({id:'a',nonce:first.nonce,accepted:false,state:{revision:4}});
  assert.equal(h.rebases.length, 1);
  assert.equal(h.sent[1].payload.base_revision, 4);
  assert.equal(h.sent[1].payload.field, 'bold');
  h.sync.acknowledge({id:'a',nonce:h.sent[1].payload.nonce,
    accepted:true,state:{revision:5}});
  assert.equal(h.sent[2].input, 'studio_action');
  assert.equal(h.sent[2].payload.base_revision, 5);
  h.sync.acknowledge({id:'a',nonce:h.sent[2].payload.nonce,
    accepted:true,state:{revision:6}});
  assert.equal(h.sync.hasPending(), false);
}

// A terminal rejection is reported and the local operation remains unsaved.
{
  const h = harness();
  h.sync.enqueue('invalid', 0, 'studio_property_action',
    {field:'type',value:'bad'}, 'property:type');
  h.sync.acknowledge({id:'invalid',nonce:h.sent[0].payload.nonce,
    accepted:false,state:{revision:0}});
  assert.equal(h.failures[0].reason, 'rejected');
  assert.equal(h.sync.hasPending('invalid'), true);
  h.sync.drop('invalid');
  assert.equal(h.sync.hasPending(), false);
  assert.equal(h.sync.acknowledge({id:'invalid',nonce:h.sent[0].payload.nonce,
    accepted:true,state:{revision:1}}), false);
}
// The editor, server and module must use the same ACK protocol.
{
  const studioFile = path.join(__dirname, '../../inst/app/www/quipu-studio.js');
  const serverFile = path.join(__dirname, '../../inst/app/server.R');
  const uiFile = path.join(__dirname, '../../inst/app/ui.R');
  const editor = fs.readFileSync(studioFile, 'utf8');
  const server = fs.readFileSync(serverFile, 'utf8');
  const ui = fs.readFileSync(uiFile, 'utf8');
  assert.match(ui, /quipu-studio-sync\.js/);
  assert.match(editor, /studioSync\.enqueue/);
  assert.match(editor, /studioSync\.acknowledge/);
  assert.doesNotMatch(editor, /pendingCommit|pendingModelEdit/);
  assert.match(server, /authoritative_state <- rv\$elementos\[\[i\]\]/);
  assert.match(server, /studio_sync_error/);
}

console.log('Quipu studio sync: OK');
