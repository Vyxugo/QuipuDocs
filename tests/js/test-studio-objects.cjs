'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function moduleAt(name, sandbox) {
  const file = path.join(__dirname, '../../inst/app/www/', name);
  vm.runInNewContext(fs.readFileSync(file, 'utf8'), sandbox, {filename: file});
}
const window = {};
const context = {window, setTimeout, clearTimeout};
moduleAt('quipu-studio-state.js', context);
moduleAt('quipu-studio-sync.js', context);
const obj = (id, revision = 0) => ({id, revision, type:'text', text:'Original', x:20, y:25, size:24});

// A local copy survives a stale render and retains its identity.
{
  const state = window.QuipuStudioState.create();
  state.replace([obj('original')]);
  state.insert({...obj('copy'), x:22, y:27}, true, 1);
  state.selected = 'copy';
  assert.equal(state.hasDraft('copy'), true);
  state.replace([obj('original')]);
  assert.equal(state.get('copy').x, 22);
  assert.equal(state.selected, 'copy');
  state.replace([obj('original'), obj('copy')]);
  assert.equal(state.hasDraft('copy'), false);
}

// Delayed renders cannot resurrect an object until its deletion is committed.
{
  const state = window.QuipuStudioState.create();
  state.replace([obj('one'), obj('two')]);
  state.selected = 'one';
  assert.equal(state.remove('one', true), true);
  assert.equal(state.get('one'), null);
  assert.equal(state.selected, null);
  state.replace([obj('one'), obj('two')]);
  assert.equal(state.get('one'), null);
  state.confirmRemoval('one');
  state.replace([obj('one'), obj('two')]);
  assert.equal(state.get('one'), null);
  state.replace([obj('two')]);
  assert.equal(state.isRemoved('one'), false);
  assert.equal(state.get('one'), null);
  assert.equal(state.restore(obj('one'), 0), true);
  assert.equal(state.elements[0].id, 'one');
}

// A freshly inserted and immediately deleted object must not reappear when
// an old render (which predates its creation) arrives.
{
  const state = window.QuipuStudioState.create();
  state.insert(obj('new'), true);
  state.remove('new', true);
  state.replace([]);
  assert.equal(state.isRemoved('new'), true);
  state.replace([obj('new')]);
  assert.equal(state.get('new'), null);
  state.confirmRemoval('new');
  state.replace([]);
  assert.equal(state.isRemoved('new'), false);
}

// Duplicate waits for the source's unconfirmed changes. Its own edits wait
// for the duplicate itself to exist on the R side.
{
  const sent = [];
  const sync = window.QuipuStudioSync.create({
    send(input, payload) { sent.push({input, payload}); return true; },
    timeoutMs: 30000
  });
  const ack = (index, state, extra = {}) => sync.acknowledge({
    id: sent[index].payload.id, nonce: sent[index].payload.nonce,
    accepted: true, state, ...extra
  });
  sync.enqueue('source', 0, 'studio_format_action',
    {field:'color',value:'#123456'}, 'format:color');
  sync.pause('copy', 0);
  sync.enqueue('source', 0, 'studio_object_action',
    {kind:'duplicate',new_id:'copy'});
  sync.enqueue('copy', 0, 'studio_action',
    {kind:'resize',x:42,y:60,text_width:22,text_height:10}, 'geometry');
  assert.equal(sent.length, 1);
  ack(0, {revision:1});
  assert.equal(sent.length, 2);
  assert.equal(sent[1].payload.kind, 'duplicate');
  assert.equal(sent[1].payload.base_revision, 1);
  ack(1, {revision:1}, {created:{id:'copy',revision:0}});
  assert.equal(sent.length, 2);
  sync.resume('copy', 0);
  assert.equal(sent.length, 3);
  assert.equal(sent[2].payload.id, 'copy');
  assert.equal(sent[2].payload.base_revision, 0);
  ack(2, {revision:1});
  assert.equal(sync.hasPending(), false);
}

// Deletion remains ordered after previous edits, even if the object is
// immediately removed from the browser canvas.
{
  const sent = [];
  const sync = window.QuipuStudioSync.create({
    send(input, payload) {sent.push({input,payload}); return true;},
    timeoutMs: 30000
  });
  sync.enqueue('source', 3, 'studio_property_action',
    {field:'text',value:'Updated'}, 'property:text');
  sync.enqueue('source', 3, 'studio_object_action', {kind:'delete'});
  assert.equal(sent.length, 1);
  const first = sent[0].payload;
  sync.acknowledge({id:'source',nonce:first.nonce,accepted:true,state:{revision:4}});
  assert.equal(sent.length, 2);
  assert.equal(sent[1].payload.base_revision, 4);
  assert.equal(sent[1].payload.kind, 'delete');
  sync.acknowledge({id:'source',nonce:sent[1].payload.nonce,accepted:true,
    removed:true,state:{revision:5}});
  assert.equal(sync.hasPending(), false);
  assert.equal(sync.acknowledge({id:'source',nonce:first.nonce,accepted:true,
    state:{revision:4}}), false);
}

// A rejected duplicate can be skipped without discarding later source edits.
{
  const sent = [];
  const failures = [];
  const sync = window.QuipuStudioSync.create({
    send(input, payload) {sent.push({input,payload}); return true;},
    onFailure(info) {failures.push(info);},
    timeoutMs: 30000
  });
  sync.enqueue('source', 2, 'studio_object_action',
    {kind:'duplicate',new_id:'copy'});
  sync.enqueue('source', 2, 'studio_format_action',
    {field:'bold',value:true}, 'format:bold');
  assert.equal(sent.length, 1);
  sync.acknowledge({id:'source',nonce:sent[0].payload.nonce,
    accepted:false,state:{revision:2}});
  assert.equal(failures.length, 1);
  assert.equal(failures[0].payload.new_id, 'copy');
  assert.equal(sync.skipRejected('source', 2), true);
  assert.equal(sent.length, 2);
  assert.equal(sent[1].payload.field, 'bold');
  sync.acknowledge({id:'source',nonce:sent[1].payload.nonce,
    accepted:true,state:{revision:3}});
  assert.equal(sync.hasPending(), false);
}

// Objects use the same ACK channel as the existing editor, and R checks
// identity and source revision rather than relying on the selected input.
{
  const editor = fs.readFileSync(path.join(__dirname,
    '../../inst/app/www/quipu-studio.js'), 'utf8');
  const server = fs.readFileSync(path.join(__dirname,
    '../../inst/app/modules/server/certificate_objects.R'), 'utf8');
  assert.match(editor, /studioSync\.enqueue\(source\.id, source\.revision, 'studio_object_action'/);
  assert.match(editor, /studioState\.remove\(source\.id, true\)/);
  assert.match(server, /observeEvent\(input\$studio_object_action/);
  assert.match(server, /action\$base_revision != original\$revision/);
  assert.match(server, /quipu_studio_model_ack/);
}
console.log('Quipu studio objects: OK');
