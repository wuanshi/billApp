export class AmountValue {
  ok: boolean = false;
  cents: number = 0;
}

const WEEKDAYS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

export function pad2(n: number): string {
  if (n < 10) {
    return '0' + n.toString();
  }
  return n.toString();
}

export function formatDate(date: Date): string {
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate());
}

export function today(): string {
  return formatDate(new Date());
}

export function currentMonth(): string {
  let date = new Date();
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1);
}

export function currentYear(): string {
  return new Date().getFullYear().toString();
}

export function shiftYear(year: string, delta: number): string {
  let value = parseInt(year);
  if (isNaN(value)) {
    return currentYear();
  }
  return (value + delta).toString();
}

export function shiftDay(dateText: string, delta: number): string {
  if (dateText.length < 10) {
    return today();
  }
  let year = parseInt(dateText.substring(0, 4));
  let month = parseInt(dateText.substring(5, 7));
  let day = parseInt(dateText.substring(8, 10));
  if (isNaN(year) || isNaN(month) || isNaN(day)) {
    return today();
  }
  return formatDate(new Date(year, month - 1, day + delta));
}

export function dayLabel(dateText: string): string {
  if (dateText.length < 10) {
    return dateText;
  }
  let month = parseInt(dateText.substring(5, 7));
  let day = parseInt(dateText.substring(8, 10));
  if (isNaN(month) || isNaN(day)) {
    return dateText;
  }
  return dateText.substring(0, 4) + '年' + month.toString() + '月' + day.toString() + '日';
}

export function monthEnd(month: string): string {
  return month + '-' + pad2(daysInMonth(month));
}

export function shiftMonth(month: string, delta: number): string {
  let year = parseInt(month.substring(0, 4));
  let mon = parseInt(month.substring(5, 7));
  if (isNaN(year) || isNaN(mon)) {
    return currentMonth();
  }
  let date = new Date(year, mon - 1 + delta, 1);
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1);
}

export function daysInMonth(month: string): number {
  let year = parseInt(month.substring(0, 4));
  let mon = parseInt(month.substring(5, 7));
  if (isNaN(year) || isNaN(mon)) {
    return 30;
  }
  return new Date(year, mon, 0).getDate();
}

export function monthLabel(month: string): string {
  if (month.length < 7) {
    return month;
  }
  let mon = parseInt(month.substring(5, 7));
  if (isNaN(mon)) {
    return month;
  }
  return month.substring(0, 4) + '年' + mon.toString() + '月';
}

export function formatDayLabel(dateText: string): string {
  if (dateText.length < 10) {
    return dateText;
  }
  let year = parseInt(dateText.substring(0, 4));
  let mon = parseInt(dateText.substring(5, 7));
  let day = parseInt(dateText.substring(8, 10));
  if (isNaN(year) || isNaN(mon) || isNaN(day)) {
    return dateText;
  }
  let date = new Date(year, mon - 1, day);
  return mon.toString() + '月' + day.toString() + '日 ' + WEEKDAYS[date.getDay()];
}

export function normalizeDigits(raw: string): string {
  let out = '';
  for (let i = 0; i < raw.length; i++) {
    let code = raw.charCodeAt(i);
    if (code >= 0xFF10 && code <= 0xFF19) {
      out += String.fromCharCode(code - 0xFF10 + 0x30);
    } else if (code === 0xFF0E || code === 0x3002) {
      out += '.';
    } else if (code === 0xFF0C) {
      out += ',';
    } else if (code === 0xFF0D || code === 0x2212) {
      out += '-';
    } else if (code === 0xFFE5) {
      out += '¥';
    } else {
      out += raw.charAt(i);
    }
  }
  return out;
}

export function formatYuan(cents: number): string {
  let value = Math.abs(cents);
  let yuan = Math.floor(value / 100).toString();
  let frac = value % 100;
  let grouped = '';
  let count = 0;
  for (let i = yuan.length - 1; i >= 0; i--) {
    if (count > 0 && count % 3 === 0) {
      grouped = ',' + grouped;
    }
    grouped = yuan.charAt(i) + grouped;
    count++;
  }
  let fracText = frac < 10 ? '0' + frac.toString() : frac.toString();
  return grouped + '.' + fracText;
}

export function formatSignedYuan(cents: number): string {
  if (cents < 0) {
    return '-¥' + formatYuan(cents);
  }
  return '¥' + formatYuan(cents);
}

export function centsToInput(cents: number): string {
  if (cents <= 0) {
    return '';
  }
  let yuan = Math.floor(cents / 100);
  let frac = cents % 100;
  if (frac === 0) {
    return yuan.toString();
  }
  if (frac % 10 === 0) {
    return yuan.toString() + '.' + Math.floor(frac / 10).toString();
  }
  let fracText = frac < 10 ? '0' + frac.toString() : frac.toString();
  return yuan.toString() + '.' + fracText;
}

