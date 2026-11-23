/**
 * Quipu cell-image API executable for Google Sheets.
 * Deploy ONCE as an Apps Script API executable under the same standard Google
 * Cloud project as the OAuth client used by the calling R app.
 * Invocations through scripts.run run with the *caller's* authorization.
 * Do NOT deploy as a public web app executing as its owner.
 * No tokens, signed getContentUrl() URLs, or image bytes are logged.
 */
function quipuSheet_(spreadsheetId, sheetRef) {
  if (typeof spreadsheetId !== 'string' || !/^[A-Za-z0-9_-]{15,200}$/.test(spreadsheetId))
    throw new Error('Invalid spreadsheet ID.');
  if (typeof sheetRef !== 'string' && typeof sheetRef !== 'number')
    throw new Error('Invalid sheet reference.');
  if (typeof sheetRef === 'number' &&
      (!Number.isInteger(sheetRef) || sheetRef < 1))
    throw new Error('Invalid sheet index.');
  if (typeof sheetRef === 'string' && !sheetRef.trim())
    throw new Error('Invalid sheet name.');
  const book = SpreadsheetApp.openById(spreadsheetId);
  const sheet = typeof sheetRef === 'number'
    ? book.getSheets()[sheetRef - 1]
    : book.getSheetByName(sheetRef);
  if (!sheet) throw new Error('Google Sheets tab was not found.');
  return sheet;
}

function quipuImageKind_(value, formula) {
  if (typeof formula === 'string' && /^\s*=\s*IMAGE\s*\(/i.test(formula))
    return 'image_formula';
  if (value && value.valueType === SpreadsheetApp.ValueType.IMAGE)
    return 'cell_image';
  return null;
}

// Convert a one-based column index into Excel/Sheets column letters.
function quipuColumnLabel_(column) {
  let label = '';
  while (column > 0) {
    column -= 1;
    label = String.fromCharCode(65 + column % 26) + label;
    column = Math.floor(column / 26);
  }
  return label;
}

function quipuIndexCellImages(spreadsheetId, sheetRef, maxCells) {
  const sheet = quipuSheet_(spreadsheetId, sheetRef);
  const lastRow = Math.max(sheet.getLastRow(), 1);
  const lastColumn = Math.max(sheet.getLastColumn(), 1);
  const limit = Number(maxCells);
  if (!Number.isInteger(limit) || limit < 1 || limit > 1000000 ||
      lastRow * lastColumn > limit)
    throw new Error('Google Sheets image index exceeds the scan limit.');
  const results = [];
  // Inspect metadata in bounded chunks. No getContentUrl() and no UrlFetchApp
  // calls occur during the index operation.
  const chunkRows = Math.max(1, Math.min(200, Math.floor(20000 / lastColumn)));
  for (let first = 2; first <= lastRow; first += chunkRows) {
    const rows = Math.min(chunkRows, lastRow - first + 1);
    const range = sheet.getRange(first, 1, rows, lastColumn);
    const values = range.getValues();
    const formulas = range.getFormulas();
    for (let ri = 0; ri < rows; ri++) {
      for (let ci = 0; ci < lastColumn; ci++) {
        const kind = quipuImageKind_(values[ri][ci], formulas[ri][ci]);
        if (kind) results.push({
          cell: quipuColumnLabel_(ci + 1) + String(first + ri),
          row: first + ri, column: ci + 1, kind: kind
        });
      }
    }
  }
  return {sheet: sheet.getName(), lastRow: lastRow,
          lastColumn: lastColumn, images: results};
}

function quipuFetchCellImage(spreadsheetId, sheetName, cell, maxBytes) {
  if (typeof sheetName !== 'string' || !sheetName.trim() ||
      typeof cell !== 'string' ||
      !/^[A-Z]+[1-9][0-9]*$/.test(cell))
    throw new Error('Invalid image cell.');
  const limit = Number(maxBytes);
  if (!Number.isInteger(limit) || limit < 1024 || limit > 4000000)
    throw new Error('Invalid image size limit.');
  const sheet = quipuSheet_(spreadsheetId, sheetName);
  const range = sheet.getRange(cell);
  if (range.getNumRows() !== 1 || range.getNumColumns() !== 1 ||
      range.getRow() < 2) throw new Error('Invalid image cell.');
  const formula = range.getFormula();
  const value = range.getValue();
  const kind = quipuImageKind_(value, formula);
  if (kind === 'image_formula') {
    // Only a literal HTTPS first IMAGE() argument is supported: dynamic
    // formulas or formulas referencing other cells are reported as unsupported.
    const match = formula.match(/^\s*=\s*IMAGE\s*\(\s*"(https:\/\/[^"\r\n]+)"\s*(?:[,;)]|$)/i);
    if (!match) throw new Error('IMAGE formula must contain a literal HTTPS URL.');
    return {kind: 'image_formula', url: match[1]};
  }
  if (kind !== 'cell_image') throw new Error('This cell does not contain a native image.');
  // The short-lived, bearer-equivalent URL stays entirely inside Apps Script.
  const url = value.getContentUrl();
  if (!/^https:\/\//i.test(url)) throw new Error('Invalid Google-hosted image URL.');
  const response = UrlFetchApp.fetch(url, {muteHttpExceptions: true,
                                           followRedirects: false});
  if (response.getResponseCode() !== 200)
    throw new Error('Google-hosted image could not be fetched.');
  const blob = response.getBlob();
  const bytes = blob.getBytes();
  if (!bytes.length || bytes.length > limit)
    throw new Error('Google Sheets cell image exceeds the size limit.');
  const mime = String(blob.getContentType()).toLowerCase().split(';')[0].trim();
  if (['image/png', 'image/jpeg', 'image/webp'].indexOf(mime) < 0)
    throw new Error('Unsupported Google Sheets image MIME.');
  return {kind: 'cell_image', mime: mime,
          base64: Utilities.base64Encode(bytes)};
}


/** Read a bounded chunk of display values as the SAME calling user. */
function quipuReadCellTable(spreadsheetId, sheetName, first, count, columns) {
  if (typeof sheetName !== 'string' || !sheetName.trim())
    throw new Error('Invalid tab name.');
  const sheet = quipuSheet_(spreadsheetId, sheetName);
  first = Number(first); count = Number(count); columns = Number(columns);
  if (![first, count, columns].every(Number.isInteger) || first < 1 ||
      count < 1 || count > 200 || columns < 1 || columns > sheet.getLastColumn() ||
      first + count - 1 > Math.max(sheet.getLastRow(), 1) ||
      count * columns > 100000)
    throw new Error('Invalid Google Sheets read range.');
  return sheet.getRange(first, 1, count, columns).getDisplayValues();
}
