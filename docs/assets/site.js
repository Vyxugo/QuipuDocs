'use strict';
(function () {
  const navButton = document.querySelector('.nav-toggle');
  const nav = document.querySelector('.main-nav');
  if (navButton && nav) {
    const closeMenu = () => {
      navButton.setAttribute('aria-expanded', 'false');
      navButton.setAttribute('aria-label', 'Abrir menú');
      nav.classList.remove('is-open');
    };
    navButton.addEventListener('click', () => {
      const isOpen = navButton.getAttribute('aria-expanded') === 'true';
      navButton.setAttribute('aria-expanded', String(!isOpen));
      navButton.setAttribute('aria-label', isOpen ? 'Abrir menú' : 'Cerrar menú');
      nav.classList.toggle('is-open', !isOpen);
    });
    nav.addEventListener('click', event => { if (event.target.closest('a')) closeMenu(); });
    document.addEventListener('keydown', event => { if (event.key === 'Escape') closeMenu(); });
    document.addEventListener('click', event => {
      if (!nav.contains(event.target) && !navButton.contains(event.target)) closeMenu();
    });
  }
  document.querySelectorAll('.copy-code').forEach(button => {
    button.addEventListener('click', async () => {
      const code = button.closest('.code-block')?.querySelector('code')?.textContent;
      if (!code) return;
      try {
        await navigator.clipboard.writeText(code.trim());
        const previous = button.textContent;
        button.textContent = 'Copiado ✓';
        window.setTimeout(() => { button.textContent = previous; }, 1800);
      } catch (_) {
        button.textContent = 'Selecciona el texto';
      }
    });
  });
})();
