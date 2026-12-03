export class BillKind {
  static readonly EXPENSE: string = 'expense';
  static readonly INCOME: string = 'income';
}

export class BillSource {
  static readonly MANUAL: string = 'manual';
  static readonly OCR: string = 'ocr';
  static readonly IMPORT: string = 'import';
}

export class BillRecord {
  id: number = 0;
  billType: string = BillKind.EXPENSE;
  amountCents: number = 0;
  category: string = '';
  note: string = '';
  billDate: string = '';
  source: string = BillSource.MANUAL;
  createdAt: number = 0;
}

export class BillDraft {
  billType: string = BillKind.EXPENSE;
  amountCents: number = 0;
  category: string = '';
  note: string = '';
  billDate: string = '';
  source: string = BillSource.IMPORT;
}

export class EditRouteParam {
  billId: number = 0;
  billType: string = BillKind.EXPENSE;
  amountCents: number = 0;
  category: string = '餐饮';
  note: string = '';
  billDate: string = '';
  source: string = BillSource.MANUAL;
}

export class ParseOutcome {
  drafts: BillDraft[] = [];
  skipped: number = 0;
  duplicates: number = 0;
  warnings: string[] = [];
}

export class CategoryStat {
  name: string = '';
  cents: number = 0;
  color: string = '#8A8178';
  ratio: number = 0;
}

export class TrendBar {
  key: string = '';
  label: string = '';
  cents: number = 0;
}

export class BillRowModel {
  kind: string = 'bill';
  key: string = '';
  dateLabel: string = '';
  dayTotal: string = '';
  billId: number = 0;
  category: string = '';
  note: string = '';
  amountText: string = '';
  amountColor: string = '#1E1A16';
  billType: string = 'expense';
  sourceLabel: string = '';
  dotColor: string = '#8A8178';
}

export class RouteBox {
  static edit: EditRouteParam = new EditRouteParam();
  static importUri: string = '';
  static importName: string = '';
}

export class NavHub {
  private static stack: NavPathStack | undefined = undefined;

  static get(): NavPathStack {
    if (NavHub.stack === undefined) {
      NavHub.stack = new NavPathStack();
    }
    return NavHub.stack;
  }
}

export class BillBus {
  static focusMonth: string = '';
  private static listeners: Array<() => void> = [];

  static subscribe(listener: () => void): void {
    BillBus.listeners.push(listener);
  }

  static unsubscribe(listener: () => void): void {
    let index = BillBus.listeners.indexOf(listener);
    if (index >= 0) {
      BillBus.listeners.splice(index, 1);
    }
  }

  static notify(): void {
    let copy: Array<() => void> = [];
    for (let i = 0; i < BillBus.listeners.length; i++) {
      copy.push(BillBus.listeners[i]);
    }
    for (let i = 0; i < copy.length; i++) {
      copy[i]();
    }
  }
}

export function billKey(billType: string, billDate: string, amountCents: number, category: string, note: string): string {
  return billType + '|' + billDate + '|' + amountCents.toString() + '|' + category + '|' + note.trim();
}
