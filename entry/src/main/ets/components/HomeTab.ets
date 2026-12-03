import { categoriesOf, expenseColor, incomeColor } from '../common/Categories';
import { formatDayLabel, formatYuan, today } from '../common/Format';
import { errorMessage, isCancel, showToast } from '../common/UiKit';
import { BillRepository } from '../data/BillRepository';
import {
  BillBus,
  BillKind,
  BillRecord,
  BillRowModel,
  BillSource,
  EditRouteParam,
  NavHub,
  RouteBox
} from '../model/BillModels';
import { abilityContext, fileNameOf, pickDocument } from '../service/PickerService';

class BillRowSource implements IDataSource {
  private data: BillRowModel[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.data.length;
  }

  getData(index: number): BillRowModel {
    return this.data[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    this.listeners.push(listener);
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    let index = this.listeners.indexOf(listener);
    if (index >= 0) {
      this.listeners.splice(index, 1);
    }
  }

  setRows(rows: BillRowModel[]): void {
    this.data = rows;
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }
}

@Component
export struct HomeTab {
  @Prop @Watch('onQuery') startDate: string = '';
  @Prop @Watch('onQuery') endDate: string = '';
  @Prop @Watch('onQuery') scope: string = 'month';
  @Prop @Watch('onQuery') billType: string = 'all';
  @Prop @Watch('onQuery') category: string = '';
  @Prop periodLabel: string = '';
  @State allBills: BillRecord[] = [];
  @State ready: boolean = false;
  @State shown: number = 0;
  @State loadError: string = '';
  @State picking: boolean = false;
  private source: BillRowSource = new BillRowSource();
  private onBus: () => void = (): void => {};
  private listening: boolean = false;

  aboutToAppear(): void {
    if (!this.listening) {
      this.onBus = (): void => {
        this.reload();
      };
      BillBus.subscribe(this.onBus);
      this.listening = true;
    }
    this.reload();
  }

  aboutToDisappear(): void {
    if (this.listening) {
      BillBus.unsubscribe(this.onBus);
      this.listening = false;
    }
  }

  onQuery(): void {
    this.reload();
  }

