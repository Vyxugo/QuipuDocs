// Serializes edits per certificate object without blocking local interaction.
(function (root) {
  'use strict';

  function createStudioSync(options) {
    const queues = new Map();
    let sequence = 0;
    const timeoutMs = options.timeoutMs || 15000;

    function getQueue(id, revision) {
      let queue = queues.get(id);
      if (!queue) {
        queue = {revision, inFlight: null, pending: [], retries: 0, paused: false};
        queues.set(id, queue);
      }
      return queue;
    }

    function dispatch(id, queue) {
      if (queue.paused || queue.inFlight || !queue.pending.length) return;
      const edit = queue.pending.shift();
      const nonce = ++sequence;
      queue.inFlight = {edit, nonce, timer: null};
      const payload = {...edit.payload, id, nonce, base_revision: queue.revision};
      try {
        if (options.send(edit.input, payload) === false) throw new Error('Disconnected');
      } catch (error) {
        queue.pending.unshift(edit);
        queue.inFlight = null;
        options.onFailure?.({id, reason: 'disconnected', error});
        return;
      }
      queue.inFlight.timer = setTimeout(() => {
        if (queue.inFlight?.nonce !== nonce) return;
        // A delayed response can still succeed. Never unlock by discarding edits.
        options.onFailure?.({id, reason: 'timeout'});
      }, timeoutMs);
    }

    function enqueue(id, revision, input, payload, mergeKey) {
      if (typeof id !== 'string' || !id || !Number.isInteger(revision) ||
          typeof input !== 'string' || !input || !payload ||
          typeof payload !== 'object' || Array.isArray(payload)) return false;
      const queue = getQueue(id, revision);
      const edit = {input, payload: {...payload}, mergeKey};
      const previous = queue.pending[queue.pending.length - 1];
      // Coalesce only consecutive updates of the same complete property/geometry.
      // Changes to other properties remain separate, in their original order.
      if (previous && mergeKey && previous.mergeKey === mergeKey &&
          previous.input === input) queue.pending[queue.pending.length - 1] = edit;
      else queue.pending.push(edit);
      dispatch(id, queue);
      return true;
    }

    // A duplicate can be edited locally before the source object's create/
    // duplicate operation has been acknowledged by R.
    function pause(id, revision) {
      if (typeof id !== 'string' || !id || !Number.isInteger(revision)) return false;
      getQueue(id, revision).paused = true;
      return true;
    }

    function resume(id, revision) {
      const queue = queues.get(id);
      if (!queue || !Number.isInteger(revision)) return false;
      queue.revision = revision;
      queue.paused = false;
      dispatch(id, queue);
      if (!queue.inFlight && !queue.pending.length) queues.delete(id);
      return true;
    }

    function acknowledge(message) {
      const id = message?.id;
      const queue = queues.get(id);
      if (!queue?.inFlight || message.nonce !== queue.inFlight.nonce) return false;
      clearTimeout(queue.inFlight.timer);
      const sent = queue.inFlight.edit;
      queue.inFlight = null;
      const revision = message?.state?.revision;
      const validRevision = Number.isInteger(revision) && revision >= 0;
      if (message.accepted === true && validRevision) {
        queue.revision = revision;
        queue.retries = 0;
        const hasMore = queue.pending.length > 0;
        options.onSettled?.(message, hasMore);
        dispatch(id, queue);
        if (!queue.inFlight && !queue.pending.length) queues.delete(id);
        return true;
      }
      // Rebase on a genuinely newer server revision, preserving every edit.
      if (validRevision && revision > queue.revision && queue.retries < 2) {
        queue.revision = revision;
        queue.pending.unshift(sent);
        queue.retries += 1;
        options.onRebase?.(message);
        dispatch(id, queue);
        return true;
      }
      // Keep unsaved edits visible and report the problem instead of silently
      // accepting an outdated server render. The user can retry after recovery.
      queue.pending.unshift(sent);
      options.onFailure?.({id, reason: 'rejected', message, input: sent.input, payload: sent.payload});
      return true;
    }

    // A failed non-destructive structural action can be discarded without
    // throwing away the source object's later edits.
    function skipRejected(id, revision) {
      const queue = queues.get(id);
      if (!queue || queue.inFlight || !queue.pending.length) return false;
      queue.pending.shift();
      if (Number.isInteger(revision) && revision >= queue.revision)
        queue.revision = revision;
      queue.retries = 0;
      dispatch(id, queue);
      if (!queue.inFlight && !queue.pending.length) queues.delete(id);
      return true;
    }

    function hasPending(id) {
      if (typeof id === 'string') {
        const queue = queues.get(id);
        return !!(queue && (queue.inFlight || queue.pending.length));
      }
      return Array.from(queues.values()).some(queue =>
        queue.inFlight || queue.pending.length);
    }

    function drop(id) {
      const queue = queues.get(id);
      if (queue?.inFlight?.timer) clearTimeout(queue.inFlight.timer);
      queues.delete(id);
    }

    function reset() {
      for (const id of queues.keys()) drop(id);
    }

    return {enqueue, acknowledge, hasPending, pause, resume, skipRejected, drop, reset};
  }

  root.QuipuStudioSync = Object.freeze({create: createStudioSync});
}(window));
