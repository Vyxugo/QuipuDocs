// Persistent Word PDF preview using PDF.js and Shiny's private PDF endpoint.
// Fall back to the browser's native PDF viewer when PDF.js is unavailable.
(function () {
  'use strict';

  // Prefer a pinned local PDF.js build; remote fallbacks are also version-pinned.
  const VERSION = '6.5.438';
  const tr = key => window.QuipuI18n.t(key);
  let visibleErrorKey = null;
  const VENDORS = [
    {module: 'pdfjs/pdf.mjs', worker: 'pdfjs/pdf.worker.mjs', local: true},
    {module: 'https://cdn.jsdelivr.net/npm/pdfjs-dist@' + VERSION + '/build/pdf.mjs',
     worker: 'https://cdn.jsdelivr.net/npm/pdfjs-dist@' + VERSION + '/build/pdf.worker.mjs'},
    {module: 'https://unpkg.com/pdfjs-dist@' + VERSION + '/build/pdf.mjs',
     worker: 'https://unpkg.com/pdfjs-dist@' + VERSION + '/build/pdf.worker.mjs'}
  ];
  const state = {
    node: null, seq: 0, url: null, pdf: null, lib: null, loader: null,
    scale: 1.25, fit: true, page: 1, pages: 0,
    nativeMode: false, loadingTask: null, scrollTimer: null, lastVendorFailure: 0,
    desiredUrl: null, loadingUrl: null, mountCheckQueued: false
  };

  function getById(id) { return document.getElementById(id); }
  // Defensive cleanup: PDF.js proxies, loading tasks and browser fallback
  // objects do not all implement the same lifecycle methods.
  function disposePdfPreview(value) {
    if (!value || typeof value.destroy !== 'function') return;
    try { Promise.resolve(value.destroy()).catch(function () {}); }
    catch (_) { /* Cleanup must never hide the rendered PDF. */ }
  }
  function showEmptyHint(show) {
    const el = getById('quipu_preview_empty');
    if (el) el.hidden = !show;
  }
  function setPreviewStatus(key, failed) {
    visibleErrorKey = failed ? key : null;
    const element = getById('quipu_preview_status');
    if (!element) return;
    element.textContent = failed ? tr(key) : '';
    element.hidden = !failed;
    element.classList.toggle('text-danger', !!failed);
  }
  function setPreviewBusy(show) {
    const element = getById('quipu_preview_busy');
    if (element) element.hidden = !show;
  }
  function getViewerNodes() {
    return {
      shell: getById('quipu_pdfjs_shell'),
      scroll: getById('quipu_pdfjs_scroll'),
      frame: getById('quipu_pdf_viewer'),
      native: getById('quipu_pdf_native'),
      nativeBack: getById('quipu_pdf_native_back'),
      page: getById('quipu_pdfjs_page'),
      count: getById('quipu_pdfjs_count'),
      zoom: getById('quipu_pdfjs_zoom')
    };
  }
  function syncViewerMount() {
    const nodes = getViewerNodes();
    if (nodes.shell !== state.node) {
      state.seq++;
      disposePdfPreview(state.loadingTask);
      disposePdfPreview(state.pdf);
      state.loadingTask = null;
      state.loadingUrl = null;
      state.node = nodes.shell;
      state.url = null;
      state.pdf = null;
      state.page = 1;
      state.pages = 0;
      state.nativeMode = false;
    }
    return nodes;
  }
  function setNativeViewer(src, force) {
    const n = getViewerNodes();
    if (!n.frame) return;
    const url = src + '#toolbar=1&navpanes=0&zoom=100';
    if (force || n.frame.getAttribute('src') !== url) n.frame.src = url;
    if (n.native) n.native.hidden = false;
    if (n.shell) n.shell.hidden = true;
    if (n.nativeBack) n.nativeBack.hidden = !state.lib || !state.pdf;
    showEmptyHint(false);
  }
  function updatePdfToolbar() {
    const n = getViewerNodes();
    if (n.page) {
      n.page.value = String(state.page);
      n.page.max = String(Math.max(1, state.pages));
    }
    if (n.count) n.count.textContent = '/ ' + String(state.pages);
    if (n.zoom) n.zoom.textContent = Math.round(state.scale * 100) + '%';
  }
  function showPdfCanvas() {
    const n = getViewerNodes();
    if (!n.scroll || !state.pdf) return;
    if (n.shell) n.shell.hidden = false;
    if (n.native) n.native.hidden = true;
    showEmptyHint(false);
    state.nativeMode = false;
    updatePdfToolbar();
  }

  async function loadPdfJs() {
    if (state.lib) return state.lib;
    if (state.loader) return state.loader;
    if (Date.now() - state.lastVendorFailure < 45000) return null;
    state.loader = (async function () {
      for (const vendor of VENDORS) {
        try {
          const moduleUrl = vendor.local
            ? new URL(vendor.module, document.baseURI).href : vendor.module;
          const workerUrl = vendor.local
            ? new URL(vendor.worker, document.baseURI).href : vendor.worker;
          let timeoutId;
          const lib = await Promise.race([
            import(moduleUrl),
            new Promise((resolve, reject) => {
              timeoutId = window.setTimeout(() => reject(new Error('PDF.js load timeout')), 4500);
            })
          ]).finally(() => window.clearTimeout(timeoutId));
          if (!lib || typeof lib.getDocument !== 'function') continue;
          lib.GlobalWorkerOptions.workerSrc = workerUrl;
          state.lib = lib;
          return lib;
        } catch (err) {
        }
      }
      state.lastVendorFailure = Date.now();
      return null;
    }());
    try { return await state.loader; }
    finally { state.loader = null; }
  }

  function captureScrollPosition(n) {
    if (!n.scroll || !n.scroll.children.length) return {page: state.page, fraction: 0};
    const y = n.scroll.scrollTop;
    let selected = n.scroll.children[0];
    for (const item of n.scroll.children) {
      if (item.offsetTop + item.offsetHeight > y + 3) { selected = item; break; }
    }
    return {
      page: Number(selected.dataset.page) || 1,
      fraction: Math.max(0, Math.min(1, (y - selected.offsetTop) / Math.max(1, selected.offsetHeight)))
    };
  }
  function restoreScrollPosition(n, old) {
    if (!n.scroll) return;
    const page = Math.max(1, Math.min(state.pages, old.page));
    const element = n.scroll.querySelector('[data-page="' + page + '"]');
    if (!element) return;
    n.scroll.scrollTop = Math.max(0, element.offsetTop + old.fraction * element.offsetHeight);
    state.page = page;
    updatePdfToolbar();
  }

  async function renderPdfDocument(pdf, scale, token) {
    const fragment = document.createDocumentFragment();
    const pixelRatio = Math.min(2, window.devicePixelRatio || 1);
    const pages = pdf.numPages;
    for (let index = 1; index <= pages; index++) {
      if (state.seq !== token) throw new Error('superseded');
      const page = await pdf.getPage(index);
      const viewport = page.getViewport({scale: scale});
      const wrapper = document.createElement('div');
      wrapper.className = 'qp-pdfjs-page';
      wrapper.dataset.page = String(index);
      wrapper.style.width = viewport.width + 'px';
      wrapper.style.height = viewport.height + 'px';
      wrapper.setAttribute('aria-label', tr('ui.browser.pdf_page') + ' ' + index);
      const canvas = document.createElement('canvas');
      canvas.className = 'qp-pdfjs-canvas';
      canvas.width = Math.round(viewport.width * pixelRatio);
      canvas.height = Math.round(viewport.height * pixelRatio);
      canvas.style.width = viewport.width + 'px';
      canvas.style.height = viewport.height + 'px';
      const ctx = canvas.getContext('2d', {alpha: false});
      if (!ctx) throw new Error('Canvas not available');
      await page.render({canvasContext: ctx, viewport: viewport,
        transform: pixelRatio === 1 ? null : [pixelRatio, 0, 0, pixelRatio, 0, 0]
      }).promise;
      wrapper.appendChild(canvas);
      fragment.appendChild(wrapper);
    }
    if (state.seq !== token) throw new Error('superseded');
    return fragment;
  }

  async function refreshPdfPages(pdf, url, token, desiredFit) {
    const n = getViewerNodes();
    if (!n.scroll) return false;
    const old = captureScrollPosition(n);
    let scale = state.scale;
    if (desiredFit) {
      const first = await pdf.getPage(1);
      const width = first.getViewport({scale: 1}).width;
      // The PDF.js shell is hidden during the first render: its scroll width
      // is zero. Measure the containing stage instead to avoid tiny pages.
      const available = n.scroll.clientWidth ||
        (n.shell.parentElement && n.shell.parentElement.clientWidth) ||
        (n.frame && n.frame.clientWidth) || window.innerWidth * 0.65;
      scale = Math.min(1.4, Math.max(0.45, (available - 48) / width));
    }
    const fragment = await renderPdfDocument(pdf, scale, token);
    if (state.seq !== token || n.scroll !== getById('quipu_pdfjs_scroll')) return false;
    n.scroll.replaceChildren(fragment);
    state.pdf = pdf;
    state.url = url;
    state.pages = pdf.numPages;
    state.scale = scale;
    showPdfCanvas();
    restoreScrollPosition(n, old);
    setPreviewStatus('', false);
    setPreviewBusy(false);
    return true;
  }

  async function loadPdfPreview(url) {
    // Shiny's renderUI may not have inserted the new viewer yet. Keep the
    // request until its DOM is present instead of silently discarding it.
    state.desiredUrl = url;
    const n = syncViewerMount();
    if (!n.frame || !n.shell || !n.scroll) return;
    if (state.loadingUrl === url) return;
    if (state.url === url && state.pdf && n.shell === state.node) {
      if (!state.nativeMode) showPdfCanvas();
      setPreviewBusy(false);
      return;
    }
    if (state.loadingTask && state.loadingUrl && state.loadingUrl !== url) {
      disposePdfPreview(state.loadingTask);
      state.loadingTask = null;
    }
    const token = ++state.seq;
    state.loadingUrl = url;
    setPreviewBusy(true);
    // Keep the last valid canvas visible until a replacement is fully drawn.
    if (!state.pdf) setNativeViewer(url, false);
    let nextPdf = null;
    let task = null;
    try {
      const lib = await loadPdfJs();
      if (state.seq !== token || !getById('quipu_pdf_viewer')) return;
      if (!lib) {
        // PDF.js is optional. Native viewer works offline, but reloading a
        // native iframe cannot preserve its page/zoom across document changes.
        setNativeViewer(url, false);
        setPreviewStatus('', false);
        return;
      }
      task = lib.getDocument({url: url, withCredentials: true,
        isEvalSupported: false, useSystemFonts: true});
      state.loadingTask = task;
      nextPdf = await task.promise;
      if (state.seq !== token) return;
      const previous = state.pdf;
      const committed = await refreshPdfPages(nextPdf, url, token, state.fit);
      if (!committed || state.seq !== token) return;
      nextPdf = null; // Ownership transferred to state.pdf.
      if (previous && previous !== state.pdf) disposePdfPreview(previous);
    } catch (error) {
      if (state.seq !== token) return;
      // Use the native viewer when PDF.js cannot render the current PDF.
      console.warn('Quipu PDF preview refresh failed:', error);
      if (!state.pdf || state.url !== url) {
        disposePdfPreview(state.pdf);
        state.pdf = null;
        state.url = url;
        state.pages = 0;
        state.nativeMode = true;
        setNativeViewer(url, true);
        const back = getById('quipu_pdf_native_back');
        if (back) back.hidden = true;
      }
      setPreviewStatus('ui.browser.pdf_preview_failed', true);
    } finally {
      if (nextPdf && nextPdf !== state.pdf) disposePdfPreview(nextPdf);
      if (state.loadingTask === task) state.loadingTask = null;
      if (state.seq === token) {
        state.loadingUrl = null;
        setPreviewBusy(false);
      }
    }
  }

  function requestPdfPreview(url) {
    if (!url) return;
    state.desiredUrl = url;
    if (getById('quipu_pdf_viewer')) void loadPdfPreview(url);
  }

  // A custom message can arrive before Shiny attaches the renderUI content,
  // especially on Word -> Certificate -> Word and on engine re-detection.
  // Watch for a new viewer mount and replay only the latest requested PDF.
  function retryPreviewAfterMount() {
    if (state.mountCheckQueued) return;
    state.mountCheckQueued = true;
    window.requestAnimationFrame(function () {
      state.mountCheckQueued = false;
      const shell = getById('quipu_pdfjs_shell');
      const frame = getById('quipu_pdf_viewer');
      if (!shell || !frame || !state.desiredUrl) return;
      if (shell !== state.node || (!state.loadingUrl && state.url !== state.desiredUrl)) {
        void loadPdfPreview(state.desiredUrl);
      }
    });
  }
  if (typeof MutationObserver !== 'undefined' && document.documentElement) {
    const previewMountObserver = new MutationObserver(retryPreviewAfterMount);
    previewMountObserver.observe(document.documentElement, {childList: true, subtree: true});
  }

  async function setPdfScale(value, fit) {
    if (!state.pdf || !state.url) return;
    const desired = Math.max(0.45, Math.min(3, value));
    const previousScale = state.scale;
    const previousFit = state.fit;
    state.fit = fit;
    if (!fit && Math.abs(previousScale - desired) < 0.0001 && !previousFit) return;
    const token = ++state.seq;
    // A zoom made during a pending replacement supersedes that render;
    // replay the new document afterward, at the requested scale.
    state.loadingUrl = null;
    state.scale = desired;
    setPreviewBusy(true);
    try { await refreshPdfPages(state.pdf, state.url, token, fit); }
    catch (err) {
      if (token === state.seq) { state.scale = previousScale; state.fit = previousFit;
        setPreviewBusy(false); console.warn('Quipu PDF redraw failed:', err);
        setPreviewStatus('ui.browser.pdf_render_failed', true); }
    } finally {
      if (state.seq === token && state.desiredUrl && state.desiredUrl !== state.url) {
        requestPdfPreview(state.desiredUrl);
      }
    }
  }
  function goToPdfPage(page) {
    const n = getViewerNodes();
    if (!n.scroll || !state.pages) return;
    const number = Math.max(1, Math.min(state.pages, Number(page) || 1));
    const element = n.scroll.querySelector('[data-page="' + number + '"]');
    if (element) n.scroll.scrollTop = element.offsetTop;
    state.page = number;
    updatePdfToolbar();
  }
  document.addEventListener('click', function (e) {
    const button = e.target.closest('[data-qp-pdf-action]');
    if (!button) return;
    const action = button.dataset.qpPdfAction;
    if (action === 'prev') goToPdfPage(state.page - 1);
    if (action === 'next') goToPdfPage(state.page + 1);
    if (action === 'zoom-in') setPdfScale(state.scale * 1.2, false);
    if (action === 'zoom-out') setPdfScale(state.scale / 1.2, false);
    if (action === 'fit') setPdfScale(state.scale, true);
    if (action === 'native' && state.url) {
      state.nativeMode = true;
      setNativeViewer(state.url, false);
    }
    if (action === 'back') showPdfCanvas();
    if (action === 'download' && state.url) {
      const anchor = document.createElement('a');
      anchor.href = state.url;
      anchor.download = 'quipu_preview.pdf';
      document.body.appendChild(anchor);
      anchor.click();
      anchor.remove();
    }
    if (action === 'print' && state.url) {
      window.open(state.url, '_blank', 'noopener,noreferrer');
    }
  });
  document.addEventListener('change', function (e) {
    if (e.target.id === 'quipu_pdfjs_page') goToPdfPage(e.target.value);
  });
  document.addEventListener('keydown', function (e) {
    if (e.target.id === 'quipu_pdfjs_page' && e.key === 'Enter') {
      e.preventDefault(); goToPdfPage(e.target.value);
    }
  });
  document.addEventListener('scroll', function (e) {
    const n = getViewerNodes();
    if (e.target !== n.scroll || !state.pdf) return;
    if (state.scrollTimer) clearTimeout(state.scrollTimer);
    state.scrollTimer = setTimeout(function () {
      const pos = captureScrollPosition(n);
      state.page = pos.page;
      updatePdfToolbar();
    }, 75);
  }, {capture: true, passive: true});

  // Responsive fit mode preserves the current page when panels are resized.
  let resizeTimer = null;
  window.addEventListener('resize', function () {
    if (resizeTimer) window.clearTimeout(resizeTimer);
    resizeTimer = window.setTimeout(function () {
      const n = getViewerNodes();
      if (state.fit && state.pdf && n.scroll && !n.shell.hidden && n.scroll.clientWidth > 0) {
        setPdfScale(state.scale, true);
      }
    }, 180);
  }, {passive: true});

  $(document).on('shiny:inputchanged', function (event) {
    if (/^(fila_prev_word|map_|man_|render_|image_|fec_|qr_)/.test(event.name || '') &&
        getById('quipu_pdf_viewer')) {
      // Debouncing is performed by Shiny. Do not leave a permanent "Updating"
      // banner if a reactive input did not actually produce a new PDF.
      setPreviewStatus('', false);
    }
  });
  Shiny.addCustomMessageHandler('quipu_preview_error', function (msg) {
    setPreviewBusy(false);
    console.warn('Quipu PDF preview error:', msg?.error_key || msg?.error || 'unknown');
    setPreviewStatus('ui.browser.pdf_preview_update_failed', true);
  });
  document.addEventListener('quipu:language-changed', () => {
    if (visibleErrorKey) setPreviewStatus(visibleErrorKey, true);
    const pages = document.querySelectorAll('.qp-pdfjs-page[data-page]');
    pages.forEach(page => page.setAttribute('aria-label',
      tr('ui.browser.pdf_page') + ' ' + page.dataset.page));
  });
  Shiny.addCustomMessageHandler('quipu_preview_load', function (msg) {
    if (!msg || !msg.url) return;
    requestPdfPreview(msg.url);
  });
}());
