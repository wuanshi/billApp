import { centsToInput, parseAmount } from '../common/Format';
import { errorMessage, showToast } from '../common/UiKit';
import { BillForm, PageHeader } from '../components/BillForm';
import { BillRepository } from '../data/BillRepository';
import { BillBus, BillKind, BillRecord, BillSource, NavHub, RouteBox } from '../model/BillModels';

@Component
export struct EditBillPage {
  @State billId: number = 0;
  @State billType: string = BillKind.EXPENSE;
  @State amountText: string = '';
  @State category: string = '餐饮';
  @State note: string = '';
  @State billDate: string = '';
  @State source: string = BillSource.MANUAL;
  @State saving: boolean = false;

  aboutToAppear(): void {
    let param = RouteBox.edit;
    this.billId = param.billId;
    this.billType = param.billType === BillKind.INCOME ? BillKind.INCOME : BillKind.EXPENSE;
    this.amountText = centsToInput(param.amountCents);
    this.category = param.category.length > 0 ? param.category : (this.billType === BillKind.INCOME ? '工资' : '餐饮');
    this.note = param.note;
    this.billDate = param.billDate;
    this.source = param.source.length > 0 ? param.source : BillSource.MANUAL;
  }

  build() {
    NavDestination() {
      Column() {
        PageHeader({
          title: this.billId > 0 ? '编辑账单' : '记一笔',
          onBack: (): void => {
            NavHub.get().pop();
          }
        })
        Scroll() {
          Column() {
            if (this.sourceText().length > 0) {
              Text(this.sourceText())
                .fontSize(12)
                .fontColor($r('app.color.muted'))
                .margin({ bottom: 12 })
            }
            BillForm({
              billType: $billType,
              amountText: $amountText,
              category: $category,
              billDate: $billDate,
              note: $note
            })
            Button(this.saving ? '正在保存' : '保存')
              .width('100%')
              .height(50)
              .margin({ top: 24 })
              .type(ButtonType.Normal)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .backgroundColor($r('app.color.ink'))
              .fontColor($r('app.color.page_bg'))
              .borderRadius(16)
              .enabled(!this.saving)
              .onClick(() => {
                this.save();
              })
            if (this.billId > 0) {
              Button('删除这笔')
                .width('100%')
                .height(46)
                .margin({ top: 10 })
                .type(ButtonType.Normal)
                .fontSize(15)
                .backgroundColor(Color.Transparent)
                .fontColor($r('app.color.expense'))
                .onClick(() => {
                  this.confirmDelete();
                })
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 28 })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_bg'))
  }

  private sourceText(): string {
    if (this.source === BillSource.OCR) {
      return '这笔来自小票识别';
    }
    if (this.source === BillSource.IMPORT) {
      return '这笔来自表格导入';
    }
    return '';
  }

  private async save(): Promise<void> {
    if (this.saving) {
      return;
    }
    let amount = parseAmount(this.amountText);
    if (!amount.ok || amount.cents === 0) {
      showToast(this.getUIContext(), '请输入大于 0 的金额');
      return;
    }
    if (this.category.length === 0 || this.billDate.length < 10) {
      showToast(this.getUIContext(), '请补全分类和日期');
      return;
    }
    this.saving = true;
    try {
      let record = new BillRecord();
      record.id = this.billId;
      record.billType = this.billType;
      record.amountCents = Math.abs(amount.cents);
      record.category = this.category;
      record.note = this.note.length > 300 ? this.note.substring(0, 300) : this.note;
      record.billDate = this.billDate;
      record.source = this.source;
      await BillRepository.save(record);
      BillBus.focusMonth = this.billDate.substring(0, 7);
      BillBus.notify();
      showToast(this.getUIContext(), '已保存');
      NavHub.get().pop();
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '保存失败'));
    } finally {
      this.saving = false;
    }
  }

  private confirmDelete(): void {
    this.getUIContext().showAlertDialog({
      title: '删除这笔账单？',
      message: '删除后不能恢复',
      primaryButton: {
        value: '删除',
        fontColor: '#D4533A',
        action: (): void => {
          this.remove();
        }
      },
      secondaryButton: {
        value: '取消',
        fontColor: '#8A8178',
        action: (): void => {
        }
      }
    });
  }

  private async remove(): Promise<void> {
    try {
      await BillRepository.remove(this.billId);
      BillBus.focusMonth = this.billDate.substring(0, 7);
      BillBus.notify();
      NavHub.get().pop();
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '删除失败'));
    }
  }
}
