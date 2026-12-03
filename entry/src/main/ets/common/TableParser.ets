import { guessCategory, normalizeCategory } from './Categories';
import { coerceDate, parseAmount } from './Format';
import { BillDraft, BillKind, billKey, ParseOutcome } from '../model/BillModels';

const MAX_IMPORT_ROWS: number = 5000;

export class ColumnMap {
  date: number = -1;
  amount: number = -1;
  expense: number = -1;
  income: number = -1;
  typeCol: number = -1;
  category: number = -1;
  note: number = -1;
  merchant: number = -1;
  goods: number = -1;
  status: number = -1;
  valid: boolean = false;
}

function decodeXml(text: string): string {
  let out = '';
  for (let i = 0; i < text.length; i++) {
    if (text.charAt(i) !== '&') {
      out += text.charAt(i);
      continue;
    }
    let semi = text.indexOf(';', i);
    if (semi < 0 || semi - i > 10) {
      out += '&';
      continue;
    }
    let entity = text.substring(i + 1, semi);
    if (entity === 'amp') {
      out += '&';
    } else if (entity === 'lt') {
      out += '<';
    } else if (entity === 'gt') {
      out += '>';
    } else if (entity === 'quot') {
      out += '"';
    } else if (entity === 'apos') {
      out += '\'';
    } else if (entity.charAt(0) === '#') {
      let code = entity.charAt(1) === 'x' || entity.charAt(1) === 'X' ?
        parseInt(entity.substring(2), 16) : parseInt(entity.substring(1), 10);
      if (!isNaN(code) && code > 0) {
        out += String.fromCharCode(code);
      }
    } else {
      out += '&' + entity + ';';
    }
    i = semi;
  }
  return out;
}

function localNameAt(xml: string, start: number): string {
  let j = start;
  let colon = -1;
  while (j < xml.length) {
    let ch = xml.charAt(j);
    if (ch === ':' && colon < 0) {
      colon = j;
      j++;
      continue;
    }
    if (ch === ' ' || ch === '>' || ch === '/' || ch === '\n' || ch === '\r' || ch === '\t') {
      break;
    }
    j++;
  }
  if (colon >= 0) {
    return xml.substring(colon + 1, j);
  }
  return xml.substring(start, j);
}

function indexOfTag(xml: string, name: string, from: number): number {
  let i = from;
  while (i < xml.length) {
    let lt = xml.indexOf('<', i);
    if (lt < 0) {
      return -1;
    }
    let next = lt + 1 < xml.length ? xml.charAt(lt + 1) : '';
    if (next === '/' || next === '?' || next === '!') {
      i = lt + 2;
      continue;
    }
    if (localNameAt(xml, lt + 1) === name) {
      return lt;
    }
    i = lt + 1;
  }
  return -1;
}

function indexOfClose(xml: string, name: string, from: number): number {
  let i = from;
  while (i < xml.length) {
    let p = xml.indexOf('</', i);
    if (p < 0) {
      return -1;
    }
    if (localNameAt(xml, p + 2) === name) {
      return p;
    }
    i = p + 2;
  }
  return -1;
}

function attrOf(openTag: string, name: string): string {
  let key = name + '=';
  let i = 0;
  while (i < openTag.length) {
    let p = openTag.indexOf(key, i);
    if (p < 0) {
      return '';
    }
    let prev = p === 0 ? ' ' : openTag.charAt(p - 1);
    if (prev === ' ' || prev === '\n' || prev === '\t' || prev === '\r' || prev === ':') {
      let quoteAt = p + key.length;
      let quote = openTag.charAt(quoteAt);
      if (quote === '"' || quote === '\'') {
        let end = openTag.indexOf(quote, quoteAt + 1);
        if (end < 0) {
          return '';
        }
        return openTag.substring(quoteAt + 1, end);
      }
    }
    i = p + key.length;
  }
  return '';
}

function concatTextTags(xml: string): string {
  let out = '';
  let from = 0;
  while (from < xml.length) {
    let start = indexOfTag(xml, 't', from);
    if (start < 0) {
      break;
    }
    let openEnd = xml.indexOf('>', start);
    if (openEnd < 0) {
      break;
    }
    if (xml.charAt(openEnd - 1) === '/') {
      from = openEnd + 1;
      continue;
    }
    let close = indexOfClose(xml, 't', openEnd + 1);
    if (close < 0) {
      break;
    }
    out += decodeXml(xml.substring(openEnd + 1, close));
    from = close + 1;
  }
  return out;
}

