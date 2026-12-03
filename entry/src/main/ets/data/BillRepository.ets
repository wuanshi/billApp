import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BillDraft, BillKind, BillRecord, BillSource } from '../model/BillModels';

const CREATE_SQL: string = 'CREATE TABLE IF NOT EXISTS bills (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'bill_type TEXT NOT NULL, ' +
  'amount_cents INTEGER NOT NULL, ' +
  'category TEXT NOT NULL, ' +
  'note TEXT NOT NULL, ' +
  'bill_date TEXT NOT NULL, ' +
  'source TEXT NOT NULL, ' +
  'created_at INTEGER NOT NULL)';

const INDEX_SQL: string = 'CREATE INDEX IF NOT EXISTS idx_bills_date ON bills(bill_date)';

export class BillRepository {
  private static rdb: relationalStore.RdbStore | undefined = undefined;

  static async init(context: common.Context): Promise<void> {
    if (BillRepository.rdb !== undefined) {
      return;
    }
    let config: relationalStore.StoreConfig = {
      name: 'bills.db',
      securityLevel: relationalStore.SecurityLevel.S2
    };
    BillRepository.rdb = await relationalStore.getRdbStore(context, config);
    await BillRepository.rdb.executeSql(CREATE_SQL);
    await BillRepository.rdb.executeSql(INDEX_SQL);
  }

  static async listByMonth(month: string): Promise<BillRecord[]> {
    if (!/^\d{4}-\d{2}$/.test(month)) {
      return [];
    }
    return BillRepository.listBetween(month + '-01', month + '-31');
  }

  static async listBetween(start: string, end: string): Promise<BillRecord[]> {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(start) || !/^\d{4}-\d{2}-\d{2}$/.test(end)) {
      return [];
    }
    let from = start <= end ? start : end;
    let to = start <= end ? end : start;
    let store = BillRepository.store();
    let predicates = new relationalStore.RdbPredicates('bills');
    predicates.greaterThanOrEqualTo('bill_date', from);
    predicates.lessThanOrEqualTo('bill_date', to);
    predicates.orderByDesc('bill_date');
    predicates.orderByDesc('id');
    return BillRepository.query(store, predicates);
  }

  static async listAll(): Promise<BillRecord[]> {
    let store = BillRepository.store();
    let predicates = new relationalStore.RdbPredicates('bills');
    predicates.orderByDesc('id');
    return BillRepository.query(store, predicates);
  }

  static async save(record: BillRecord): Promise<void> {
    let store = BillRepository.store();
    if (record.id > 0) {
      let predicates = new relationalStore.RdbPredicates('bills');
      predicates.equalTo('id', record.id);
      await store.update(BillRepository.bucket(record, false), predicates);
      return;
    }
    record.createdAt = Date.now();
    if (record.source.length === 0) {
      record.source = BillSource.MANUAL;
    }
    await store.insert('bills', BillRepository.bucket(record, true));
  }

  static async insertDrafts(drafts: BillDraft[]): Promise<number> {
    if (drafts.length === 0) {
      return 0;
    }
    let store = BillRepository.store();
    store.beginTransaction();
    try {
      let now = Date.now();
      for (let i = 0; i < drafts.length; i++) {
        let draft = drafts[i];
        let record = new BillRecord();
        record.billType = draft.billType === BillKind.INCOME ? BillKind.INCOME : BillKind.EXPENSE;
        record.amountCents = draft.amountCents;
        record.category = draft.category;
        record.note = draft.note;
        record.billDate = draft.billDate;
        record.source = draft.source.length > 0 ? draft.source : BillSource.IMPORT;
        record.createdAt = now + i;
        await store.insert('bills', BillRepository.bucket(record, true));
      }
      store.commit();
      return drafts.length;
    } catch (err) {
      try {
        store.rollBack();
      } catch (rollbackErr) {
        let message = rollbackErr instanceof Error ? rollbackErr.message : 'rollback failed';
        hilog.error(0xB11, 'BillApp', 'rollback %{public}s', message);
      }
      if (err instanceof Error) {
        throw err;
      }
      throw new Error('写入账本失败');
    }
  }

  static async remove(id: number): Promise<void> {
    let store = BillRepository.store();
    let predicates = new relationalStore.RdbPredicates('bills');
    predicates.equalTo('id', id);
    await store.delete(predicates);
  }

  private static store(): relationalStore.RdbStore {
    if (BillRepository.rdb === undefined) {
      throw new Error('账本还没准备好，请稍后重试');
    }
    return BillRepository.rdb;
  }

  private static bucket(record: BillRecord, withCreated: boolean): relationalStore.ValuesBucket {
    if (withCreated) {
      let created: relationalStore.ValuesBucket = {
        bill_type: record.billType,
        amount_cents: record.amountCents,
        category: record.category,
        note: record.note,
        bill_date: record.billDate,
        source: record.source,
        created_at: record.createdAt
      };
      return created;
    }
    let bucket: relationalStore.ValuesBucket = {
      bill_type: record.billType,
      amount_cents: record.amountCents,
      category: record.category,
      note: record.note,
      bill_date: record.billDate,
      source: record.source
    };
    return bucket;
  }

  private static async query(store: relationalStore.RdbStore,
    predicates: relationalStore.RdbPredicates): Promise<BillRecord[]> {
    let result = await store.query(predicates);
    try {
      return BillRepository.readRows(result);
    } finally {
      result.close();
    }
  }

  private static readRows(result: relationalStore.ResultSet): BillRecord[] {
    let list: BillRecord[] = [];
    let idIndex = result.getColumnIndex('id');
    let typeIndex = result.getColumnIndex('bill_type');
    let amountIndex = result.getColumnIndex('amount_cents');
    let categoryIndex = result.getColumnIndex('category');
    let noteIndex = result.getColumnIndex('note');
    let dateIndex = result.getColumnIndex('bill_date');
    let sourceIndex = result.getColumnIndex('source');
    let createdIndex = result.getColumnIndex('created_at');
    while (result.goToNextRow()) {
      let record = new BillRecord();
      record.id = result.getLong(idIndex);
      record.billType = result.getString(typeIndex);
      record.amountCents = result.getLong(amountIndex);
      record.category = result.getString(categoryIndex);
      record.note = result.getString(noteIndex);
      record.billDate = result.getString(dateIndex);
      record.source = result.getString(sourceIndex);
      record.createdAt = result.getLong(createdIndex);
      list.push(record);
    }
    return list;
  }
}
