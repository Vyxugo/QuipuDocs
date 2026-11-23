// Offline tests for the Apps Script bridge, without Google credentials.
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const source = fs.readFileSync(
  __dirname + '/../../inst/apps_script/quipu_cell_images.gs',
  'utf8'
);
const sheet = {
  getName: () => 'Certificates',
  getLastRow: () => 3,
  getLastColumn: () => 3,
  getRange: (arg1, column, rows, cols) => {
    if (typeof arg1 === 'string') {
      const isFormula = arg1 === 'B2';
      return {
        getNumRows: () => 1, getNumColumns: () => 1,
        getRow: () => isFormula ? 2 : 3,
        getFormula: () => isFormula ? '=IMAGE("https://example.org/a.png")' : '',
        getValue: () => isFormula ? '' :
          ({valueType: 'IMAGE', getContentUrl: () => 'https://content.google.test/a'})
      };
    }
    return {
      getValues: () => Array.from({length:rows}, (_,r) =>
        Array.from({length: cols}, (_,c) =>
          (arg1+r === 3 && c === 0) ? {valueType:'IMAGE'} : '')),

      getFormulas: () => Array.from({length:rows}, (_,r) =>
        Array.from({length: cols}, (_,c) =>
          (arg1+r === 2 && c === 1) ? '=IMAGE("https://example.org/a.png")' : '')),

      getDisplayValues: () => Array.from({length:rows}, (_,i) =>
        Array.from({length: cols}, (_,j) => String(arg1+i)+'-'+String(j+1)))
    };
  }
};
const context = {
  SpreadsheetApp: {ValueType: {IMAGE:'IMAGE'}, openById: () => ({
    getSheets: () => [sheet], getSheetByName: n => n === 'Certificates' ? sheet : null
  })},
  UrlFetchApp: {fetch: url => {
    assert.equal(url, 'https://content.google.test/a');
    return {
      getResponseCode: () => 200,
      getBlob: () => ({getBytes: () => Array.from({length: 1024}, () => 5), getContentType: () => 'image/png'})
    };
  }},
  Utilities: {base64Encode: bytes => Buffer.from(bytes).toString('base64')},
};
vm.createContext(context);
vm.runInContext(source, context);
const sid = '12345678901234567890';
const result = context.quipuIndexCellImages(sid, 'Certificates', 100);
assert.equal(result.lastRow, 3);
assert.equal(result.images.length, 2);
assert.equal(result.images[0].cell, 'B2');
assert.equal(result.images[0].kind, 'image_formula');
assert.equal(result.images[1].cell, 'A3');
assert.equal(result.images[1].kind, 'cell_image');
assert.throws(() => context.quipuIndexCellImages(sid,'Certificates',8), /scan limit/);
assert.throws(() => context.quipuIndexCellImages('invalid','Certificates',100), /spreadsheet ID/);
assert.throws(() => context.quipuIndexCellImages(sid,'Missing',100), /not found/);
const image = context.quipuFetchCellImage(sid,'Certificates','A3',2000);
assert.equal(image.kind,'cell_image');
assert.equal(image.mime,'image/png');
assert.ok(image.base64.length>100);
const formula = context.quipuFetchCellImage(sid,'Certificates','B2',2000);
assert.equal(formula.kind,'image_formula');
assert.equal(formula.url,'https://example.org/a.png');
assert.throws(() => context.quipuFetchCellImage(sid,'Certificates','AA0',2000), /Invalid image cell/);
assert.throws(() => context.quipuFetchCellImage(sid,'Certificates','A3',500), /size limit/);
const table = context.quipuReadCellTable(sid,'Certificates',1,2,2);
assert.equal(table.length,2);
assert.equal(table[1][1],'2-2');
assert.throws(() => context.quipuReadCellTable(sid,'Certificates',3,2,2), /Invalid Google Sheets read range/);
assert.equal(context.quipuColumnLabel_(702),'ZZ');
assert.equal(context.quipuColumnLabel_(703),'AAA');
console.log('PASS: Apps Script bridge (index, cell images, table, limits, cell coordinates)');
