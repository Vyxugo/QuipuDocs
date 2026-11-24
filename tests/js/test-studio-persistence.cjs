'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {test} = require('node:test');

const root = path.join(__dirname, '../..');
const file = fs.readFileSync(path.join(root, 'inst/app/www/quipu-studio-sync.js'), 'utf8');
const window = {};
vm.runInNewContext(file, {window, setTimeout, clearTimeout});

function setup(send) {
  const calls = [];
  const states = [];
  const failures = [];
  const sync = window.QuipuStudioSync.create({
    send(input, payload) {calls.push({input, payload}); return send?.(input,payload) ?? true;},
    onChange(status) {states.push(status);},
    onFailure(failure) {failures.push(failure.reason);},
    timeoutMs: 1000
  });
  return {sync, calls, states, failures};
}

test('Saving waits for the last confirmed revision of each object', async () => {
  const {sync, calls, states} = setup();
  sync.enqueue('title', 1, 'studio_format_action', {field:'color',value:'#101010'}, 'format:color');
  sync.enqueue('title', 1, 'studio_action', {kind:'resize',x:50,y:40,
    text_width:30,text_height:5}, 'geometry');
  sync.enqueue('qr', 3, 'studio_property_action', {field:'source_column',value:'enlace'});
  let finished = false;
  const barrier = sync.waitForIdle().then(() => {finished = true;});
  assert.equal(calls.length, 2);
  sync.acknowledge({id:'title',nonce:calls[0].payload.nonce,accepted:true,
    state:{revision:2}});
  assert.equal(finished, false);
  sync.acknowledge({id:'qr',nonce:calls[1].payload.nonce,accepted:true,
    state:{revision:4}});
  assert.equal(finished, false);
  sync.acknowledge({id:'title',nonce:calls[2].payload.nonce,accepted:true,
    state:{revision:3}});
  await barrier;
  assert.equal(finished, true);
  assert.equal(sync.hasPending(), false);
  assert.equal(states.at(-1), 'saved');
});

test('Disconnect preserves pending changes and allows explicit retry', async () => {
  let connected = false;
  const {sync,calls,failures} = setup(() => connected);
  sync.enqueue('image', 0, 'studio_property_action',
    {field:'source_column',value:'foto'});
  assert.equal(sync.hasPending(), true);
  assert.deepEqual(failures, ['disconnected']);
  await assert.rejects(sync.waitForIdle(), /disconnected/);
  connected = true;
  sync.retryDisconnected();
  assert.equal(calls.length, 2);
  const barrier = sync.waitForIdle();
  sync.acknowledge({id:'image',nonce:calls[1].payload.nonce,accepted:true,
    state:{revision:1}});
  await barrier;
  assert.equal(sync.hasPending(), false);
});

test('Lost acknowledgements require a server probe before replay', async () => {
  const {sync,calls,failures} = setup();
  sync.enqueue('title', 2, 'studio_format_action', {field:'bold',value:true});
  const missing = sync.pendingConfirmations();
  assert.equal(missing.length, 1);
  assert.equal(missing[0].base_revision, 2);
  assert.equal(sync.reconcileMissing({id:'title',nonce:missing[0].nonce,safe:false}), false);
  await assert.rejects(sync.waitForIdle(), /unconfirmed/);
  assert.deepEqual(failures, ['unconfirmed']);
  sync.drop('title');
  const retry = setup();
  retry.sync.enqueue('title',2,'studio_format_action',{field:'bold',value:true});
  const pending = retry.sync.pendingConfirmations()[0];
  assert.equal(retry.sync.reconcileMissing({...pending,safe:true}), true);
  assert.equal(retry.calls.length, 2);
  assert.notEqual(retry.calls[0].payload.nonce,retry.calls[1].payload.nonce);
  retry.sync.acknowledge({id:'title',nonce:retry.calls[1].payload.nonce,
    accepted:true,state:{revision:3}});
  assert.equal(retry.sync.hasPending(),false);
});

test('Rapid edits coalesce without dropping independent properties', async () => {
  const {sync,calls} = setup();
  sync.enqueue('a',0,'studio_format_action',{field:'color',value:'#000000'},'format:color');
  for(let n=0;n<1200;n++) {
    sync.enqueue('a',0,'studio_action',{kind:'resize',x:n/20,y:40,
      text_width:30,text_height:10},'geometry');
  }
  sync.enqueue('a',0,'studio_format_action',{field:'alignment',value:'right'},'format:alignment');
  assert.equal(calls.length,1);
  sync.acknowledge({id:'a',nonce:calls[0].payload.nonce,accepted:true,state:{revision:1}});
  assert.equal(calls.length,2);
  assert.equal(calls[1].payload.x,1199/20);
  sync.acknowledge({id:'a',nonce:calls[1].payload.nonce,accepted:true,state:{revision:2}});
  assert.equal(calls[2].payload.field,'alignment');
  sync.acknowledge({id:'a',nonce:calls[2].payload.nonce,accepted:true,state:{revision:3}});
  await sync.waitForIdle();
  assert.equal(sync.hasPending(),false);
});

test('Server export and retransmission use immutable revision acknowledgements', () => {
  const server = fs.readFileSync(path.join(root,'inst/app/server.R'),'utf8');
  const editor = fs.readFileSync(path.join(root,'inst/app/www/quipu-studio.js'),'utf8');
  const generation = fs.readFileSync(path.join(root,'inst/app/modules/server/document_generation.R'),'utf8');
  const objects = fs.readFileSync(path.join(root,'inst/app/modules/server/certificate_objects.R'),'utf8');
  assert.match(editor,/await Promise\.all\(\[studioSync\.waitForIdle\(\), waitForMappings\(\)\]\)/);
  assert.match(editor,/await prepareExport\(/);
  assert.match(server,/observeEvent\(input\$studio_sync_probe/);
  assert.match(server,/studio_export_snapshot\(snapshot\)/);
  assert.match(generation,/snapshot\$elements/);
  assert.match(objects,/snapshot\$elements/);
  assert.match(server,/send_studio_ack\(/);
});
