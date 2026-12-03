import { colorOf, expenseColor, incomeColor } from '../common/Categories';
import { formatSignedYuan, formatYuan, pad2, shiftDay } from '../common/Format';
import { errorMessage } from '../common/UiKit';
import { BillRepository } from '../data/BillRepository';
import { BillBus, BillKind, BillRecord, CategoryStat, TrendBar } from '../model/BillModels';

@Component
export struct StatsTab {
  @Prop @Watch('onQuery') startDate: string = '';
  @Prop @Watch('onQuery') endDate: string = '';
  @Prop @Watch('onQuery') scope: string = 'month';
  @Prop @Watch('onQuery') billType: string = 'all';
  @Prop @Watch('onQuery') category: string = '';
  @Prop periodLabel: string = '';
  onPickCategory: (name: string) => void = (name: string): void => {
    if (name.length < 0) {
      return;
    }
  };
  @State bills: BillRecord[] = [];
  @State expenseCents: number = 0;
  @State incomeCents: number = 0;
  @State cats: CategoryStat[] = [];
  @State incomeCats: CategoryStat[] = [];
  @State bars: TrendBar[] = [];
  @State maxBar: number = 1;
  @State loadError: string = '';
  private lineContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private pieContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private lineReady: boolean = false;
  private pieReady: boolean = false;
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
    Scroll() {
      Column() {
        Column() {
          Text(this.headline())
            .fontSize(13)
            .fontColor($r('app.color.muted'))
          if (this.periodLabel.length > 0) {
            Text(this.periodLabel)
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .margin({ top: 2 })
          }
          Text(this.headlineAmount())
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.ink'))
            .margin({ top: 6 })
          Row() {
            Text('支出')
              .fontSize(12)
              .fontColor($r('app.color.muted'))
            Text('¥' + formatYuan(this.expenseCents))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(expenseColor())
              .margin({ left: 4 })
            Text('收入')
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .margin({ left: 16 })
            Text('¥' + formatYuan(this.incomeCents))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(incomeColor())
              .margin({ left: 4 })
          }
          .width('100%')
          .margin({ top: 10 })
        }
        .width('100%')
        .padding(18)
        .backgroundColor($r('app.color.card'))
        .borderRadius(20)
        .alignItems(HorizontalAlign.Start)

        if (this.loadError.length > 0) {
          Text(this.loadError)
            .fontSize(14)
            .fontColor($r('app.color.expense'))
            .margin({ top: 16 })
        } else if (this.filteredCount() === 0) {
          Text('这段时间没有可统计的账单')
            .fontSize(14)
            .fontColor($r('app.color.muted'))
            .margin({ top: 20 })
        } else {
          if (this.category.length > 0) {
            Text('点按分类可以取消筛选')
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .margin({ top: 16 })
          } else if (this.cats.length > 0 && this.billType !== BillKind.INCOME) {
            Text(this.cats[0].name + ' 占支出 ' + Math.round(this.cats[0].ratio * 100).toString() + '%')
              .fontSize(14)
              .fontColor($r('app.color.ink'))
              .margin({ top: 18 })
          }
          if (this.bars.length > 1) {
            Column() {
              Text(this.trendTitle())
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink'))
                .width('100%')
                .margin({ left: 8, bottom: 2 })
              Canvas(this.lineContext)
                .width('100%')
                .height(168)
                .onReady(() => {
                  this.lineReady = true;
                  this.drawLine();
                })
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 12, bottom: 4 })
            .margin({ top: 12 })
            .backgroundColor($r('app.color.card'))
            .borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          } else if (this.scope === 'day') {
            Text('按月查看时，折线按周汇总支出')
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .margin({ top: 12 })
          }
          if (this.billType !== BillKind.INCOME && this.cats.length > 0) {
            Column() {
              Text('支出分类占比')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.ink'))
                .width('100%')
                .margin({ left: 8 })
              Canvas(this.pieContext)
                .width('100%')
                .height(196)
                .onReady(() => {
                  this.pieReady = true;
                  this.drawPie();
                })
              ForEach(this.cats, (item: CategoryStat) => {
                this.categoryRow(item)
              }, (item: CategoryStat) => 'e-' + item.name)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 12, bottom: 8 })
            .margin({ top: 12 })
            .backgroundColor($r('app.color.card'))
            .borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          }
          if (this.billType !== BillKind.EXPENSE && this.incomeCats.length > 0) {
            Text('收入分类')
              .fontSize(13)
              .fontColor($r('app.color.muted'))
              .margin({ top: 16, bottom: 8 })
            ForEach(this.incomeCats, (item: CategoryStat) => {
              this.categoryRow(item)
            }, (item: CategoryStat) => 'i-' + item.name)
          }
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
  }

