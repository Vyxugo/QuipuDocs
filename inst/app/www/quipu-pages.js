// Split the converted Word document into sheets. Runs inside the isolated
// preview frame, never in the application page.
(() => {
  const PT = 96 / 72;
  const sheets = [];
  const sizes = new Map();
  const newSheet = section => {
    const d = section.dataset;
    const first = !sheets.some(s => s.section === section);
    const number = sheets.length + 1;
    const el = document.createElement('div');
    const w = +d.w, h = +d.h;
    const key = `p${Math.round(w)}x${Math.round(h)}`;
    sizes.set(key, [w, h]);
    el.className = 'sheet ' + key;
    el.style.width = w + 'pt';
    el.style.height = h + 'pt';
    document.body.appendChild(el);
    const part = kind => {
      const find = type => section.querySelector(`:scope > [data-part="${kind} ${type}"]`);
      if ('first' in d && first) return find('first');
      if ('even' in d && number % 2 === 0) return find('even');
      return find('default');
    };
    const place = (kind, css) => {
      const source = part(kind);
      const box = document.createElement('div');
      box.className = kind === 'header' ? 'head' : 'foot';
      Object.assign(box.style, {left: d.l + 'pt', width: (w - d.l - d.r) + 'pt'}, css);
      if (source) box.append(...[...source.cloneNode(true).childNodes]);
      el.appendChild(box);
      spreadTabs(box);
      pin(box, el);
      return box.offsetHeight / PT;
    };
    const head = place('header', {top: d.hd + 'pt'});
    const foot = place('footer', {bottom: d.ft + 'pt'});
    const top = Math.max(+d.t, head ? +d.hd + head : 0);
    const bottom = Math.max(+d.b, foot ? +d.ft + foot : 0);
    const area = document.createElement('div');
    area.className = 'area';
    Object.assign(area.style, {left: d.l + 'pt', top: top + 'pt', width: (w - d.l - d.r) + 'pt'});
    el.appendChild(area);
    const sheet = {el, area, section, limit: (h - top - bottom) * PT};
    sheets.push(sheet);
    return sheet;
  };
  // Tabs in headers push the text to the center or to the right edge.
  const spreadTabs = box => box.querySelectorAll('.p').forEach(p => {
    const tabs = p.querySelectorAll('.tab');
    if (!tabs.length || p.closest('td')) return;
    const parts = [document.createElement('span')];
    [...p.childNodes].forEach(child => {
      const tab = child.nodeType === 1 && (child.matches('.tab') || child.querySelector('.tab'));
      if (!tab) { parts[parts.length - 1].appendChild(child); return; }
      if (child.matches('.tab')) child.remove();
      else {
        // A run can hold text on both sides of its tab.
        const range = document.createRange();
        const mark = child.querySelector('.tab');
        range.setStartAfter(mark);
        range.setEnd(child, child.childNodes.length);
        const after = child.cloneNode(false);
        after.appendChild(range.extractContents());
        mark.remove();
        parts[parts.length - 1].appendChild(child);
        parts.push(document.createElement('span'));
        parts[parts.length - 1].appendChild(after);
        return;
      }
      parts.push(document.createElement('span'));
    });
    p.replaceChildren(...parts);
    p.style.display = 'flex';
    p.style.justifyContent = 'space-between';
    p.style.whiteSpace = 'pre-wrap';
  });
  const pin = (box, sheet) => box.querySelectorAll('.pin').forEach(el => sheet.appendChild(el));
  const full = sheet => {
    // Measure to the lower edge of the last block, not its empty margin.
    const last = sheet.area.lastElementChild;
    if (!last) return false;
    return last.getBoundingClientRect().bottom - sheet.area.getBoundingClientRect().top >
      sheet.limit + 1;
  };
  const bottomOf = sheet => sheet.area.getBoundingClientRect().top + sheet.limit + 1;

  // Keep the lines that fit and return the rest of the paragraph.
  const splitText = (block, limit) => {
    if (block.querySelector('img,.crop,.box,.missing,.shape')) return null;
    const walker = document.createTreeWalker(block, NodeFilter.SHOW_TEXT);
    const nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    const total = nodes.reduce((sum, node) => sum + node.length, 0);
    if (total < 80) return null;
    const range = document.createRange();
    const locate = offset => {
      for (const node of nodes) {
        if (offset <= node.length) return [node, offset];
        offset -= node.length;
      }
      return [nodes[nodes.length - 1], nodes[nodes.length - 1].length];
    };
    const fits = offset => {
      range.setStart(...locate(Math.max(0, offset - 1)));
      range.setEnd(...locate(offset));
      return range.getBoundingClientRect().bottom <= limit;
    };
    let low = 0, high = total;
    while (low < high) {
      const middle = Math.ceil((low + high) / 2);
      if (fits(middle)) low = middle; else high = middle - 1;
    }
    const text = nodes.map(node => node.data).join('');
    // End at a word, and never leave a single short line behind.
    while (low > 0 && !/\s/.test(text[low - 1])) low -= 1;
    const line = parseFloat(getComputedStyle(block).lineHeight) || 16;
    const used = limit - block.getBoundingClientRect().top;
    if (low < 40 || total - low < 40 || used < 2 * line) return null;
    range.setStart(...locate(low));
    range.setEnd(block, block.childNodes.length);
    const rest = block.cloneNode(false);
    rest.appendChild(range.extractContents());
    rest.style.marginTop = '0';
    rest.style.textIndent = '0';
    rest.removeAttribute('data-new');
    if (getComputedStyle(block).textAlign === 'justify') block.style.textAlignLast = 'justify';
    block.style.marginBottom = '0';
    return rest;
  };
  const splitTable = (table, limit) => {
    const rows = [...table.tBodies[0].rows];
    let keep = rows.findIndex(row => row.getBoundingClientRect().bottom > limit);
    if (keep < 0) return null;
    const heads = rows.filter((row, i) => 'head' in row.dataset &&
      rows.slice(0, i).every(r => 'head' in r.dataset)).length;
    // Do not cut through vertically merged cells.
    while (keep > heads && rows[keep].querySelector('[data-merge=more]')) keep -= 1;
    if (keep <= heads) {
      keep = rows.findIndex(row => row.getBoundingClientRect().bottom > limit);
      if (keep <= heads) return null;
    }
    const rest = table.cloneNode(false);
    rest.appendChild(table.querySelector('colgroup').cloneNode(true));
    const body = rest.appendChild(document.createElement('tbody'));
    rows.slice(0, heads).forEach(row => body.appendChild(row.cloneNode(true)));
    rows.slice(keep).forEach(row => body.appendChild(row));
    return rest;
  };
  const mergeCells = table => {
    // Draw vertically merged cells as one cell spanning its rows.
    const open = new Map();
    [...table.tBodies[0].rows].forEach(row => {
      let column = 0;
      [...row.cells].forEach(cell => {
        const span = cell.colSpan || 1;
        if (cell.dataset.merge === 'more' && open.has(column)) {
          const owner = open.get(column);
          owner.rowSpan += 1;
          if (cell.style.borderBottom) owner.style.borderBottom = cell.style.borderBottom;
          cell.dataset.drop = '';
        } else if (cell.dataset.merge === 'start') open.set(column, cell);
        else open.delete(column);
        column += span;
      });
    });
    table.querySelectorAll('[data-drop]').forEach(cell => cell.remove());
  };

  const layout = () => {
    let sheet = null;
    document.querySelectorAll('section').forEach(section => {
      const same = sheet && 'continue' in section.dataset &&
        sheet.section.dataset.w === section.dataset.w;
      if (!same) sheet = newSheet(section);
      const queue = [...section.querySelector('.flow').children];
      while (queue.length) {
        let block = queue.shift();
        const page = block.querySelector(':scope .brk');
        if (page) {
          // Text before the page break stays; the rest starts a new sheet.
          const range = document.createRange();
          range.setStartAfter(page);
          range.setEnd(block, block.childNodes.length);
          const rest = block.cloneNode(false);
          rest.appendChild(range.extractContents());
          page.remove();
          const hasRest = rest.textContent.trim() || rest.querySelector('img');
          if (hasRest) { rest.dataset.new = ''; queue.unshift(rest); }
          else if (queue.length) queue[0].dataset.new = '';
          if (!block.textContent.trim() && !block.querySelector('img')) continue;
        }
        if ('new' in block.dataset && sheet.area.childElementCount) sheet = newSheet(section);
        sheet.area.appendChild(block);
        pin(block, sheet.el);
        if (!full(sheet)) continue;
        const limit = bottomOf(sheet);
        const rest = block.tagName === 'TABLE' ? splitTable(block, limit) : splitText(block, limit);
        if (rest) { queue.unshift(rest); sheet = newSheet(section); continue; }
        if (sheet.area.childElementCount === 1) {
          if (queue.length) sheet = newSheet(section);
          continue;
        }
        // Take headings and captions along with the block they introduce.
        const moved = [block];
        let previous = block.previousElementSibling;
        while (previous && 'keep' in previous.dataset && previous.previousElementSibling) {
          moved.unshift(previous);
          previous = previous.previousElementSibling;
        }
        moved.forEach(item => item.remove());
        moved.forEach(item => item.removeAttribute('data-new'));
        // Word drops the space above the first paragraph of a new page.
        if (moved[0].tagName !== 'TABLE') moved[0].style.marginTop = '0';
        queue.unshift(...moved);
        sheet = newSheet(section);
      }
    });
    document.querySelectorAll('.area table, .head table, .foot table').forEach(mergeCells);
    document.querySelectorAll('.pn').forEach(el => { el.textContent = sheets.length; });
    sheets.forEach((s, i) => s.el.querySelectorAll('.pg').forEach(el => { el.textContent = i + 1; }));
    document.querySelectorAll('section').forEach(section => section.remove());
    const style = document.createElement('style');
    style.textContent = [...sizes].map(([key, [w, h]]) =>
      `@page ${key}{size:${w}pt ${h}pt;margin:0}.${key}{page:${key}}`).join('');
    document.head.appendChild(style);
    document.body.dataset.pages = sheets.length;
  };
  const fit = () => {
    const widest = Math.max(...[...sizes.values()].map(size => size[0])) * PT + 40;
    const zoom = Math.min(1, document.documentElement.clientWidth / widest);
    sheets.forEach(s => { s.el.style.zoom = zoom; });
  };
  const start = () => {
    layout();
    fit();
    window.addEventListener('resize', fit);
    window.addEventListener('beforeprint', () => sheets.forEach(s => { s.el.style.zoom = 1; }));
    window.addEventListener('afterprint', fit);
    const save = document.getElementById('save');
    if (save) save.addEventListener('click', () => window.print());
  };
  // Nothing can be measured while the tab that holds this frame is hidden.
  const images = [...document.images].filter(image => !image.complete);
  Promise.all([document.fonts.ready, ...images.map(image => new Promise(done => {
    image.onload = image.onerror = done;
  }))]).then(function whenVisible() {
    if (document.documentElement.clientWidth > 0) start();
    else setTimeout(whenVisible, 150);
  });
})();