function stripTagBlock(xml: string, name: string): string {
  let out = '';
  let from = 0;
  while (from < xml.length) {
    let start = indexOfTag(xml, name, from);
    if (start < 0) {
      out += xml.substring(from);
      break;
    }
    out += xml.substring(from, start);
    let openEnd = xml.indexOf('>', start);
    if (openEnd < 0) {
      break;
    }
    if (xml.charAt(openEnd - 1) === '/') {
      from = openEnd + 1;
      continue;
    }
    let close = indexOfClose(xml, name, openEnd + 1);
    if (close < 0) {
      break;
    }
    let closeEnd = xml.indexOf('>', close);
    from = closeEnd < 0 ? close + 1 : closeEnd + 1;
  }
  return out;
}

function innerText(xml: string, name: string): string {
  let start = indexOfTag(xml, name, 0);
  if (start < 0) {
    return '';
  }
  let openEnd = xml.indexOf('>', start);
  if (openEnd < 0 || xml.charAt(openEnd - 1) === '/') {
    return '';
  }
  let close = indexOfClose(xml, name, openEnd + 1);
  if (close < 0) {
    return '';
  }
  return decodeXml(xml.substring(openEnd + 1, close)).trim();
}

export function parseSharedStrings(xml: string): string[] {
  let list: string[] = [];
  let from = 0;
  while (from < xml.length) {
    let start = indexOfTag(xml, 'si', from);
    if (start < 0) {
      break;
    }
    let openEnd = xml.indexOf('>', start);
    if (openEnd < 0) {
      break;
    }
    if (xml.charAt(openEnd - 1) === '/') {
      list.push('');
      from = openEnd + 1;
      continue;
    }
    let close = indexOfClose(xml, 'si', openEnd + 1);
    if (close < 0) {
      break;
    }
    let body = stripTagBlock(xml.substring(openEnd + 1, close), 'rPh');
    list.push(concatTextTags(body));
    from = close + 1;
  }
  return list;
}

function columnIndex(ref: string): number {
  let n = 0;
  let seen = false;
  for (let i = 0; i < ref.length; i++) {
    let code = ref.charCodeAt(i);
    if (code >= 97 && code <= 122) {
      code -= 32;
    }
    if (code < 65 || code > 90) {
      break;
    }
    seen = true;
    n = n * 26 + (code - 64);
  }
  if (!seen) {
    return -1;
  }
  return n - 1;
}

function cellValue(openTag: string, body: string, shared: string[]): string {
  let kind = attrOf(openTag, 't');
  if (kind === 'inlineStr') {
    return concatTextTags(body).trim();
  }
  let raw = innerText(body, 'v');
  if (kind === 's') {
    let index = parseInt(raw);
    if (!isNaN(index) && index >= 0 && index < shared.length) {
      return shared[index].trim();
    }
    return '';
  }
  return raw.trim();
}

export function parseSheetXml(xml: string, shared: string[]): string[][] {
  let rows: string[][] = [];
  let from = 0;
  while (from < xml.length) {
    let start = indexOfTag(xml, 'row', from);
    if (start < 0) {
      break;
    }
    let openEnd = xml.indexOf('>', start);
    if (openEnd < 0) {
      break;
    }
    if (xml.charAt(openEnd - 1) === '/') {
      from = openEnd + 1;
      continue;
    }
    let close = indexOfClose(xml, 'row', openEnd + 1);
    if (close < 0) {
      break;
    }
    let body = xml.substring(openEnd + 1, close);
    let cells: string[] = [];
    let cursor = 0;
    let nextCol = 0;
    while (cursor < body.length) {
      let cellStart = indexOfTag(body, 'c', cursor);
      if (cellStart < 0) {
        break;
      }
      let cellOpenEnd = body.indexOf('>', cellStart);
      if (cellOpenEnd < 0) {
        break;
      }
      let openTag = body.substring(cellStart, cellOpenEnd + 1);
      let value = '';
      if (body.charAt(cellOpenEnd - 1) === '/') {
        cursor = cellOpenEnd + 1;
      } else {
        let cellClose = indexOfClose(body, 'c', cellOpenEnd + 1);
        if (cellClose < 0) {
          break;
        }
        value = cellValue(openTag, body.substring(cellOpenEnd + 1, cellClose), shared);
        cursor = cellClose + 1;
      }
      let col = columnIndex(attrOf(openTag, 'r'));
      let index = col >= 0 ? col : nextCol;
      while (cells.length <= index) {
        cells.push('');
      }
      cells[index] = value;
      nextCol = index + 1;
    }
    if (!isEmptyRow(cells)) {
      rows.push(cells);
    }
    from = close + 1;
  }
  return rows;
}

