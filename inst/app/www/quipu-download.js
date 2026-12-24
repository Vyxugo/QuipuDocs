// Downloads for the version that runs inside the browser. There, files come
// from a service worker instead of a server, and browsers do not send download
// links through it. The file is requested by the page and then saved.
(function () {
  'use strict';
  const nameFrom = (header) => {
    const encoded = /filename\*=(?:UTF-8|utf-8)''([^;]+)/.exec(header || '');
    if (encoded) {
      try { return decodeURIComponent(encoded[1]); } catch (error) { /* plain name below */ }
    }
    const plain = /filename="?([^";]+)"?/.exec(header || '');
    return plain ? plain[1] : '';
  };
  const save = async (link) => {
    if (link.dataset.quipuBusy) return;
    link.dataset.quipuBusy = 'true';
    link.setAttribute('aria-busy', 'true');
    const address = link.href;
    try {
      const response = await fetch(address);
      if (!response.ok) throw new Error(`Download failed (${response.status})`);
      const file = URL.createObjectURL(await response.blob());
      const anchor = document.createElement('a');
      anchor.href = file;
      anchor.download = nameFrom(response.headers.get('content-disposition')) || 'quipu';
      document.body.appendChild(anchor);
      anchor.click();
      anchor.remove();
      setTimeout(() => URL.revokeObjectURL(file), 60000);
    } catch (error) {
      console.error('Quipu download:', error);
      window.open(address, '_blank');
    } finally {
      delete link.dataset.quipuBusy;
      link.removeAttribute('aria-busy');
    }
  };
  document.addEventListener('click', (event) => {
    const link = event.target.closest && event.target.closest('a.shiny-download-link');
    if (!link || !link.getAttribute('href') || link.classList.contains('disabled')) return;
    event.preventDefault();
    save(link);
  });
}());
