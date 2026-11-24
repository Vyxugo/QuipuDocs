// Reversible certificate actions with bounded local history.
(function (root) {
  'use strict';
  function createStudioHistory(limit = 100) {
    const previous = [];
    const next = [];
    function record(entry) {
      if (!entry || !entry.undo || !entry.redo) return false;
      const latest = previous[previous.length - 1];
      const now = Date.now();
      if (entry.mergeKey && latest?.mergeKey === entry.mergeKey &&
          now - latest.time < 750) {
        latest.redo = entry.redo;
        latest.time = now;
      } else {
        previous.push({...entry, time:now});
        if (previous.length > limit) previous.shift();
      }
      next.length = 0;
      return true;
    }
    function apply(stack, other, command, run) {
      const entry = stack[stack.length - 1];
      if (!entry || typeof run !== 'function' || run(entry[command]) !== true)
        return false;
      stack.pop();
      other.push(entry);
      return true;
    }
    return {
      record,
      undo: run => apply(previous, next, 'undo', run),
      redo: run => apply(next, previous, 'redo', run),
      clear() {previous.length = 0; next.length = 0;},
      get canUndo() {return previous.length > 0;},
      get canRedo() {return next.length > 0;},
      get size() {return previous.length;}
    };
  }
  root.QuipuStudioHistory = Object.freeze({create: createStudioHistory});
}(window));