function stripTags(text: string): string {
  let out = '';
  let inTag = false;
  for (let i = 0; i < text.length; i++) {
    let ch = text.charAt(i);
    if (ch === '<') {
      inTag = true;
      continue;
    }
    if (ch === '>') {
      inTag = false;
      continue;
    }
    if (!inTag) {
      out += ch;
    }
  }
  return out;
}

function markupRows(xml: string, rowName: string, cellNames: string[], useIndex: boolean): string[][] {
  let rows: string[][] = [];
  let from = 0;
  while (from < xml.length) {
    let start = indexOfTag(xml, rowName, from);
    if (start < 0) {
      break;
    }
    let openEnd = xml.indexOf('>', start);
    if (openEnd < 0) {
      break;
    }
    if (xml.charAt(openEnd - 1) === '/') {
      from = openEnd + 1;
      continue;
    }
    let close = indexOfClose(xml, rowName, openEnd + 1);
    if (close < 0) {
      break;
    }
    let body = xml.substring(openEnd + 1, close);
    let cells: string[] = [];
    let cursor = 0;
    while (cursor < body.length) {
      let chosen = -1;
      let cellName = '';
      for (let n = 0; n < cellNames.length; n++) {
        let pos = indexOfTag(body, cellNames[n], cursor);
        if (pos >= 0 && (chosen < 0 || pos < chosen)) {
          chosen = pos;
          cellName = cellNames[n];
        }
      }
      if (chosen < 0) {
        break;
      }
      let cellOpenEnd = body.indexOf('>', chosen);
      if (cellOpenEnd < 0) {
        break;
      }
      let openTag = body.substring(chosen, cellOpenEnd + 1);
      let value = '';
      if (body.charAt(cellOpenEnd - 1) === '/') {
        cursor = cellOpenEnd + 1;
      } else {
        let cellClose = indexOfClose(body, cellName, cellOpenEnd + 1);
        if (cellClose < 0) {
          break;
        }
        let inner = body.substring(cellOpenEnd + 1, cellClose);
        let data = innerText(inner, 'Data');
        value = data.length > 0 ? data : decodeXml(stripTags(inner)).trim();
        cursor = cellClose + 1;
      }
      if (useIndex) {
        let indexText = attrOf(openTag, 'Index');
        let index = parseInt(indexText);
        if (!isNaN(index) && index > cells.length + 1) {
          while (cells.length < index - 1) {
            cells.push('');
          }
        }
      }
      cells.push(value);
    }
    if (!isEmptyRow(cells)) {
      rows.push(cells);
    }
    from = close + 1;
  }
  return rows;
}

export function parseHtmlTable(html: string): string[][] {
  let rowName = indexOfTag(html, 'tr', 0) >= 0 ? 'tr' : 'TR';
  let cellTd = rowName === 'tr' ? 'td' : 'TD';
  let cellTh = rowName === 'tr' ? 'th' : 'TH';
  let names: string[] = [];
  names.push(cellTd);
  names.push(cellTh);
  return markupRows(html, rowName, names, false);
}

export function parseSpreadsheetMl(xml: string): string[][] {
  let rowName = indexOfTag(xml, 'Row', 0) >= 0 ? 'Row' : 'row';
  let cellName = rowName === 'Row' ? 'Cell' : 'cell';
  let names: string[] = [];
  names.push(cellName);
  return markupRows(xml, rowName, names, true);
}

function isEmptyRow(row: string[]): boolean {
  for (let i = 0; i < row.length; i++) {
    if (row[i].trim().length > 0) {
      return false;
    }
  }
  return true;
}