export function parseAmount(raw: string): AmountValue {
  let value = new AmountValue();
  let text = normalizeDigits(raw).trim();
  if (text.length === 0) {
    return value;
  }
  let negative = false;
  if (text.charAt(0) === '(' && text.charAt(text.length - 1) === ')') {
    negative = true;
    text = text.substring(1, text.length - 1);
  }
  if (text.indexOf('e') >= 0 || text.indexOf('E') >= 0) {
    let scientific = Number(text.replace(/,/g, ''));
    if (!isNaN(scientific)) {
      text = scientific.toFixed(4);
    }
  }
  let body = '';
  let dots = 0;
  for (let i = 0; i < text.length; i++) {
    let ch = text.charAt(i);
    if (ch === '-') {
      negative = true;
      continue;
    }
    if (ch >= '0' && ch <= '9') {
      body += ch;
      continue;
    }
    if (ch === '.' && dots === 0) {
      body += '.';
      dots++;
    }
  }
  if (body.length === 0 || body === '.') {
    return value;
  }
  let parts = body.split('.');
  let yuanPart = parts[0];
  if (yuanPart.length === 0) {
    yuanPart = '0';
  }
  if (yuanPart.length > 9) {
    return value;
  }
  let yuan = parseInt(yuanPart);
  if (isNaN(yuan)) {
    return value;
  }
  let frac = 0;
  if (parts.length > 1) {
    let fraction = parts[1];
    if (fraction.length === 1) {
      frac = parseInt(fraction) * 10;
    } else if (fraction.length >= 2) {
      frac = parseInt(fraction.substring(0, 2));
      if (fraction.length >= 3) {
        let third = parseInt(fraction.charAt(2));
        if (!isNaN(third) && third >= 5) {
          frac += 1;
        }
      }
    }
    if (isNaN(frac)) {
      frac = 0;
    }
    if (frac >= 100) {
      yuan += 1;
      frac -= 100;
    }
  }
  value.ok = true;
  value.cents = negative ? -(yuan * 100 + frac) : yuan * 100 + frac;
  return value;
}

function ymd(yearText: string, monthText: string, dayText: string): string {
  let year = parseInt(yearText);
  let month = parseInt(monthText);
  let day = parseInt(dayText);
  if (isNaN(year) || isNaN(month) || isNaN(day)) {
    return '';
  }
  if (year < 1990 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31) {
    return '';
  }
  return year.toString() + '-' + pad2(month) + '-' + pad2(day);
}

export function parseDateText(raw: string): string {
  let text = normalizeDigits(raw).trim();
  if (text.length === 0) {
    return '';
  }
  let matched = text.match(/(\d{4})\s*[年\/\-.]\s*(\d{1,2})\s*[月\/\-.]\s*(\d{1,2})/);
  if (matched !== null && matched.length >= 4) {
    let year = matched[1];
    let month = matched[2];
    let day = matched[3];
    if (year !== undefined && month !== undefined && day !== undefined) {
      return ymd(year, month, day);
    }
  }
  let compact = text.match(/(?:^|\D)(\d{4})(\d{2})(\d{2})(?:\D|$)/);
  if (compact !== null && compact.length >= 4) {
    let year = compact[1];
    let month = compact[2];
    let day = compact[3];
    if (year !== undefined && month !== undefined && day !== undefined) {
      return ymd(year, month, day);
    }
  }
  return '';
}

export function excelSerialToDate(serial: number): string {
  let days = Math.floor(serial);
  if (days <= 0) {
    return '';
  }
  // Excel 把 1900-02-29 当成真实日期，序号 60 之后要比实际天数多 1。
  if (days >= 60) {
    days -= 1;
  }
  let millis = Date.UTC(1900, 0, 1) + (days - 1) * 86400000;
  let date = new Date(millis);
  return date.getUTCFullYear().toString() + '-' + pad2(date.getUTCMonth() + 1) + '-' + pad2(date.getUTCDate());
}

export function coerceDate(raw: string): string {
  let text = normalizeDigits(raw).trim();
  let parsed = parseDateText(text);
  if (parsed.length > 0) {
    return parsed;
  }
  if (text.length === 0) {
    return '';
  }
  let numeric = Number(text);
  if (!isNaN(numeric) && numeric >= 20000 && numeric <= 80000) {
    return excelSerialToDate(numeric);
  }
  return '';
}

export function joinWarnings(list: string[]): string {
  let count = list.length < 3 ? list.length : 3;
  let out = '';
  for (let i = 0; i < count; i++) {
    if (i > 0) {
      out += '\n';
    }
    out += list[i];
  }
  return out;
}