  @Builder
  categoryRow(item: CategoryStat) {
    Column() {
      Row() {
        Column()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(item.color)
          .margin({ right: 8 })
        Text(item.name)
          .fontSize(14)
          .fontWeight(this.category === item.name ? FontWeight.Medium : FontWeight.Normal)
          .fontColor($r('app.color.ink'))
        Blank()
        Text(Math.round(item.ratio * 100).toString() + '%')
          .fontSize(12)
          .fontColor($r('app.color.muted'))
          .margin({ right: 8 })
        Text('¥' + formatYuan(item.cents))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
      }
      .width('100%')
      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(8)
          .borderRadius(4)
          .backgroundColor($r('app.color.chip'))
        Row()
          .width(this.barWidth(item.ratio))
          .height(8)
          .borderRadius(4)
          .backgroundColor(item.color)
      }
      .width('100%')
      .height(8)
      .margin({ top: 6 })
    }
    .width('100%')
    .margin({ bottom: 8 })
    .padding({ left: 8, right: 8, top: 8, bottom: 8 })
    .borderRadius(12)
    .backgroundColor(this.category === item.name ? $r('app.color.chip') : Color.Transparent)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.onPickCategory(item.name);
    })
  }

  private barWidth(ratio: number): string {
    let percent = Math.round(ratio * 100);
    if (percent < 2 && ratio > 0) {
      percent = 2;
    }
    if (percent > 100) {
      percent = 100;
    }
    return percent.toString() + '%';
  }

  private showBarLabel(index: number): boolean {
    if (this.bars.length <= 12) {
      return true;
    }
    return index % 5 === 0;
  }

  private trendTitle(): string {
    let unit = this.scope === 'year' || this.usesMonthBars() ? '每月' : '每周';
    if (this.category.length > 0) {
      return unit + this.category;
    }
    if (this.billType === BillKind.INCOME) {
      return unit + '收入';
    }
    return unit + '支出';
  }

  private usesMonthBars(): boolean {
    if (this.scope === 'year') {
      return true;
    }
    if (this.scope !== 'range' || this.startDate.length < 7 || this.endDate.length < 7) {
      return false;
    }
    return this.startDate.substring(0, 7) !== this.endDate.substring(0, 7);
  }

  private headline(): string {
    if (this.category.length > 0) {
      return this.category;
    }
    if (this.billType === BillKind.EXPENSE) {
      return '支出';
    }
    if (this.billType === BillKind.INCOME) {
      return '收入';
    }
    if (this.scope === 'day') {
      return '当日结余';
    }
    if (this.scope === 'year') {
      return '本年结余';
    }
    if (this.scope === 'range') {
      return '区间结余';
    }
    return '本月结余';
  }

  private headlineAmount(): string {
    if (this.billType === BillKind.EXPENSE) {
      return '¥' + formatYuan(this.expenseCents);
    }
    if (this.billType === BillKind.INCOME) {
      return '¥' + formatYuan(this.incomeCents);
    }
    if (this.category.length > 0 && this.incomeCents === 0) {
      return '¥' + formatYuan(this.expenseCents);
    }
    if (this.category.length > 0 && this.expenseCents === 0) {
      return '¥' + formatYuan(this.incomeCents);
    }
    return formatSignedYuan(this.incomeCents - this.expenseCents);
  }

  private filteredCount(): number {
    let count = 0;
    for (let i = 0; i < this.bills.length; i++) {
      if (this.matches(this.bills[i])) {
        count++;
      }
    }
    return count;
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

  private async reload(): Promise<void> {
    try {
      this.bills = await BillRepository.listBetween(this.startDate, this.endDate);
      this.loadError = '';
      this.rebuild();
    } catch (err) {
      this.loadError = errorMessage(err, '统计读取失败');
      this.bills = [];
      this.rebuild();
    }
  }

  private rebuild(): void {
    let expense = 0;
    let income = 0;
    let expenseMap = new Map<string, number>();
    let incomeMap = new Map<string, number>();
    for (let i = 0; i < this.bills.length; i++) {
      let bill = this.bills[i];
      if (this.billType !== 'all' && bill.billType !== this.billType) {
        continue;
      }
      let selected = this.category.length === 0 || bill.category === this.category;
      if (bill.billType === BillKind.INCOME) {
        let prev = incomeMap.get(bill.category);
        incomeMap.set(bill.category, (prev === undefined ? 0 : prev) + bill.amountCents);
        if (selected) {
          income += bill.amountCents;
        }
      } else {
        let prev = expenseMap.get(bill.category);
        expenseMap.set(bill.category, (prev === undefined ? 0 : prev) + bill.amountCents);
        if (selected) {
          expense += bill.amountCents;
        }
      }
    }
    this.expenseCents = expense;
    this.incomeCents = income;
    this.cats = this.toStats(expenseMap, this.mapTotal(expenseMap));
    this.incomeCats = this.toStats(incomeMap, this.mapTotal(incomeMap));
    this.bars = this.buildBars();
    let max = 1;
    for (let i = 0; i < this.bars.length; i++) {
      if (this.bars[i].cents > max) {
        max = this.bars[i].cents;
      }
    }
    this.maxBar = max;
    this.drawCharts();
  }

  private drawCharts(): void {
    if (this.lineReady) {
      this.drawLine();
    }
    if (this.pieReady) {
      this.drawPie();
    }
  }

  private drawLine(): void {
    let ctx = this.lineContext;
    let width = ctx.width;
    let height = ctx.height;
    if (width <= 0 || height <= 0) {
      return;
    }
    ctx.clearRect(0, 0, width, height);
    let count = this.bars.length;
    if (count < 2) {
      return;
    }
    let left = 36;
    let right = 12;
    let top = 12;
    let bottom = 22;
    let plotWidth = width - left - right;
    let plotHeight = height - top - bottom;
    if (plotWidth <= 0 || plotHeight <= 0) {
      return;
    }
    ctx.strokeStyle = '#E4DCD0';
    ctx.lineWidth = 1;
    ctx.fillStyle = '#8A8178';
    ctx.font = '10px sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    for (let i = 0; i <= 3; i++) {
      let y = top + (plotHeight * i) / 3;
      ctx.beginPath();
      ctx.moveTo(left, y);
      ctx.lineTo(left + plotWidth, y);
      ctx.stroke();
      let value = this.maxBar - (this.maxBar * i) / 3;
      ctx.fillText(this.axisYuan(value), left - 4, y);
    }
    ctx.beginPath();
    ctx.strokeStyle = expenseColor();
    ctx.lineWidth = 2;
    for (let i = 0; i < count; i++) {
      let x = this.chartX(i, count, left, plotWidth);
      let y = this.chartY(this.bars[i].cents, top, plotHeight);
      if (i === 0) {
        ctx.moveTo(x, y);
      } else {
        ctx.lineTo(x, y);
      }
    }
    ctx.stroke();
    for (let i = 0; i < count; i++) {
      let x = this.chartX(i, count, left, plotWidth);
      let y = this.chartY(this.bars[i].cents, top, plotHeight);
      ctx.beginPath();
      ctx.fillStyle = '#FFFBF5';
      ctx.arc(x, y, 3.5, 0, Math.PI * 2);
      ctx.fill();
      ctx.beginPath();
      ctx.fillStyle = expenseColor();
      ctx.arc(x, y, 2.2, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.fillStyle = '#8A8178';
    ctx.font = '10px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'top';
    for (let i = 0; i < count; i++) {
      if (!this.showBarLabel(i)) {
        continue;
      }
      let x = this.chartX(i, count, left, plotWidth);
      ctx.fillText(this.bars[i].label, x, top + plotHeight + 6);
    }
  }

  private drawPie(): void {
    let ctx = this.pieContext;
    let width = ctx.width;
    let height = ctx.height;
    if (width <= 0 || height <= 0) {
      return;
    }
    ctx.clearRect(0, 0, width, height);
    let total = 0;
    for (let i = 0; i < this.cats.length; i++) {
      total += this.cats[i].cents;
    }
    if (total <= 0 || this.cats.length === 0) {
      return;
    }
    let cx = width / 2;
    let cy = height / 2;
    let radius = Math.min(width, height) * 0.34;
    let start = -Math.PI / 2;
    for (let i = 0; i < this.cats.length; i++) {
      let sweep = Math.PI * 2 * (this.cats[i].cents / total);
      let selected = this.category === this.cats[i].name;
      let outer = selected ? radius + 6 : radius;
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.fillStyle = this.cats[i].color;
      ctx.arc(cx, cy, outer, start, start + sweep);
      ctx.closePath();
      ctx.fill();
      start += sweep;
    }
    ctx.beginPath();
    ctx.fillStyle = '#FFFBF5';
    ctx.arc(cx, cy, radius * 0.58, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#1E1A16';
    ctx.font = '13px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('支出', cx, cy - 10);
    ctx.fillStyle = '#8A8178';
    ctx.font = '12px sans-serif';
    ctx.fillText(formatYuan(total), cx, cy + 10);
  }

  private chartX(index: number, count: number, left: number, plotWidth: number): number {
    if (count <= 1) {
      return left + plotWidth / 2;
    }
    return left + (plotWidth * index) / (count - 1);
  }

  private chartY(cents: number, top: number, plotHeight: number): number {
    if (this.maxBar <= 0) {
      return top + plotHeight;
    }
    return top + plotHeight - (plotHeight * cents) / this.maxBar;
  }

  private axisYuan(cents: number): string {
    let yuan = Math.round(cents / 100);
    return yuan.toString();
  }

  private mapTotal(map: Map<string, number>): number {
    let total = 0;
    map.forEach((cents: number) => {
      total += cents;
    });
    return total;
  }

  private buildBars(): TrendBar[] {
    if (this.scope === 'day') {
      return [];
    }
    if (this.scope === 'year' || this.usesMonthBars()) {
      return this.monthBars();
    }
    return this.weekBars();
  }

  private weekBars(): TrendBar[] {
    if (this.startDate.length < 10 || this.endDate.length < 10) {
      return [];
    }
    let cursor = this.weekStart(this.startDate);
    let bars: TrendBar[] = [];
    let guard = 0;
    while (cursor.length === 10 && cursor <= this.endDate && guard < 8) {
      let bar = new TrendBar();
      bar.key = cursor;
      let labelDate = cursor < this.startDate ? this.startDate : cursor;
      bar.label = this.weekLabel(labelDate);
      bar.cents = 0;
      bars.push(bar);
      cursor = shiftDay(cursor, 7);
      guard++;
    }
    for (let i = 0; i < this.bills.length; i++) {
      let bill = this.bills[i];
      if (!this.countsInTrend(bill)) {
        continue;
      }
      let key = this.weekStart(bill.billDate);
      for (let j = 0; j < bars.length; j++) {
        if (bars[j].key === key) {
          bars[j].cents = bars[j].cents + bill.amountCents;
          break;
        }
      }
    }
    return bars;
  }

  private weekStart(dateText: string): string {
    if (dateText.length < 10) {
      return dateText;
    }
    let year = parseInt(dateText.substring(0, 4));
    let month = parseInt(dateText.substring(5, 7));
    let day = parseInt(dateText.substring(8, 10));
    if (isNaN(year) || isNaN(month) || isNaN(day)) {
      return dateText;
    }
    let date = new Date(year, month - 1, day);
    let weekday = date.getDay();
    let back = weekday === 0 ? 6 : weekday - 1;
    date.setDate(date.getDate() - back);
    return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate());
  }

  private weekLabel(dateText: string): string {
    let month = parseInt(dateText.substring(5, 7));
    let day = parseInt(dateText.substring(8, 10));
    if (isNaN(month) || isNaN(day)) {
      return dateText;
    }
    return month.toString() + '/' + day.toString();
  }

  private monthBars(): TrendBar[] {
    let startMonth = this.startDate.length >= 7 ? this.startDate.substring(0, 7) : '';
    let endMonth = this.endDate.length >= 7 ? this.endDate.substring(0, 7) : startMonth;
    let cursor = startMonth;
    let bars: TrendBar[] = [];
    let guard = 0;
    while (cursor.length === 7 && cursor <= endMonth && guard < 36) {
      let bar = new TrendBar();
      bar.key = cursor;
      bar.label = parseInt(cursor.substring(5, 7)).toString();
      bar.cents = 0;
      bars.push(bar);
      cursor = this.nextMonth(cursor);
      guard++;
    }
    for (let i = 0; i < this.bills.length; i++) {
      let bill = this.bills[i];
      if (!this.countsInTrend(bill)) {
        continue;
      }
      let month = bill.billDate.substring(0, 7);
      for (let j = 0; j < bars.length; j++) {
        if (bars[j].key === month) {
          bars[j].cents = bars[j].cents + bill.amountCents;
          break;
        }
      }
    }
    return bars;
  }

  private nextMonth(month: string): string {
    let year = parseInt(month.substring(0, 4));
    let mon = parseInt(month.substring(5, 7));
    if (isNaN(year) || isNaN(mon)) {
      return '';
    }
    let date = new Date(year, mon, 1);
    return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1);
  }

  private countsInTrend(bill: BillRecord): boolean {
    if (this.category.length > 0) {
      return bill.category === this.category;
    }
    if (this.billType === BillKind.INCOME) {
      return bill.billType === BillKind.INCOME;
    }
    return bill.billType !== BillKind.INCOME;
  }

  private toStats(map: Map<string, number>, total: number): CategoryStat[] {
    let list: CategoryStat[] = [];
    map.forEach((cents: number, name: string) => {
      let item = new CategoryStat();
      item.name = name;
      item.cents = cents;
      item.color = colorOf(name);
      item.ratio = total > 0 ? cents / total : 0;
      list.push(item);
    });
    list.sort((a: CategoryStat, b: CategoryStat) => b.cents - a.cents);
    return list;
  }
}
