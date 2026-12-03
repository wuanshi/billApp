import { categoryVisible, colorOf, filterCategories, CategoryItem } from '../common/Categories';
import {
  currentMonth,
  currentYear,
  dayLabel,
  formatDate,
  monthEnd,
  monthLabel,
  pad2,
  shiftDay,
  shiftMonth,
  shiftYear,
  today
} from '../common/Format';
import { HomeTab } from '../components/HomeTab';
import { StatsTab } from '../components/StatsTab';
import { BillBus, BillKind, NavHub } from '../model/BillModels';
import { EditBillPage } from './EditBillPage';
import { ImportPage } from './ImportPage';
import { OcrPage } from './OcrPage';

class CalendarDay {
  key: string = '';
  label: string = '';
  dateText: string = '';
  inMonth: boolean = true;
}

class MonthSource implements IDataSource {
  private data: string[] = [];
  private listeners: DataChangeListener[] = [];

  setData(data: string[]): void {
    this.data = data;
    for (let i = 0; i < this.listeners.length; i++) {
      this.listeners[i].onDataReloaded();
    }
  }

  totalCount(): number {
    return this.data.length;
  }

  getData(index: number): string {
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
}

const RANGE_WEEKDAYS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

@Entry
@Component
struct Index {
  @State tab: number = 0;
  @State scope: string = 'month';
  @State month: string = currentMonth();
  @State year: string = currentYear();
  @State day: string = today();
  @State rangeStart: string = currentMonth() + '-01';
  @State rangeEnd: string = today();
  @State rangeDraftStart: string = '';
  @State rangeDraftEnd: string = '';
  @State rangeCalMonth: string = currentMonth();
  private monthSource: MonthSource = new MonthSource();
  @State billType: string = 'all';
  @State category: string = '';
  @State picker: string = '';
  @State pickerYear: number = new Date().getFullYear();
  private stack: NavPathStack = NavHub.get();
  private onBus: () => void = (): void => {};

  aboutToAppear(): void {
    this.onBus = (): void => {
      if (BillBus.focusMonth.length === 7) {
        this.scope = 'month';
        this.month = BillBus.focusMonth;
        BillBus.focusMonth = '';
      }
    };
    BillBus.subscribe(this.onBus);
  }

  aboutToDisappear(): void {
    BillBus.unsubscribe(this.onBus);
  }

  @Builder
  pageMap(name: string) {
    if (name === 'edit') {
      EditBillPage()
    } else if (name === 'ocr') {
      OcrPage()
    } else if (name === 'import') {
      ImportPage()
    }
  }

  @Builder
  mainPage() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {
        this.header()
        if (this.tab === 0) {
          HomeTab({
            startDate: this.boundsStart(),
            endDate: this.boundsEnd(),
            scope: this.scope,
            billType: this.billType,
            category: '',
            periodLabel: this.periodLabel()
          }).layoutWeight(1)
        } else {
          StatsTab({
            startDate: this.boundsStart(),
            endDate: this.boundsEnd(),
            scope: this.scope,
            billType: this.billType,
            category: this.category,
            periodLabel: this.periodLabel(),
            onPickCategory: (name: string): void => {
              this.toggleCategory(name);
            }
          }).layoutWeight(1)
        }
        Row() {
          this.tabButton('账单', 0)
          this.tabButton('统计', 1)
        }
        .width('100%')
        .height(58)
        .padding({ left: 24, right: 24 })
        .backgroundColor($r('app.color.card'))
        .border({ width: { top: 1 }, color: $r('app.color.line') })
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))