function detectDelimiter(text: string): string {
  let comma = 0;
  let semi = 0;
  let tab = 0;
  let inQuotes = false;
  let lines = 0;
  for (let i = 0; i < text.length && lines < 8; i++) {
    let ch = text.charAt(i);
    if (ch === '"') {
      inQuotes = !inQuotes;
      continue;
    }
    if (inQuotes) {
      continue;
    }
    if (ch === '\n') {
      lines++;
      continue;
    }
    if (ch === ',') {
      comma++;
    } else if (ch === ';') {
      semi++;
    } else if (ch === '\t') {
      tab++;
    }
  }
  if (tab > 0 && tab >= comma && tab >= semi) {
    return '\t';
  }
  if (semi > comma) {
    return ';';
  }
  return ',';
}

export function parseCsv(text: string): string[][] {
  let source = text;
  if (source.length > 0 && source.charCodeAt(0) === 0xFEFF) {
    source = source.substring(1);
  }
  let delimiter = detectDelimiter(source);
  let rows: string[][] = [];
  let row: string[] = [];
  let cell = '';
  let inQuotes = false;
  for (let i = 0; i < source.length; i++) {
    let ch = source.charAt(i);
    if (inQuotes) {
      if (ch === '"') {
        if (i + 1 < source.length && source.charAt(i + 1) === '"') {
          cell += '"';
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell += ch;
      }
      continue;
    }
    if (ch === '"') {
      inQuotes = true;
    } else if (ch === delimiter) {
      row.push(cell.trim());
      cell = '';
    } else if (ch === '\n') {
      row.push(cell.trim());
      cell = '';
      if (!isEmptyRow(row)) {
        rows.push(row);
      }
      row = [];
    } else if (ch !== '\r') {
      cell += ch;
    }
  }
  if (cell.length > 0 || row.length > 0) {
    row.push(cell.trim());
    if (!isEmptyRow(row)) {
      rows.push(row);
    }
  }
  return rows;
}

function normHeader(raw: string): string {
  let out = '';
  for (let i = 0; i < raw.length; i++) {
    let ch = raw.charAt(i);
    let code = raw.charCodeAt(i);
    if (code === 0xFEFF || ch === ' ' || ch === '\t' || ch === '\n' || ch === '\r' || ch === '(' ||
      ch === ')' || ch === '（' || ch === '）' || ch === '_' || ch === '-' || ch === '/' ||
      ch === '\\' || ch === '|' || ch === ':' || ch === '：') {
      continue;
    }
    out += ch.toLowerCase();
  }
  return out;
}

function isDateHeader(name: string): boolean {
  if (name === 'date' || name === 'time' || name === 'datetime') {
    return true;
  }
  if (name.indexOf('状态') >= 0 || name.indexOf('方式') >= 0) {
    return false;
  }
  return name.indexOf('日期') >= 0 || name.indexOf('时间') >= 0;
}

function isAmountHeader(name: string): boolean {
  if (name === 'amount' || name === 'money' || name === 'amt' || name === '发生额' || name === '数额') {
    return true;
  }
  if (name.indexOf('支出') >= 0 || name.indexOf('收入') >= 0) {
    return false;
  }
  return name.indexOf('金额') >= 0;
}

function isExpenseHeader(name: string): boolean {
  return name === '支出' || name === '支出金额' || name === '支出元' || name === '借方';
}

function isIncomeHeader(name: string): boolean {
  return name === '收入' || name === '收入金额' || name === '收入元' || name === '贷方';
}

function isTypeHeader(name: string): boolean {
  return name === '收支' || name === '收入支出' || name === '收支类型' || name === '方向' ||
    name === 'type' || name === '类型';
}

function isCategoryHeader(name: string): boolean {
  return name.indexOf('分类') >= 0 || name.indexOf('类别') >= 0 || name.indexOf('类目') >= 0 ||
    name === '科目' || name === 'category';
}

function isMerchantHeader(name: string): boolean {
  return name === '交易对方' || name === '对方' || name === '对方户名' || name === '对方名称' ||
    name === '商户' || name === '商家' || name === '商户名称' || name === '收款方' || name === '交易对象';
}

function isGoodsHeader(name: string): boolean {
  return name === '商品' || name === '商品说明' || name === '商品名称';
}

function isNoteHeader(name: string): boolean {
  return name === '备注' || name === '说明' || name === '摘要' || name === '描述' ||
    name === '用途' || name === 'note' || name === 'memo' || name === 'remark';
}

function isStatusHeader(name: string): boolean {
  return name === '当前状态' || name === '交易状态' || name === '状态';
}

function mapColumns(headers: string[]): ColumnMap {
  let map = new ColumnMap();
  for (let i = 0; i < headers.length; i++) {
    let name = normHeader(headers[i]);
    if (map.date < 0 && isDateHeader(name)) {
      map.date = i;
    } else if (map.expense < 0 && isExpenseHeader(name)) {
      map.expense = i;
    } else if (map.income < 0 && isIncomeHeader(name)) {
      map.income = i;
    } else if (map.amount < 0 && isAmountHeader(name)) {
      map.amount = i;
    } else if (map.typeCol < 0 && isTypeHeader(name)) {
      map.typeCol = i;
    } else if (map.status < 0 && isStatusHeader(name)) {
      map.status = i;
    } else if (map.merchant < 0 && isMerchantHeader(name)) {
      map.merchant = i;
    } else if (map.goods < 0 && isGoodsHeader(name)) {
      map.goods = i;
    } else if (map.note < 0 && isNoteHeader(name)) {
      map.note = i;
    } else if (map.category < 0 && isCategoryHeader(name)) {
      map.category = i;
    }
  }
  if (map.category < 0) {
    for (let i = 0; i < headers.length; i++) {
      let name = normHeader(headers[i]);
      if ((name === '交易类型' || name === '类型') && i !== map.typeCol && i !== map.date && i !== map.amount) {
        map.category = i;
        break;
      }
    }
  }
  map.valid = map.amount >= 0 || map.expense >= 0 || map.income >= 0;
  return map;
}

function cellAt(row: string[], index: number): string {
  if (index < 0 || index >= row.length) {
    return '';
  }
  return row[index].trim();
}

function columnLooksLikeType(rows: string[][], index: number, start: number): boolean {
  let hit = 0;
  let seen = 0;
  for (let i = start; i < rows.length && seen < 8; i++) {
    let value = cellAt(rows[i], index);
    if (value.length === 0) {
      continue;
    }
    seen++;
    if (value === '支出' || value === '收入' || value === '不计收支' || value === '收' || value === '支') {
      hit++;
    }
  }
  return seen > 0 && hit * 2 >= seen;
}

function refineColumns(rows: string[][], headerIndex: number, map: ColumnMap): void {
  let dataStart = headerIndex + 1;
  if (map.typeCol >= 0 && !columnLooksLikeType(rows, map.typeCol, dataStart) && map.category < 0) {
    map.category = map.typeCol;
    map.typeCol = -1;
  }
  if (map.amount >= 0 && columnLooksLikeType(rows, map.amount, dataStart) && map.typeCol < 0) {
    map.typeCol = map.amount;
    map.amount = -1;
  }
  map.valid = map.amount >= 0 || map.expense >= 0 || map.income >= 0;
}

function findHeader(rows: string[][]): number {
  let limit = rows.length < 40 ? rows.length : 40;
  for (let i = 0; i < limit; i++) {
    let map = mapColumns(rows[i]);
    if (map.valid && (map.date >= 0 || map.typeCol >= 0 || map.merchant >= 0)) {
      return i;
    }
  }
  return -1;
}

function parseType(raw: string): string {
  let text = raw.trim().toLowerCase();
  if (text.length === 0) {
    return '';
  }
  if (text.indexOf('不计') >= 0) {
    return 'skip';
  }
  if (text === '收入' || text === '收' || text === '入' || text === 'income' || text === '贷' || text === '+') {
    return BillKind.INCOME;
  }
  if (text === '支出' || text === '支' || text === '出' || text === 'expense' || text === '借' || text === '-') {
    return BillKind.EXPENSE;
  }
  return '';
}

function shouldSkipStatus(status: string): boolean {
  return status.indexOf('失败') >= 0 || status.indexOf('关闭') >= 0 || status.indexOf('未支付') >= 0 ||
    status.indexOf('已取消') >= 0 || status.indexOf('交易关闭') >= 0;
}

function mergedNote(row: string[], map: ColumnMap): string {
  let merchant = cellAt(row, map.merchant);
  let goods = cellAt(row, map.goods);
  let note = cellAt(row, map.note);
  let text = '';
  if (merchant.length > 0) {
    text = merchant;
  }
  if (goods.length > 0 && goods !== merchant) {
    text = text.length > 0 ? text + ' ' + goods : goods;
  }
  if (note.length > 0 && text.indexOf(note) < 0) {
    text = text.length > 0 ? text + ' ' + note : note;
  }
  if (text.length > 300) {
    return text.substring(0, 300);
  }
  return text;
}

export function buildDrafts(rows: string[][], existing: Map<string, boolean>): ParseOutcome {
  let outcome = new ParseOutcome();
  if (rows.length === 0) {
    outcome.warnings.push('表格是空的');
    return outcome;
  }
  let headerIndex = findHeader(rows);
  if (headerIndex < 0) {
    outcome.warnings.push('没有找到表头。请包含日期和金额列，或直接导入微信、支付宝导出的账单');
    return outcome;
  }
  let map = mapColumns(rows[headerIndex]);
  refineColumns(rows, headerIndex, map);
  if (!map.valid || map.date < 0) {
    outcome.warnings.push('需要能识别出日期列，以及金额列或收入/支出列');
    return outcome;
  }
  let start = headerIndex + 1;
  let end = rows.length;
  if (end - start > MAX_IMPORT_ROWS) {
    outcome.warnings.push('表格超过 5000 行，只导入前 5000 笔');
    end = start + MAX_IMPORT_ROWS;
  }
  for (let i = start; i < end; i++) {
    let row = rows[i];
    if (isEmptyRow(row)) {
      continue;
    }
    let status = cellAt(row, map.status);
    if (shouldSkipStatus(status)) {
      outcome.skipped++;
      continue;
    }
    let typed = parseType(cellAt(row, map.typeCol));
    if (typed === 'skip') {
      outcome.skipped++;
      continue;
    }
    let billType = typed;
    let cents = 0;
    let foundAmount = false;
    if (map.expense >= 0 || map.income >= 0) {
      let expense = parseAmount(cellAt(row, map.expense));
      let income = parseAmount(cellAt(row, map.income));
      let expenseCents = expense.ok && expense.cents !== 0 ? Math.abs(expense.cents) : 0;
      let incomeCents = income.ok && income.cents !== 0 ? Math.abs(income.cents) : 0;
      if (expenseCents > 0 && incomeCents === 0) {
        cents = expenseCents;
        billType = BillKind.EXPENSE;
        foundAmount = true;
      } else if (incomeCents > 0 && expenseCents === 0) {
        cents = incomeCents;
        billType = BillKind.INCOME;
        foundAmount = true;
      } else if (incomeCents > 0 && expenseCents > 0) {
        if (incomeCents > expenseCents) {
          cents = incomeCents;
          billType = BillKind.INCOME;
        } else {
          cents = expenseCents;
          billType = BillKind.EXPENSE;
        }
        foundAmount = true;
      }
    }
    if (!foundAmount && map.amount >= 0) {
      let amount = parseAmount(cellAt(row, map.amount));
      if (amount.ok && amount.cents !== 0) {
        if (amount.cents < 0) {
          cents = -amount.cents;
          if (billType.length === 0) {
            billType = BillKind.EXPENSE;
          }
        } else {
          cents = amount.cents;
        }
        foundAmount = true;
      }
    }
    if (!foundAmount || cents <= 0) {
      outcome.skipped++;
      continue;
    }
    if (billType !== BillKind.INCOME && billType !== BillKind.EXPENSE) {
      billType = BillKind.EXPENSE;
    }
    let billDate = coerceDate(cellAt(row, map.date));
    if (billDate.length === 0) {
      outcome.skipped++;
      continue;
    }
    let note = mergedNote(row, map);
    let category = normalizeCategory(cellAt(row, map.category), billType, note);
    if (category === '其他') {
      category = guessCategory(note + cellAt(row, map.category), billType);
    }
    let key = billKey(billType, billDate, cents, category, note);
    if (existing.has(key)) {
      outcome.duplicates++;
      continue;
    }
    existing.set(key, true);
    let draft = new BillDraft();
    draft.billType = billType;
    draft.amountCents = cents;
    draft.category = category;
    draft.note = note;
    draft.billDate = billDate;
    outcome.drafts.push(draft);
  }
  return outcome;
}
