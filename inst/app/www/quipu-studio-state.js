// Local certificate objects and selection, independent of Shiny messages.
(function (root) {
  'use strict';

  function createStudioState() {
    const elements = [];
    const versions = new Map();
    const pendingInsertions = new Set();
    const pendingRemovals = new Set();
    const confirmedRemovals = new Set();
    let selected = null;
    let sequence = 0;

    function get(id) {
      return elements.find(element => element.id === id) || null;
    }

    function replace(incoming) {
      if (!Array.isArray(incoming)) return false;
      const ids = new Set();
      for (const item of incoming) {
        if (!item || typeof item.id !== 'string' || !item.id || ids.has(item.id))
          return false;
        ids.add(item.id);
      }

      const previous = new Map(elements.map(item => [item.id, item]));
      const next = incoming.filter(item => !pendingRemovals.has(item.id)).map(item => {
        pendingInsertions.delete(item.id);
        const known = previous.get(item.id);
        // A delayed render must not replace a newer server revision.
        return {...(known && Number.isInteger(known.revision) &&
          Number.isInteger(item.revision) && known.revision > item.revision ? known : item)};
      });
      // Keep locally created objects visible until the server renders them.
      for (const id of pendingInsertions) {
        const local = previous.get(id);
        if (local && !ids.has(id)) next.push({...local});
      }
      // An old snapshot may predate a new object's creation. Only a confirmed
      // deletion followed by a snapshot without that ID clears the tombstone.
      for (const id of confirmedRemovals) {
        if (!ids.has(id)) {
          pendingRemovals.delete(id);
          confirmedRemovals.delete(id);
        }
      }
      elements.splice(0, elements.length, ...next);
      if (selected !== null && !get(selected)) selected = null;
      return true;
    }

    function patch(id, changes, local) {
      const element = get(id);
      if (!element || !changes || typeof changes !== 'object' ||
          Array.isArray(changes) || Object.keys(changes).some(key =>
            key === 'id' || key === '__proto__' || key === 'constructor')) return null;
      const changed = Object.keys(changes).some(key => !Object.is(element[key], changes[key]));
      if (changed) {
        Object.assign(element, changes);
        if (local) versions.set(id, ++sequence);
      }
      return element;
    }

    function update(id, changes) { return patch(id, changes, true); }
    function accept(id, changes) { return patch(id, changes, false); }

    function insert(element, pending = false, index = elements.length) {
      if (!element || typeof element.id !== 'string' || !element.id || get(element.id))
        return false;
      pendingRemovals.delete(element.id);
      confirmedRemovals.delete(element.id);
      if (pending) pendingInsertions.add(element.id);
      elements.splice(Math.max(0, Math.min(index, elements.length)), 0, {...element});
      versions.set(element.id, ++sequence);
      return true;
    }

    function remove(id, pending = false) {
      const index = elements.findIndex(element => element.id === id);
      if (index < 0) return false;
      elements.splice(index, 1);
      pendingInsertions.delete(id);
      if (pending) pendingRemovals.add(id);
      versions.set(id, ++sequence);
      if (selected === id) selected = null;
      return true;
    }

    function confirmRemoval(id) {
      if (pendingRemovals.has(id)) confirmedRemovals.add(id);
    }

    function restore(element, index) {
      if (!element || typeof element.id !== 'string') return false;
      pendingRemovals.delete(element.id);
      return insert(element, false, index);
    }

    return {
      elements, get, replace, update, accept, insert, remove, restore, confirmRemoval,
      hasDraft: id => pendingInsertions.has(id),
      isRemoved: id => pendingRemovals.has(id),
      snapshot: () => elements.map(item => ({...item})),
      version: id => versions.get(id) || 0,
      get selected() { return selected; },
      set selected(id) { selected = typeof id === 'string' && id ? id : null; }
    };
  }

  root.QuipuStudioState = Object.freeze({create: createStudioState});
}(window));