      if (this.picker === 'range') {
        this.rangeCard()
      } else if (this.picker.length > 0) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#66000000')
          .onClick(() => {
            this.picker = '';
          })
        Column() {
          if (this.picker === 'year') {
            this.yearCard()
          } else {
            this.monthCard()
          }
        }
        .width('86%')
        .padding(16)
        .backgroundColor($r('app.color.card'))
        .borderRadius(20)
        .onClick(() => {
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  header() {
    Column() {
      Row() {
        Text('简记')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink'))
        Blank()
        Row() {
          this.scopeChip('日', 'day')
          this.scopeChip('月', 'month')
          this.scopeChip('年', 'year')
          this.scopeChip('区间', 'range')
        }
        .backgroundColor($r('app.color.chip'))
        .borderRadius(14)
        .padding(2)
      }
      .width('100%')
      .height(36)
      .alignItems(VerticalAlign.Center)

      this.periodNavigator()
      this.typeRow()
      if (this.tab === 1) {
        this.categoryRow()
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 8, bottom: 8 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  scopeChip(label: string, value: string) {
    Text(label)
      .fontSize(12)
      .fontWeight(this.scope === value ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.scope === value ? $r('app.color.ink') : $r('app.color.muted'))
      .textAlign(TextAlign.Center)
      .padding({ left: 9, right: 9, top: 4, bottom: 4 })
      .backgroundColor(this.scope === value ? $r('app.color.card') : Color.Transparent)
      .borderRadius(12)
      .onClick(() => {
        this.scope = value;
        if (value === 'range') {
          this.openRangeCalendar();
        }
      })
  }

  @Builder
  periodNavigator() {
    if (this.scope === 'range') {
      Row() {
        Text(this.rangeStart)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
        Text('至')
          .fontSize(13)
          .fontColor($r('app.color.muted'))
          .margin({ left: 10, right: 10 })
        Text(this.rangeEnd)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
        Blank()
        Text('日历')
          .fontSize(12)
          .fontColor($r('app.color.muted'))
      }
      .width('100%')
      .height(40)
      .padding({ left: 14, right: 14 })
      .margin({ top: 10 })
      .backgroundColor($r('app.color.card'))
      .borderRadius(16)
      .onClick(() => {
        this.openRangeCalendar();
      })
    } else {
      Row() {
        Text('‹')
          .fontSize(22)
          .width(32)
          .textAlign(TextAlign.Center)
          .fontColor($r('app.color.ink'))
          .onClick(() => {
            this.step(-1);
          })
        Text(this.periodLabel())
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.openPeriodPicker();
          })
        Text('›')
          .fontSize(22)
          .width(32)
          .textAlign(TextAlign.Center)
          .fontColor($r('app.color.ink'))
          .onClick(() => {
            this.step(1);
          })
      }
      .width('100%')
      .height(40)
      .margin({ top: 10 })
      .backgroundColor($r('app.color.card'))
      .borderRadius(16)
    }
  }

  @Builder
  typeRow() {
    Row() {
      this.typeChip('全部', 'all')
      this.typeChip('支出', BillKind.EXPENSE)
      this.typeChip('收入', BillKind.INCOME)
    }
    .width('100%')
    .height(34)
    .margin({ top: 10 })
    .padding(2)
    .backgroundColor($r('app.color.chip'))
    .borderRadius(12)
  }

  @Builder
  typeChip(label: string, value: string) {
    Text(label)
      .fontSize(13)
      .fontWeight(this.billType === value ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.billType === value ? $r('app.color.ink') : $r('app.color.muted'))
      .textAlign(TextAlign.Center)
      .layoutWeight(1)
      .height(30)
      .backgroundColor(this.billType === value ? $r('app.color.card') : Color.Transparent)
      .borderRadius(10)
      .onClick(() => {
        this.chooseType(value);
      })
  }

  @Builder
  categoryRow() {
    Scroll() {
      Row() {
        this.categoryChip('全部分类', '')
        if (this.category.length > 0 && !categoryVisible(this.category, this.billType)) {
          this.categoryChip(this.category, this.category)
        }
        ForEach(filterCategories(this.billType), (item: CategoryItem) => {
          this.categoryChip(item.name, item.name)
        }, (item: CategoryItem) => this.billType + '-' + item.name)
      }
      .padding({ right: 8 })
    }
    .width('100%')
    .height(40)
    .margin({ top: 8 })
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .align(Alignment.Start)
  }

  @Builder
  categoryChip(label: string, value: string) {
    Text(label)
      .fontSize(12)
      .fontColor(this.category === value ? '#FFFBF5' : $r('app.color.muted'))
      .backgroundColor(this.category === value ? this.categoryColor(value) : Color.Transparent)
      .border({ width: 1, color: this.category === value ? Color.Transparent : $r('app.color.line') })
      .borderRadius(14)
      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
      .margin({ right: 6 })
      .onClick(() => {
        this.category = value;
      })
  }

  @Builder
  monthCard() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(22)
          .width(36)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.pickerYear = this.pickerYear - 1;
          })
        Text(this.pickerYear.toString() + '年')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
        Text('›')
          .fontSize(22)
          .width(36)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.pickerYear = this.pickerYear + 1;
          })
      }
      .width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.monthNumbers(), (mon: number) => {
          Text(mon.toString() + '月')
            .width('23%')
            .height(40)
            .margin({ top: 8 })
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontColor(this.isSelectedMonth(mon) ? $r('app.color.page_bg') : $r('app.color.ink'))
            .backgroundColor(this.isSelectedMonth(mon) ? $r('app.color.ink') : $r('app.color.chip'))
            .borderRadius(12)
            .onClick(() => {
              this.month = this.pickerYear.toString() + '-' + pad2(mon);
              this.scope = 'month';
              this.picker = '';
            })
        }, (mon: number) => mon.toString())
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  rangeCard() {
    Column() {
      Row() {
        Text('取消')
          .fontSize(16)
          .fontColor($r('app.color.muted'))
          .onClick(() => {
            this.picker = '';
          })
        Text('选择区间')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
        Text('确定')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .onClick(() => {
            this.applyRange();
          })
      }
      .width('100%')
      .height(52)
      .padding({ left: 20, right: 20 })
      Text(this.rangeHint())
        .fontSize(13)
        .fontColor($r('app.color.muted'))
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 8 })
      Row() {
        ForEach(RANGE_WEEKDAYS, (name: string) => {
          Text(name)
            .fontSize(12)
            .fontColor($r('app.color.muted'))
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
        }, (name: string) => name)
      }
      .width('100%')
      .height(28)
      .padding({ left: 8, right: 8 })
      List({ initialIndex: this.rangeMonthIndex(), space: 8 }) {
        LazyForEach(this.monthSource, (monthText: string) => {
          ListItem() {
            this.monthBlock(monthText)
          }
        }, (monthText: string) => monthText)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .padding({ left: 8, right: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  monthBlock(monthText: string) {
    Column() {
      Text(monthLabel(monthText))
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
        .width('100%')
        .padding({ left: 12, top: 12, bottom: 4 })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.calendarDays(monthText), (day: CalendarDay) => {
          Column() {
            Column() {
              Text(day.label)
                .fontSize(15)
                .fontColor(this.rangeDayColor(day))
            }
            .width(36)
            .height(36)
            .justifyContent(FlexAlign.Center)
            .borderRadius(18)
            .backgroundColor(this.rangeDayFill(day))
          }
          .width('14.28%')
          .height(44)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.rangeBand(day))
          .onClick(() => {
            if (day.inMonth) {
              this.pickRangeDay(day.dateText);
            }
          })
        }, (day: CalendarDay) => day.key)
      }
      .width('100%')
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  yearCard() {
    Column() {
      Text('选择年份')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
        ForEach(this.yearNumbers(), (value: number) => {
          Text(value.toString())
            .width('30%')
            .height(40)
            .margin({ top: 8 })
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontColor(this.year === value.toString() ? $r('app.color.page_bg') : $r('app.color.ink'))
            .backgroundColor(this.year === value.toString() ? $r('app.color.ink') : $r('app.color.chip'))
            .borderRadius(12)
            .onClick(() => {
              this.year = value.toString();
              this.scope = 'year';
              this.picker = '';
            })
        }, (value: number) => value.toString())
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  tabButton(label: string, index: number) {
    Text(label)
      .fontSize(15)
      .fontWeight(this.tab === index ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.tab === index ? $r('app.color.ink') : $r('app.color.muted'))
      .textAlign(TextAlign.Center)
      .layoutWeight(1)
      .padding({ top: 8, bottom: 8 })
      .backgroundColor(this.tab === index ? $r('app.color.chip') : Color.Transparent)
      .borderRadius(16)
      .onClick(() => {
        this.tab = index;
      })
  }

  build() {
    Navigation(this.stack) {
      this.mainPage()
    }
    .navDestination(this.pageMap)
    .hideTitleBar(true)
    .mode(NavigationMode.Stack)
    .backgroundColor($r('app.color.page_bg'))
    .width('100%')
    .height('100%')
  }

  private boundsStart(): string {
    if (this.scope === 'day') {
      return this.day;
    }
    if (this.scope === 'year') {
      return this.year + '-01-01';
    }
    if (this.scope === 'range') {
      return this.rangeStart <= this.rangeEnd ? this.rangeStart : this.rangeEnd;
    }
    return this.month + '-01';
  }

  private boundsEnd(): string {
    if (this.scope === 'day') {
      return this.day;
    }
    if (this.scope === 'year') {
      return this.year + '-12-31';
    }
    if (this.scope === 'range') {
      return this.rangeStart <= this.rangeEnd ? this.rangeEnd : this.rangeStart;
    }
    return monthEnd(this.month);
  }

  private periodLabel(): string {
    if (this.scope === 'day') {
      return dayLabel(this.day);
    }
    if (this.scope === 'year') {
      return this.year + '年';
    }
    if (this.scope === 'range') {
      return this.boundsStart() + ' 至 ' + this.boundsEnd();
    }
    return monthLabel(this.month);
  }

  private step(delta: number): void {
    if (this.scope === 'day') {
      this.day = shiftDay(this.day, delta);
      return;
    }
    if (this.scope === 'year') {
      this.year = shiftYear(this.year, delta);
      return;
    }
    this.month = shiftMonth(this.month, delta);
  }

  private openPeriodPicker(): void {
    if (this.scope === 'day') {
      this.pickDay();
      return;
    }
    if (this.scope === 'year') {
      this.picker = 'year';
      return;
    }
    let year = parseInt(this.month.substring(0, 4));
    this.pickerYear = isNaN(year) ? new Date().getFullYear() : year;
    this.picker = 'month';
  }

  private pickDay(): void {
    this.getUIContext().showDatePickerDialog({
      start: new Date(2010, 0, 1),
      end: new Date(2036, 11, 31),
      selected: this.dateFromText(this.day),
      onDateAccept: (value: Date): void => {
        this.day = formatDate(value);
        this.scope = 'day';
      }
    });
  }

  private openRangeCalendar(): void {
    this.rangeDraftStart = this.rangeStart;
    this.rangeDraftEnd = this.rangeEnd;
    this.rangeCalMonth = this.rangeStart.length >= 7 ? this.rangeStart.substring(0, 7) : currentMonth();
    this.prepareRangeMonths();
    this.picker = 'range';
  }

  private prepareRangeMonths(): void {
    if (this.monthSource.totalCount() > 0) {
      return;
    }
    let endYear = new Date().getFullYear() + 1;
    let months: string[] = [];
    for (let year = 2016; year <= endYear; year++) {
      for (let month = 1; month <= 12; month++) {
        months.push(year.toString() + '-' + pad2(month));
      }
    }
    this.monthSource.setData(months);
  }

  private rangeMonthIndex(): number {
    for (let i = 0; i < this.monthSource.totalCount(); i++) {
      if (this.monthSource.getData(i) === this.rangeCalMonth) {
        return i;
      }
    }
    return 0;
  }

  private calendarDays(monthText: string): CalendarDay[] {
    let year = parseInt(monthText.substring(0, 4));
    let month = parseInt(monthText.substring(5, 7));
    if (isNaN(year) || isNaN(month)) {
      return [];
    }
    let first = new Date(year, month - 1, 1);
    let weekday = first.getDay();
    let lead = weekday === 0 ? 6 : weekday - 1;
    let gridStart = new Date(year, month - 1, 1 - lead);
    let days: CalendarDay[] = [];
    for (let i = 0; i < 42; i++) {
      let date = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i);
      let item = new CalendarDay();
      item.inMonth = date.getMonth() === month - 1;
      item.key = monthText + '-' + i.toString();
      if (item.inMonth) {
        item.dateText = formatDate(date);
        item.label = date.getDate().toString();
      }
      days.push(item);
    }
    return days;
  }

  private pickRangeDay(dateText: string): void {
    if (this.rangeDraftStart.length === 0 || this.rangeDraftEnd.length > 0) {
      this.rangeDraftStart = dateText;
      this.rangeDraftEnd = '';
      return;
    }
    if (dateText < this.rangeDraftStart) {
      this.rangeDraftEnd = this.rangeDraftStart;
      this.rangeDraftStart = dateText;
      return;
    }
    this.rangeDraftEnd = dateText;
  }

  private applyRange(): void {
    if (this.rangeDraftStart.length === 0) {
      return;
    }
    let start = this.rangeDraftStart;
    let end = this.rangeDraftEnd.length > 0 ? this.rangeDraftEnd : this.rangeDraftStart;
    if (start > end) {
      let swap = start;
      start = end;
      end = swap;
    }
    this.rangeStart = start;
    this.rangeEnd = end;
    this.scope = 'range';
    this.picker = '';
  }

  private orderedDraftStart(): string {
    if (this.rangeDraftEnd.length === 0 || this.rangeDraftStart <= this.rangeDraftEnd) {
      return this.rangeDraftStart;
    }
    return this.rangeDraftEnd;
  }

  private orderedDraftEnd(): string {
    if (this.rangeDraftEnd.length === 0) {
      return this.rangeDraftStart;
    }
    if (this.rangeDraftStart <= this.rangeDraftEnd) {
      return this.rangeDraftEnd;
    }
    return this.rangeDraftStart;
  }

  private rangeHint(): string {
    if (this.rangeDraftStart.length === 0) {
      return '点选开始日期';
    }
    if (this.rangeDraftEnd.length === 0) {
      return '再点选结束日期';
    }
    return this.orderedDraftStart() + ' 至 ' + this.orderedDraftEnd();
  }

  private rangeDayFill(day: CalendarDay): string {
    if (!day.inMonth) {
      return '#00000000';
    }
    if (day.dateText === this.orderedDraftStart() || day.dateText === this.orderedDraftEnd()) {
      return '#1E1A16';
    }
    return '#00000000';
  }

  private rangeBand(day: CalendarDay): string {
    if (!day.inMonth || this.rangeDraftStart.length === 0) {
      return '#00000000';
    }
    let start = this.orderedDraftStart();
    let end = this.orderedDraftEnd();
    if (day.dateText > start && day.dateText < end) {
      return '#F6E4D4';
    }
    return '#00000000';
  }

  private rangeDayColor(day: CalendarDay): ResourceColor {
    if (!day.inMonth) {
      return '#C8BFB4';
    }
    if (day.dateText === this.orderedDraftStart() || day.dateText === this.orderedDraftEnd()) {
      return '#FFFBF5';
    }
    return '#1E1A16';
  }

  private dateFromText(text: string): Date {
    if (text.length >= 10) {
      let year = parseInt(text.substring(0, 4));
      let month = parseInt(text.substring(5, 7));
      let day = parseInt(text.substring(8, 10));
      if (!isNaN(year) && !isNaN(month) && !isNaN(day)) {
        return new Date(year, month - 1, day);
      }
    }
    return new Date();
  }

  private categoryColor(value: string): string {
    if (value.length === 0) {
      return '#1E1A16';
    }
    return colorOf(value);
  }

  private chooseType(value: string): void {
    this.billType = value;
    if (!categoryVisible(this.category, value)) {
      this.category = '';
    }
  }

  private toggleCategory(name: string): void {
    this.category = this.category === name ? '' : name;
  }

  private monthNumbers(): number[] {
    let list: number[] = [];
    for (let i = 1; i <= 12; i++) {
      list.push(i);
    }
    return list;
  }

  private yearNumbers(): number[] {
    let now = new Date().getFullYear();
    let list: number[] = [];
    for (let value = now - 8; value <= now + 1; value++) {
      list.push(value);
    }
    return list;
  }

  private isSelectedMonth(mon: number): boolean {
    return this.month === this.pickerYear.toString() + '-' + pad2(mon);
  }
}
