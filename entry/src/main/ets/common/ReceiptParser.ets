import { guessCategory } from './Categories';
import { normalizeDigits, parseAmount, parseDateText, today } from './Format';
import { BillKind } from '../model/BillModels';

export class ParsedReceipt {
  billType: string = BillKind.EXPENSE;
  amountCents: number = 0;
  category: string = '餐饮';
  note: string = '';
  billDate: string = '';
  rawText: string = '';
}

class MoneyHit {
  cents: number = 0;
  decimal: boolean = false;
}

function isDigit(ch: string): boolean {
  return ch >= '0' && ch <= '9';
}

function collectMoney(line: string): MoneyHit[] {
  let found: MoneyHit[] = [];
  let i = 0;
  while (i < line.length) {
    if (!isDigit(line.charAt(i))) {
      i++;
      continue;
    }
    let start = i;
    let j = i;
    let dots = 0;
    while (j < line.length) {
      let ch = line.charAt(j);
      if (isDigit(ch)) {
        j++;
        continue;
      }
      if ((ch === ',' || ch === ' ') && j + 1 < line.length && isDigit(line.charAt(j + 1))) {
        j++;
        continue;
      }
      if (ch === '.' && dots === 0) {
        dots++;
        j++;
        continue;
      }
      break;
    }
    let prev = start > 0 ? line.charAt(start - 1) : '';
    let next = j < line.length ? line.charAt(j) : '';
    let datePiece = prev === '-' || prev === '/' || prev === '.' || prev === '年' ||
      next === '-' || next === '/' || next === '月' || next === '日' || next === ':';
    if (!datePiece) {
      let token = line.substring(start, j);
      let parsed = parseAmount(token);
      let digits = 0;
      let decimal = token.indexOf('.') >= 0;
      for (let k = 0; k < token.length; k++) {
        if (isDigit(token.charAt(k))) {
          digits++;
        }
      }
      if (parsed.ok && parsed.cents > 0 && digits > 0 && digits <= 7) {
        let hit = new MoneyHit();
        hit.cents = parsed.cents;
        hit.decimal = decimal;
        found.push(hit);
      }
    }
    i = j;
  }
  return found;
}

function lastAmount(hits: MoneyHit[], allowInteger: boolean): number {
  for (let i = hits.length - 1; i >= 0; i--) {
    if (hits[i].decimal) {
      return hits[i].cents;
    }
  }
  if (!allowInteger) {
    return 0;
  }
  for (let i = hits.length - 1; i >= 0; i--) {
    let yuan = Math.floor(hits[i].cents / 100);
    if (yuan >= 1900 && yuan <= 2100 && hits[i].cents % 100 === 0) {
      continue;
    }
    return hits[i].cents;
  }
  return 0;
}

function lineScore(line: string): number {
  if (line.indexOf('实付') >= 0 || line.indexOf('实际支付') >= 0 || line.indexOf('实际付款') >= 0) {
    return 4;
  }
  if (line.indexOf('支付金额') >= 0 || line.indexOf('付款金额') >= 0 || line.indexOf('消费金额') >= 0) {
    return 3;
  }
  if (line.indexOf('应付') >= 0 || line.indexOf('合计') >= 0 || line.indexOf('总计') >= 0 || line.indexOf('总金额') >= 0) {
    return 2;
  }
  if (line.indexOf('金额') >= 0 || line.indexOf('支出') >= 0 || line.indexOf('收入') >= 0) {
    return 1;
  }
  return 0;
}

function guessType(text: string): string {
  if (text.indexOf('收款方') >= 0 || text.indexOf('付款') >= 0 || text.indexOf('支付') >= 0 || text.indexOf('实付') >= 0) {
    return BillKind.EXPENSE;
  }
  if (text.indexOf('工资') >= 0 || text.indexOf('薪资') >= 0 || text.indexOf('入账') >= 0 || text.indexOf('退款') >= 0) {
    return BillKind.INCOME;
  }
  return BillKind.EXPENSE;
}

function mostlyNumber(line: string): boolean {
  let digits = 0;
  let letters = 0;
  for (let i = 0; i < line.length; i++) {
    let ch = line.charAt(i);
    if (isDigit(ch)) {
      digits++;
    } else if (ch !== ' ' && ch !== '.' && ch !== ':' && ch !== '-' && ch !== '/') {
      letters++;
    }
  }
  return digits > 0 && letters === 0;
}

function merchantOf(lines: string[]): string {
  let limit = lines.length < 6 ? lines.length : 6;
  for (let i = 0; i < limit; i++) {
    let line = lines[i].trim();
    if (line.length < 2 || line.length > 24) {
      continue;
    }
    if (parseDateText(line).length > 0 || mostlyNumber(line)) {
      continue;
    }
    if (line.indexOf('小票') >= 0 || line.indexOf('欢迎') >= 0 || line.indexOf('谢谢') >= 0 ||
      line.indexOf('发票') >= 0) {
      continue;
    }
    return line;
  }
  return '';
}

export function parseReceipt(raw: string): ParsedReceipt {
  let receipt = new ParsedReceipt();
  let text = normalizeDigits(raw).replace(/\r/g, '');
  receipt.rawText = text.trim();
  let lines = text.split('\n');
  let bestScore = 0;
  let bestAmount = 0;
  let fallback: MoneyHit[] = [];
  for (let i = 0; i < lines.length; i++) {
    let line = lines[i];
    let hits = collectMoney(line);
    for (let h = 0; h < hits.length; h++) {
      fallback.push(hits[h]);
    }
    let score = lineScore(line);
    if (score > bestScore && hits.length > 0) {
      bestScore = score;
      bestAmount = lastAmount(hits, true);
    }
  }
  if (bestAmount <= 0) {
    bestAmount = lastAmount(fallback, false);
  }
  receipt.amountCents = bestAmount;
  let dateText = parseDateText(text);
  receipt.billDate = dateText.length > 0 ? dateText : today();
  receipt.billType = guessType(text);
  let merchant = merchantOf(lines);
  receipt.note = merchant;
  receipt.category = guessCategory(text, receipt.billType);
  if (receipt.billType === BillKind.INCOME && receipt.category === '其他' && merchant.length > 0) {
    receipt.category = '其他';
  }
  if (receipt.category.length === 0) {
    receipt.category = receipt.billType === BillKind.INCOME ? '其他' : '餐饮';
  }
  return receipt;
}
