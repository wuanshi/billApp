import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { zlib } from '@kit.BasicServicesKit';
import { fileIo } from '@kit.CoreFileKit';
import {
  buildDrafts,
  parseCsv,
  parseHtmlTable,
  parseSharedStrings,
  parseSheetXml,
  parseSpreadsheetMl
} from '../common/TableParser';
import { ParseOutcome } from '../model/BillModels';

const MAX_BYTES: number = 20 * 1024 * 1024;

class SheetFound {
  shared: string = '';
  sheet1: string = '';
  fallback: string = '';
}

export class ImportService {
  static async parse(context: common.UIAbilityContext, uri: string,
    existing: Map<string, boolean>): Promise<ParseOutcome> {
    let binPath = context.cacheDir + '/bill_import.bin';
    copyUri(uri, binPath);
    let bytes = readAll(binPath);
    if (bytes.byteLength === 0) {
      throw new Error('文件是空的');
    }
    if (isOle(bytes)) {
      throw new Error('这是旧版 Excel（.xls）。请在 Excel 或 WPS 中另存为 .xlsx 或 CSV 后再导入');
    }
    if (isZip(bytes)) {
      return ImportService.parseXlsx(context, bytes, existing);
    }
    return buildDrafts(rowsFromText(decodeText(bytes)), existing);
  }

  private static async parseXlsx(context: common.UIAbilityContext, bytes: Uint8Array,
    existing: Map<string, boolean>): Promise<ParseOutcome> {
    let zipPath = context.cacheDir + '/bill_import.zip';
    writeBytes(zipPath, bytes);
    let outDir = context.cacheDir + '/xlsx_' + Date.now().toString();
    fileIo.mkdirSync(outDir);
    try {
      await zlib.decompressFile(zipPath, outDir);
    } catch (err) {
      throw new Error('无法解压这个 Excel 文件。请另存为 .xlsx 或 CSV 后再导入');
    }
    let found = new SheetFound();
    walkFiles(outDir, 0, found);
    let sheetPath = found.sheet1.length > 0 ? found.sheet1 : found.fallback;
    if (sheetPath.length === 0) {
      throw new Error('没有在 Excel 里找到工作表');
    }
    let shared: string[] = [];
    if (found.shared.length > 0) {
      shared = parseSharedStrings(readText(found.shared));
    }
    let rows = parseSheetXml(readText(sheetPath), shared);
    let outcome = buildDrafts(rows, existing);
    let notes: string[] = [];
    notes.push('已读取 Excel 的第一个工作表');
    for (let i = 0; i < outcome.warnings.length; i++) {
      notes.push(outcome.warnings[i]);
    }
    outcome.warnings = notes;
    return outcome;
  }
}

function copyUri(uri: string, dest: string): void {
  let src = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
  try {
    let size = fileIo.statSync(src.fd).size;
    if (size > MAX_BYTES) {
      throw new Error('文件超过 20MB，请拆分后再导入');
    }
    fileIo.copyFileSync(src.fd, dest);
  } finally {
    fileIo.closeSync(src);
  }
}

function readAll(path: string): Uint8Array {
  let file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
  try {
    let size = fileIo.statSync(file.fd).size;
    if (size > MAX_BYTES) {
      throw new Error('文件超过 20MB，请拆分后再导入');
    }
    if (size <= 0) {
      return new Uint8Array(0);
    }
    let target = new Uint8Array(size);
    let chunk = new ArrayBuffer(64 * 1024);
    let offset = 0;
    while (offset < size) {
      let read = fileIo.readSync(file.fd, chunk);
      if (read <= 0) {
        break;
      }
      let piece = new Uint8Array(chunk, 0, read);
      let remain = size - offset;
      if (read > remain) {
        target.set(piece.subarray(0, remain), offset);
        offset = size;
        break;
      }
      target.set(piece, offset);
      offset += read;
    }
    if (offset === size) {
      return target;
    }
    return target.subarray(0, offset);
  } finally {
    fileIo.closeSync(file);
  }
}

