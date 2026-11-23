// Update only static Quipu interface strings marked by ui.R.
(function () {
  'use strict';
  const ATTRIBUTES = ['title', 'aria-label', 'placeholder'];

  function updateStaticUi() {
    if (!window.QuipuI18n) return;
    const translate = window.QuipuI18n.t;
    document.querySelectorAll('[data-quipu-i18n]').forEach(element => {
      const key = element.getAttribute('data-quipu-i18n');
      const text = translate(key);
      if (typeof text === 'string' && text !== key &&
          text !== element.textContent) {
        element.textContent = text;
      }
    });
    for (const attribute of ATTRIBUTES) {
      const marker = 'data-quipu-i18n-' + attribute;
      document.querySelectorAll('[' + marker + ']').forEach(element => {
        const key = element.getAttribute(marker);
        const translated = translate(key);
        if (typeof translated === 'string' && translated !== key) {
          element.setAttribute(attribute, translated);
        }
      });
    }
  }

  document.addEventListener('quipu:language-changed', updateStaticUi);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', updateStaticUi, {once: true});
  } else {
    updateStaticUi();
  }
}());
