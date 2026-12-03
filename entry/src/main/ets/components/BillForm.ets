import { categoriesOf, CategoryItem } from '../common/Categories';
import { formatDate } from '../common/Format';
import { BillKind } from '../model/BillModels';

@Component
export struct PageHeader {
  title: string = '';
  onBack: () => void = (): void => {};

  build() {
    Row() {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_backward'))
          .fontSize(24)
          .fontWeight(FontWeight.Medium)
          .fontColor([$r('app.color.ink')])
      }
      .width(64)
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Center)
      .accessibilityText('返回')
      .onClick(() => {
        this.onBack();
      })
      Text(this.title)
        .layoutWeight(1)
        .textAlign(TextAlign.Center)
        .fontSize(17)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.ink'))
      Text('')
        .width(64)
    }
    .width('100%')
    .height(52)
    .padding({ left: 20, right: 20 })
  }
}

@Component
export struct CategoryPicker {
  @Prop kind: string = BillKind.EXPENSE;
  @Prop selected: string = '';
  onPick: (name: string) => void = (name: string): void => {
    if (name.length < 0) {
      return;
    }
  };

  build() {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(this.items(), (entry: CategoryItem) => {
        Text(entry.name)
          .fontSize(14)
          .fontColor(this.selected === entry.name ? $r('app.color.page_bg') : $r('app.color.ink'))
          .backgroundColor(this.selected === entry.name ? entry.color : $r('app.color.chip'))
          .borderRadius(18)
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .margin({ right: 8, bottom: 8 })
          .onClick(() => {
            this.onPick(entry.name);
          })
      }, (entry: CategoryItem) => this.kind + '-' + entry.name)
    }
    .width('100%')
  }

  private items(): CategoryItem[] {
    let list = categoriesOf(this.kind);
    for (let i = 0; i < list.length; i++) {
      if (list[i].name === this.selected) {
        return list;
      }
    }
    if (this.selected.length === 0) {
      return list;
    }
    let extra = new CategoryItem();
    extra.name = this.selected;
    extra.kind = this.kind;
    extra.color = '#8A8178';
    let merged: CategoryItem[] = [];
    merged.push(extra);
    for (let i = 0; i < list.length; i++) {
      merged.push(list[i]);
    }
    return merged;
  }
}

@Component
export struct BillForm {
  @Link billType: string;
  @Link amountText: string;
  @Link category: string;
  @Link billDate: string;
  @Link note: string;

  build() {
    Column() {
      Row({ space: 8 }) {
        this.typeButton('支出', BillKind.EXPENSE)
        this.typeButton('收入', BillKind.INCOME)
      }
      .width('100%')

      Row() {
        Text('¥')
          .fontSize(26)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.ink'))
          .margin({ right: 8, top: 6 })
        TextInput({ text: this.amountText, placeholder: '0.00' })
          .layoutWeight(1)
          .height(52)
          .type(InputType.NUMBER_DECIMAL)
          .fontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.ink'))
          .backgroundColor(Color.Transparent)
          .placeholderColor($r('app.color.line'))
          .caretColor($r('app.color.expense'))
          .maxLength(12)
          .padding(0)
          .onChange((value: string) => {
            this.amountText = value;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 4 })
      .margin({ top: 14 })
      .backgroundColor($r('app.color.card'))
      .borderRadius(16)

      Text('分类')
        .fontSize(13)
        .fontColor($r('app.color.muted'))
        .margin({ top: 18, bottom: 8 })
      CategoryPicker({
        kind: this.billType,
        selected: this.category,
        onPick: (name: string): void => {
          this.category = name;
        }
      })

      Text('日期')
        .fontSize(13)
        .fontColor($r('app.color.muted'))
        .margin({ top: 10 })
      Row() {
        Text(this.billDate.length > 0 ? this.billDate : '选择日期')
          .fontSize(16)
          .fontColor($r('app.color.ink'))
        Blank()
        Text('选择')
          .fontSize(14)
          .fontColor($r('app.color.muted'))
      }
      .width('100%')
      .height(48)
      .padding({ left: 14, right: 14 })
      .margin({ top: 8 })
      .backgroundColor($r('app.color.card'))
      .borderRadius(14)
      .onClick(() => {
        this.pickDate();
      })

      Text('备注')
        .fontSize(13)
        .fontColor($r('app.color.muted'))
        .margin({ top: 18, bottom: 8 })
      TextArea({ text: this.note, placeholder: '例如午餐、地铁、工资' })
        .width('100%')
        .height(88)
        .fontSize(15)
        .fontColor($r('app.color.ink'))
        .backgroundColor($r('app.color.card'))
        .borderRadius(14)
        .padding(12)
        .onChange((value: string) => {
          this.note = value;
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  typeButton(label: string, kind: string) {
    Text(label)
      .fontSize(15)
      .fontWeight(FontWeight.Medium)
      .textAlign(TextAlign.Center)
      .height(42)
      .layoutWeight(1)
      .borderRadius(14)
      .fontColor(this.billType === kind ? $r('app.color.page_bg') : $r('app.color.ink'))
      .backgroundColor(this.billType === kind ?
        (kind === BillKind.INCOME ? $r('app.color.income') : $r('app.color.expense')) : $r('app.color.card'))
      .onClick(() => {
        this.switchType(kind);
      })
  }

  private switchType(kind: string): void {
    if (this.billType === kind) {
      return;
    }
    this.billType = kind;
    let list = categoriesOf(kind);
    for (let i = 0; i < list.length; i++) {
      if (list[i].name === this.category) {
        return;
      }
    }
    this.category = kind === BillKind.INCOME ? '工资' : '餐饮';
  }

  private selectedDate(): Date {
    if (this.billDate.length >= 10) {
      let year = parseInt(this.billDate.substring(0, 4));
      let month = parseInt(this.billDate.substring(5, 7));
      let day = parseInt(this.billDate.substring(8, 10));
      if (!isNaN(year) && !isNaN(month) && !isNaN(day)) {
        return new Date(year, month - 1, day);
      }
    }
    return new Date();
  }

  private pickDate(): void {
    this.getUIContext().showDatePickerDialog({
      start: new Date(2010, 0, 1),
      end: new Date(2036, 11, 31),
      selected: this.selectedDate(),
      onDateAccept: (value: Date): void => {
        this.billDate = formatDate(value);
      }
    });
  }
}