function writeBytes(path: string, bytes: Uint8Array): void {
  let file = fileIo.openSync(path, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
  try {
    let data = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
    fileIo.writeSync(file.fd, data);
  } finally {
    fileIo.closeSync(file);
  }
}

function isZip(bytes: Uint8Array): boolean {
  return bytes.byteLength >= 2 && bytes[0] === 0x50 && bytes[1] === 0x4B;
}

function isOle(bytes: Uint8Array): boolean {
  return bytes.byteLength >= 4 && bytes[0] === 0xD0 && bytes[1] === 0xCF && bytes[2] === 0x11 && bytes[3] === 0xE0;
}

function decodeEncoding(encoding: string, bytes: Uint8Array): string {
  let decoder = util.TextDecoder.create(encoding);
  return decoder.decodeToString(bytes);
}

function cjkCount(text: string): number {
  let count = 0;
  for (let i = 0; i < text.length; i++) {
    let code = text.charCodeAt(i);
    if (code >= 0x4E00 && code <= 0x9FFF) {
      count++;
    }
  }
  return count;
}

function decodeText(bytes: Uint8Array): string {
  if (bytes.byteLength >= 3 && bytes[0] === 0xEF && bytes[1] === 0xBB && bytes[2] === 0xBF) {
    return decodeEncoding('utf-8', bytes.subarray(3));
  }
  if (bytes.byteLength >= 2 && bytes[0] === 0xFF && bytes[1] === 0xFE) {
    return decodeEncoding('utf-16le', bytes.subarray(2));
  }
  if (bytes.byteLength >= 2 && bytes[0] === 0xFE && bytes[1] === 0xFF) {
    return decodeEncoding('utf-16be', bytes.subarray(2));
  }
  let utf8 = decodeEncoding('utf-8', bytes);
  let hasHigh = false;
  for (let i = 0; i < bytes.length; i++) {
    if (bytes[i] >= 0x80) {
      hasHigh = true;
      break;
    }
  }
  if (!hasHigh || utf8.indexOf('\uFFFD') < 0) {
    return utf8;
  }
  try {
    let gbk = decodeEncoding('gb18030', bytes);
    if (cjkCount(gbk) >= cjkCount(utf8)) {
      return gbk;
    }
  } catch (err) {
    return utf8;
  }
  return utf8;
}

function readText(path: string): string {
  let text = decodeText(readAll(path));
  if (text.length > 0 && text.charCodeAt(0) === 0xFEFF) {
    return text.substring(1);
  }
  return text;
}

function rowsFromText(text: string): string[][] {
  let source = text;
  if (source.length > 0 && source.charCodeAt(0) === 0xFEFF) {
    source = source.substring(1);
  }
  let sample = source.substring(0, 2400).toLowerCase();
  if (sample.indexOf('<html') >= 0 || sample.indexOf('<table') >= 0) {
    return parseHtmlTable(source);
  }
  if (sample.indexOf('urn:schemas-microsoft-com:office:spreadsheet') >= 0 || sample.indexOf('<workbook') >= 0) {
    return parseSpreadsheetMl(source);
  }
  return parseCsv(source);
}

function walkFiles(dir: string, depth: number, found: SheetFound): void {
  if (depth > 6) {
    return;
  }
  let names: string[] = [];
  try {
    names = fileIo.listFileSync(dir);
  } catch (err) {
    return;
  }
  for (let i = 0; i < names.length; i++) {
    let child = dir + '/' + names[i];
    try {
      let stat = fileIo.statSync(child);
      if (stat.isDirectory()) {
        walkFiles(child, depth + 1, found);
        continue;
      }
    } catch (err) {
      continue;
    }
    if (names[i] === 'sharedStrings.xml') {
      found.shared = child;
    }
    if (names[i].endsWith('.xml') && (dir.endsWith('/worksheets') || dir.endsWith('\\worksheets'))) {
      if (names[i] === 'sheet1.xml') {
        found.sheet1 = child;
      } else if (found.fallback.length === 0) {
        found.fallback = child;
      }
    }
  }
}