  build() {
    Column() {
      this.summaryCard()
      this.actionRow()
      if (!this.ready) {
        Column() {
          LoadingProgress()
            .width(28)
            .height(28)
            .color($r('app.color.ink'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.loadError.length > 0) {
        Column() {
          Text(this.loadError)
            .fontSize(14)
            .fontColor($r('app.color.expense'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.allBills.length === 0) {
        Column() {
          this.emptyText('这段时间还没有账单', '换一个日期，或记一笔、识别小票、导入表格')
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.shown === 0) {
        Column() {
          this.emptyText('这个筛选下没有账单', '换一个收支类型看看')
        }
        .width('100%')
        .layoutWeight(1)
      } else {
        List() {
          LazyForEach(this.source, (row: BillRowModel) => {
            if (row.kind === 'day') {
              ListItem() {
                this.dayHeader(row)
              }
            } else {
              ListItem() {
                this.billItem(row)
              }
              .id(this.swipeNodeId(row.billId))
              .swipeAction({
                start: {
                  builder: (): void => {
                    this.swipeStart(row.billId);
                  }
                },
                end: {
                  builder: (): void => {
                    this.swipeEnd(row.billId);
                  },
                  actionAreaDistance: 56,
                  onAction: (): void => {
                    this.confirmDelete(row.billId);
                  }
                }
              })
            }
          }, (row: BillRowModel) => row.key)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .backgroundColor($r('app.color.card'))
        .borderRadius({ topLeft: 22, topRight: 22 })
        .clip(true)
        .contentEndOffset(16)
      }
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  summaryCard() {
    Row() {
      if (this.billType !== BillKind.INCOME) {
        this.totalItem('支出', '¥' + formatYuan(this.sumOf(BillKind.EXPENSE)), expenseColor())
      }
      if (this.billType !== BillKind.INCOME && this.billType !== BillKind.EXPENSE) {
        this.hairline()
      }
      if (this.billType !== BillKind.EXPENSE) {
        this.totalItem('收入', '¥' + formatYuan(this.sumOf(BillKind.INCOME)), incomeColor())
      }
      if (this.billType === 'all') {
        this.hairline()
        this.totalItem('结余', this.balanceText(), '#1E1A16')
      }
    }
    .width('100%')
    .height(46)
    .margin({ left: 16, right: 16 })
    .backgroundColor($r('app.color.card'))
    .borderRadius(16)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  hairline() {
    Column()
      .width(1)
      .height(16)
      .backgroundColor($r('app.color.line'))
  }

  @Builder
  totalItem(label: string, amount: string, color: string) {
    Column() {
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.muted'))
      Text(amount)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(color)
        .maxLines(1)
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  actionRow() {
    Row() {
      this.actionCell('记一笔', false, (): void => {
        this.addBill();
      })
      this.actionCell('识别小票', true, (): void => {
        NavHub.get().pushPathByName('ocr', new EditRouteParam());
      })
      this.actionCell('导入', false, (): void => {
        this.chooseFile();
      })
    }
    .width('100%')
    .height(36)
    .margin({ left: 16, right: 16, top: 10, bottom: 12 })
    .borderRadius(12)
    .clip(true)
    .backgroundColor($r('app.color.card'))
  }

  @Builder
  actionCell(label: string, primary: boolean, action: () => void) {
    Column() {
      Text(label)
        .fontSize(13)
        .fontWeight(primary ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(primary ? '#FFFBF5' : $r('app.color.ink'))
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(primary ? '#1E1A16' : Color.Transparent)
    .onClick(() => {
      action();
    })
  }

  @Builder
  emptyText(title: string, detail: string) {
    Column() {
      Text(title)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
      Text(detail)
        .fontSize(13)
        .fontColor($r('app.color.muted'))
        .textAlign(TextAlign.Center)
        .margin({ top: 8 })
    }
    .width('100%')
    .padding({ left: 32, right: 32, top: 36 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  dayHeader(row: BillRowModel) {
    Row() {
      Text(row.dateLabel)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
      Blank()
      Text(row.dayTotal)
        .fontSize(11)
        .fontColor($r('app.color.muted'))
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 6 })
    .backgroundColor('#F7F2EA')
  }

  private billTitle(row: BillRowModel): string {
    if (row.note.length > 0) {
      return row.note;
    }
    if (row.category.length > 0) {
      return row.category;
    }
    return '其他';
  }

  @Builder
  billItem(row: BillRowModel) {
    Row() {
      Column() {
        Text(this.billTitle(row))
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (row.sourceLabel.length > 0) {
          Text(row.sourceLabel)
            .fontSize(11)
            .fontColor($r('app.color.muted'))
            .margin({ top: 4 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text(row.amountText)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor(row.amountColor)
        .margin({ left: 12 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .backgroundColor($r('app.color.card'))
    .border({ width: { bottom: 1 }, color: '#F0E8DC' })
    .onClick(() => {
      this.openBill(row.billId);
    })
  }

  @Builder
  swipeStart(id: number) {
    Row() {
      this.swipeButton('复制', '#2F6F62', (): void => {
        this.copyBill(id);
      })
      this.swipeButton(this.flipLabel(id), '#C47A2C', (): void => {
        this.flipBill(id);
      })
    }
    .height('100%')
  }

  @Builder
  swipeEnd(id: number) {
    Row() {
      this.swipeButton('编辑', '#1E1A16', (): void => {
        this.openBill(id);
      })
      this.swipeButton('删除', '#D4533A', (): void => {
        this.confirmDelete(id);
      })
    }
    .height('100%')
  }

  @Builder
  swipeButton(label: string, color: string, action: () => void) {
    Column() {
      Text(label)
        .fontSize(14)
        .fontColor('#FFFBF5')
    }
    .width(76)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(color)
    .onClick(() => {
      action();
    })
  }

  private async reload(): Promise<void> {
    try {
      this.allBills = await BillRepository.listBetween(this.startDate, this.endDate);
      this.loadError = '';
      this.applyRows();
    } catch (err) {
      this.loadError = errorMessage(err, '账本读取失败');
      this.allBills = [];
      this.applyRows();
    } finally {
      this.ready = true;
    }
  }

  private applyRows(): void {
    let bills = this.visibleBills();
    let rows: BillRowModel[] = [];
    let lastDate = '';
    for (let i = 0; i < bills.length; i++) {
      let bill = bills[i];
      if (bill.billDate !== lastDate) {
        lastDate = bill.billDate;
        let header = new BillRowModel();
        header.kind = 'day';
        header.key = 'd-' + bill.billDate + '-' + this.billType + '-' + this.category;
        header.dateLabel = formatDayLabel(bill.billDate);
        header.dayTotal = this.dayTotal(bills, bill.billDate);
        rows.push(header);
      }
      let row = new BillRowModel();
      row.kind = 'bill';
      row.key = 'b-' + bill.id.toString();
      row.billId = bill.id;
      row.note = bill.note;
      row.category = bill.category;
      if (bill.billType === BillKind.INCOME) {
        row.amountText = '+' + formatYuan(bill.amountCents);
        row.amountColor = incomeColor();
      } else {
        row.amountText = '-' + formatYuan(bill.amountCents);
        row.amountColor = expenseColor();
      }
      row.billType = bill.billType;
      if (bill.source === BillSource.OCR) {
        row.sourceLabel = '识别';
      } else if (bill.source === BillSource.IMPORT) {
        row.sourceLabel = '导入';
      }
      rows.push(row);
    }
    this.shown = bills.length;
    this.source.setRows(rows);
  }

  private visibleBills(): BillRecord[] {
    let list: BillRecord[] = [];
    for (let i = 0; i < this.allBills.length; i++) {
      if (this.matches(this.allBills[i])) {
        list.push(this.allBills[i]);
      }
    }
    return list;
  }

  private matches(bill: BillRecord): boolean {
    if (this.billType !== 'all' && bill.billType !== this.billType) {
      return false;
    }
    if (this.category.length > 0 && bill.category !== this.category) {
      return false;
    }
    return true;
  }

  private dayTotal(bills: BillRecord[], date: string): string {
    let expense = 0;
    let income = 0;
    for (let i = 0; i < bills.length; i++) {
      if (bills[i].billDate !== date) {
        continue;
      }
      if (bills[i].billType === BillKind.INCOME) {
        income += bills[i].amountCents;
      } else {
        expense += bills[i].amountCents;
      }
    }
    let text = '';
    if (expense > 0) {
      text = '支出 ' + formatYuan(expense);
    }
    if (income > 0) {
      text = text.length > 0 ? text + ' · 收入 ' + formatYuan(income) : '收入 ' + formatYuan(income);
    }
    return text;
  }

  private sumOf(kind: string): number {
    let bills = this.visibleBills();
    let total = 0;
    for (let i = 0; i < bills.length; i++) {
      if (bills[i].billType === kind) {
        total += bills[i].amountCents;
      }
    }
    return total;
  }

  private balanceText(): string {
    let cents = this.sumOf(BillKind.INCOME) - this.sumOf(BillKind.EXPENSE);
    if (cents < 0) {
      return '-¥' + formatYuan(cents);
    }
    return '¥' + formatYuan(cents);
  }

  private defaultDate(): string {
    let now = today();
    if (this.scope === 'day' && this.startDate.length >= 10) {
      return this.startDate;
    }
    if (this.scope === 'range' && this.endDate.length >= 10) {
      return this.endDate;
    }
    if (this.startDate.length >= 7) {
      let month = this.startDate.substring(0, 7);
      if (now.indexOf(month) === 0) {
        return now;
      }
      if (this.scope === 'year') {
        return now.indexOf(this.startDate.substring(0, 4)) === 0 ? now : this.startDate.substring(0, 4) + '-01-01';
      }
      return month + '-01';
    }
    return now;
  }

  private chosenType(): string {
    if (this.billType === BillKind.INCOME || this.billType === BillKind.EXPENSE) {
      return this.billType;
    }
    if (this.category.length > 0 && this.category !== '其他') {
      let income = categoriesOf(BillKind.INCOME);
      for (let i = 0; i < income.length; i++) {
        if (income[i].name === this.category) {
          return BillKind.INCOME;
        }
      }
    }
    return BillKind.EXPENSE;
  }

  private addBill(): void {
    let param = new EditRouteParam();
    param.billDate = this.defaultDate();
    param.billType = this.chosenType();
    if (this.category.length > 0) {
      param.category = this.category;
    } else {
      param.category = param.billType === BillKind.INCOME ? '工资' : '餐饮';
    }
    param.source = BillSource.MANUAL;
    RouteBox.edit = param;
    NavHub.get().pushPathByName('edit', param);
  }

  private findBill(id: number): BillRecord | undefined {
    for (let i = 0; i < this.allBills.length; i++) {
      if (this.allBills[i].id === id) {
        return this.allBills[i];
      }
    }
    return undefined;
  }

  private flipLabel(id: number): string {
    let bill = this.findBill(id);
    if (bill !== undefined && bill.billType === BillKind.INCOME) {
      return '改支出';
    }
    return '改收入';
  }

  private async copyBill(id: number): Promise<void> {
    let bill = this.findBill(id);
    if (bill === undefined) {
      return;
    }
    try {
      let record = new BillRecord();
      record.billType = bill.billType;
      record.amountCents = bill.amountCents;
      record.category = bill.category;
      record.note = bill.note;
      record.billDate = bill.billDate;
      record.source = BillSource.MANUAL;
      await BillRepository.save(record);
      BillBus.notify();
      showToast(this.getUIContext(), '已复制一笔');
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '复制失败'));
    }
  }

  private async flipBill(id: number): Promise<void> {
    let bill = this.findBill(id);
    if (bill === undefined) {
      return;
    }
    try {
      let record = new BillRecord();
      record.id = bill.id;
      record.billType = bill.billType === BillKind.INCOME ? BillKind.EXPENSE : BillKind.INCOME;
      record.amountCents = bill.amountCents;
      record.category = bill.category;
      record.note = bill.note;
      record.billDate = bill.billDate;
      record.source = bill.source;
      await BillRepository.save(record);
      BillBus.focusMonth = bill.billDate.substring(0, 7);
      BillBus.notify();
      showToast(this.getUIContext(), record.billType === BillKind.INCOME ? '已改为收入' : '已改为支出');
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '修改失败'));
    }
  }

  private openBill(id: number): void {
    for (let i = 0; i < this.allBills.length; i++) {
      let bill = this.allBills[i];
      if (bill.id !== id) {
        continue;
      }
      let param = new EditRouteParam();
      param.billId = bill.id;
      param.billType = bill.billType;
      param.amountCents = bill.amountCents;
      param.category = bill.category;
      param.note = bill.note;
      param.billDate = bill.billDate;
      param.source = bill.source;
      RouteBox.edit = param;
      NavHub.get().pushPathByName('edit', param);
      return;
    }
  }

  private swipeNodeId(id: number): string {
    return 'bill-swipe-' + id.toString();
  }

  private closeSwipe(id: number): void {
    let node = this.getUIContext().getFrameNodeById(this.swipeNodeId(id));
    if (node === null) {
      return;
    }
    ListItemSwipeActionManager.collapse(node);
  }

  private confirmDelete(id: number): void {
    this.getUIContext().showAlertDialog({
      title: '删除这笔账单？',
      message: '删除后不能恢复',
      primaryButton: {
        value: '删除',
        fontColor: '#D4533A',
        action: (): void => {
          this.removeBill(id);
        }
      },
      secondaryButton: {
        value: '取消',
        fontColor: '#8A8178',
        action: (): void => {
          setTimeout((): void => {
            this.closeSwipe(id);
          }, 50);
        }
      }
    });
  }

  private async removeBill(id: number): Promise<void> {
    try {
      await BillRepository.remove(id);
      BillBus.notify();
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '删除失败'));
    }
  }

  private async chooseFile(): Promise<void> {
    if (this.picking) {
      return;
    }
    this.picking = true;
    try {
      let uri = await pickDocument(abilityContext(this.getUIContext()));
      if (uri.length === 0) {
        return;
      }
      RouteBox.importUri = uri;
      RouteBox.importName = fileNameOf(uri);
      NavHub.get().pushPathByName('import', new EditRouteParam());
    } catch (err) {
      if (!isCancel(err)) {
        showToast(this.getUIContext(), '没有打开文件');
      }
    } finally {
      this.picking = false;
    }
  }
}
