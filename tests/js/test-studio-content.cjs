'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const asset = name => fs.readFileSync(path.join(__dirname, '../../inst/app/www', name), 'utf8');
const source = asset('quipu-studio.js');
const start = source.indexOf('  const propertyFields = {');
const end = source.indexOf("  window.addEventListener('resize'", start);
assert.ok(start > 0 && end > start);
assert.match(source, /submitPropertyChange\(studioState\.selected, 'text', updated\)/);
const server = fs.readFileSync(path.join(__dirname, '../../inst/app/server.R'), 'utf8');
assert.match(server, /observeEvent\(input\$studio_property_action/);
assert.match(server, /expected_revision = action\$base_revision/);

const win = {};
vm.runInNewContext(asset('quipu-studio-state.js'), {window: win});
vm.runInNewContext(asset('quipu-studio-sync.js'), {window: win, setTimeout, clearTimeout});
const state = win.QuipuStudioState.create();
state.insert({id:'title',type:'text',text:'CERTIFICADO',revision:0});
state.insert({id:'other',type:'text',text:'Otro',revision:0});
state.selected = 'title';
const sent = [];
const sync = win.QuipuStudioSync.create({
  send(input, payload) {sent.push({input, payload}); return true;},
  timeoutMs:30000
});
const listeners = {};
const doc = {addEventListener(name, callback) {(listeners[name] ||= []).push(callback);}};
let draws = 0;
const context = {
  document:doc, window:{Shiny:{setInputValue(){}}},
  studioState:state, studioSync:sync, inlineEdit:null, recordHistory() {},
  drawStudio(){draws += 1;}, updateTextToolbar(){}, Date,
};
vm.runInNewContext(source.slice(start,end), context);
const textarea = {id:'el_texto',value:'CERTIFICADO',type:'textarea',
  closest(){return null;}};
function fire(name, trusted=true) {
  for(const handler of listeners[name] || []) handler({target:textarea,isTrusted:trusted});
}

fire('focusin');
textarea.value = 'CERTIFICADO {';
fire('input');
assert.equal(state.get('title').text, textarea.value);
assert.equal(sent.length, 1);
assert.equal(sent[0].input, 'studio_property_action');
assert.equal(sent[0].payload.field, 'text');
assert.equal(sent[0].payload.value, textarea.value);
assert.ok(draws > 0);

textarea.value = 'CERTIFICADO {{numero}}';
fire('input');
assert.equal(state.get('title').text, textarea.value);
assert.equal(sent.length, 1, 'consecutive edits are queued, not sent in parallel');
sync.acknowledge({id:'title',nonce:sent[0].payload.nonce,
  accepted:true,state:{revision:1}});
assert.equal(sent.length, 2);
assert.equal(sent[1].payload.value,'CERTIFICADO {{numero}}');
assert.equal(sent[1].payload.base_revision, 1);
sync.acknowledge({id:'title',nonce:sent[1].payload.nonce,
  accepted:true,state:{revision:2}});
assert.equal(sync.hasPending(), false);

// A server render displays resolved data, but the textarea still contains
// its raw template. Blurring without an edit must not resubmit stale content.
state.accept('title', {text:'CERTIFICADO 0190'});
fire('change');
assert.equal(sent.length, 2, 'blur must not resend unchanged template content');

// A pending blur must still commit to the object that owned the textarea.
textarea.value = 'Actualizado';
state.selected = 'other';
fire('change');
assert.equal(state.get('title').text, 'Actualizado');
assert.equal(state.get('other').text, 'Otro');
assert.equal(sent[2].payload.id, 'title');
sync.acknowledge({id:'title',nonce:sent[2].payload.nonce,
  accepted:true,state:{revision:3}});
fire('focusout');

// A programmatic Shiny update must not be interpreted as a user edit,
// even shortly after a genuine pointer gesture in the same textarea.
state.selected = 'other';
textarea.value = 'Server refresh';
fire('focusin');
for (const handler of listeners.pointerdown || [])
  handler({target:textarea,isTrusted:true});
fire('input',false);
assert.equal(state.get('other').text,'Otro');
assert.equal(sent.length,3);
fire('focusout');

// An empty string is a valid text change, distinct from deleting the object.
fire('focusin');
textarea.value = '';
fire('input');
assert.equal(state.get('other').text,'');
assert.ok(state.get('other'));
sync.acknowledge({id:'other',nonce:sent[3].payload.nonce,
  accepted:true,state:{revision:1}});
assert.equal(sync.hasPending(),false);
console.log('Quipu studio content: OK');
