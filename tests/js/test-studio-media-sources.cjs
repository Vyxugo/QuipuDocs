'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '../../inst/app/www');
const source = fs.readFileSync(path.join(root, 'quipu-studio.js'), 'utf8');
const server = fs.readFileSync(path.join(__dirname, '../../inst/app/server.R'), 'utf8');
assert.match(server, /"source_column"\)/);
assert.match(server, /expected_revision = action\$base_revision/);
assert.doesNotMatch(server, /observeEvent\(input\$studio_media_action/);
assert.match(source, /submitPropertyChange\(owner, 'source_column', e\.target\.value\)/);
assert.doesNotMatch(source, /Shiny\.setInputValue\('studio_media_action'/);

const win = {};
vm.runInNewContext(fs.readFileSync(path.join(root, 'quipu-studio-sync.js'), 'utf8'),
  {window:win, setTimeout, clearTimeout});
const sent = [];
const sync = win.QuipuStudioSync.create({
  send(input, payload) {sent.push({input, payload}); return true;}, timeoutMs:30000
});

sync.enqueue('image_one',0,'studio_property_action',
  {field:'source_column',value:'logo'},'property:source_column');
sync.enqueue('image_two',0,'studio_property_action',
  {field:'source_column',value:'foto'},'property:source_column');
sync.enqueue('image_one',0,'studio_action',
  {kind:'move',x:70,y:60},'geometry');
sync.enqueue('image_one',0,'studio_property_action',
  {field:'source_column',value:'firma'},'property:source_column');
assert.equal(sent.length,2);
assert.equal(sent[0].payload.value,'logo');
assert.equal(sent[1].payload.value,'foto');
sync.acknowledge({id:'image_one',nonce:sent[0].payload.nonce,
  accepted:true,state:{revision:1}});
assert.equal(sent.length,3);
assert.equal(sent[2].input,'studio_action');
assert.equal(sent[2].payload.base_revision,1);
sync.acknowledge({id:'image_one',nonce:sent[2].payload.nonce,
  accepted:true,state:{revision:2}});
assert.equal(sent.length,4);
assert.equal(sent[3].payload.value,'firma');
sync.acknowledge({id:'image_one',nonce:sent[3].payload.nonce,
  accepted:true,state:{revision:3}});
sync.acknowledge({id:'image_two',nonce:sent[1].payload.nonce,
  accepted:true,state:{revision:1}});
assert.equal(sync.hasPending(),false);
console.log('Quipu studio media sources: OK');
