// Ordered per-object edits and confirmed persistence barriers.
(function (root) {
  'use strict';

  function createStudioSync(options) {
    const queues = new Map();
    const waiters = new Set();
    let sequence = 0;
    const timeoutMs = options.timeoutMs || 15000;

    function isPending(queue) {
      return !!(queue.inFlight || queue.pending.length);
    }

    function notify() {
      const failed = Array.from(queues.values()).find(queue => queue.failed);
      options.onChange?.(failed ? 'error' : hasPending() ? 'saving' : 'saved');
      for (const waiter of Array.from(waiters)) {
        if (failed) waiter.reject(new Error(failed.failed));
        else if (!hasPending()) waiter.resolve();
        else continue;
        waiters.delete(waiter);
        clearTimeout(waiter.timer);
      }
    }

    function getQueue(id, revision) {
      let queue = queues.get(id);
      if (!queue) {
        queue = {revision, inFlight: null, pending: [], retries: 0,
          paused: false, failed: null};
        queues.set(id, queue);
      }
      return queue;
    }

    function dispatch(id, queue) {
      if (queue.failed || queue.paused || queue.inFlight || !queue.pending.length) return;
      const edit = queue.pending.shift();
      const nonce = ++sequence;
      queue.inFlight = {edit, nonce, timer: null, baseRevision: queue.revision};
      const payload = {...edit.payload, id, nonce, base_revision: queue.revision};
      try {
        if (options.send(edit.input, payload) === false) throw new Error('Disconnected');
      } catch (error) {
        queue.pending.unshift(edit);
        queue.inFlight = null;
        queue.failed = 'disconnected';
        options.onFailure?.({id, reason: 'disconnected', error});
        notify();
        return;
      }
      queue.inFlight.timer = setTimeout(() => {
        if (queue.inFlight?.nonce !== nonce) return;
        queue.failed = 'timeout';
        options.onFailure?.({id, reason: 'timeout'});
        notify();
      }, timeoutMs);
      notify();
    }

    function enqueue(id, revision, input, payload, mergeKey) {
      if (typeof id !== 'string' || !id || !Number.isInteger(revision) ||
          typeof input !== 'string' || !input || !payload ||
          typeof payload !== 'object' || Array.isArray(payload)) return false;
      const queue = getQueue(id, revision);
      const edit = {input, payload: {...payload}, mergeKey};
      const previous = queue.pending[queue.pending.length - 1];
      if (previous && mergeKey && previous.mergeKey === mergeKey &&
          previous.input === input) queue.pending[queue.pending.length - 1] = edit;
      else queue.pending.push(edit);
      dispatch(id, queue);
      notify();
      return true;
    }

    function pause(id, revision) {
      if (typeof id !== 'string' || !id || !Number.isInteger(revision)) return false;
      getQueue(id, revision).paused = true;
      notify();
      return true;
    }

    function resume(id, revision) {
      const queue = queues.get(id);
      if (!queue || !Number.isInteger(revision)) return false;
      queue.revision = revision;
      queue.paused = false;
      queue.failed = null;
      dispatch(id, queue);
      if (!isPending(queue)) queues.delete(id);
      notify();
      return true;
    }

    function acknowledge(message) {
      const id = message?.id;
      const queue = queues.get(id);
      if (!queue?.inFlight || message.nonce !== queue.inFlight.nonce) return false;
      clearTimeout(queue.inFlight.timer);
      const sent = queue.inFlight.edit;
      queue.inFlight = null;
      queue.failed = null;
      const revision = message?.state?.revision;
      const validRevision = Number.isInteger(revision) && revision >= 0;
      if (message.accepted === true && validRevision) {
        queue.revision = revision;
        queue.retries = 0;
        const hasMore = queue.pending.length > 0;
        options.onSettled?.(message, hasMore);
        dispatch(id, queue);
        if (!isPending(queue)) queues.delete(id);
        notify();
        return true;
      }
      if (validRevision && revision > queue.revision && queue.retries < 2) {
        queue.revision = revision;
        queue.pending.unshift(sent);
        queue.retries += 1;
        options.onRebase?.(message);
        dispatch(id, queue);
        notify();
        return true;
      }
      queue.pending.unshift(sent);
      queue.failed = 'rejected';
      options.onFailure?.({id, reason: 'rejected', message,
        input: sent.input, payload: sent.payload});
      notify();
      return true;
    }

    function skipRejected(id, revision) {
      const queue = queues.get(id);
      if (!queue || queue.inFlight || !queue.pending.length) return false;
      queue.pending.shift();
      if (Number.isInteger(revision) && revision >= queue.revision)
        queue.revision = revision;
      queue.retries = 0;
      queue.failed = null;
      dispatch(id, queue);
      if (!isPending(queue)) queues.delete(id);
      notify();
      return true;
    }

    function hasPending(id) {
      if (typeof id === 'string') return !!(queues.get(id) && isPending(queues.get(id)));
      return Array.from(queues.values()).some(isPending);
    }

    function waitForIdle(maxWaitMs = 30000) {
      return new Promise((resolve, reject) => {
        const failed = Array.from(queues.values()).find(queue => queue.failed);
        if (failed) { reject(new Error(failed.failed)); return; }
        if (!hasPending()) { resolve(); return; }
        const waiter = {resolve, reject, timer: null};
        waiter.timer = setTimeout(() => {
          waiters.delete(waiter);
          reject(new Error('timeout'));
        }, maxWaitMs);
        waiters.add(waiter);
      });
    }

    function retryDisconnected() {
      for (const [id, queue] of queues) {
        if (queue.failed !== 'disconnected') continue;
        queue.failed = null;
        dispatch(id, queue);
      }
      notify();
    }

    function pendingConfirmations() {
      return Array.from(queues, ([id, queue]) => queue.inFlight ? {
        id, nonce: queue.inFlight.nonce,
        base_revision: queue.inFlight.baseRevision,
        kind: queue.inFlight.edit.payload.kind || null
      } : null).filter(Boolean);
    }

    function reconcileMissing(message) {
      const queue = queues.get(message?.id);
      if (!queue?.inFlight || queue.inFlight.nonce !== message.nonce) return false;
      if (message.safe !== true) {
        clearTimeout(queue.inFlight.timer);
        queue.failed = 'unconfirmed';
        options.onFailure?.({id: message.id, reason: 'unconfirmed'});
        notify();
        return false;
      }
      clearTimeout(queue.inFlight.timer);
      queue.pending.unshift(queue.inFlight.edit);
      queue.inFlight = null;
      queue.failed = null;
      dispatch(message.id, queue);
      notify();
      return true;
    }

    function drop(id) {
      const queue = queues.get(id);
      if (queue?.inFlight?.timer) clearTimeout(queue.inFlight.timer);
      queues.delete(id);
      notify();
    }

    function reset() {
      for (const id of Array.from(queues.keys())) drop(id);
    }

    return {enqueue, acknowledge, hasPending, waitForIdle, pause, resume,
      skipRejected, retryDisconnected, pendingConfirmations, reconcileMissing,
      drop, reset};
  }

  root.QuipuStudioSync = Object.freeze({create: createStudioSync});
}(window));
