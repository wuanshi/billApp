import { formatYuan, joinWarnings } from '../common/Format';
import { errorMessage, showToast } from '../common/UiKit';
import { PageHeader } from '../components/BillForm';
import { BillRepository } from '../data/BillRepository';
import { BillBus, BillDraft, BillKind, billKey, NavHub, RouteBox } from '../model/BillModels';
import { ImportService } from '../service/ImportService';
import { abilityContext } from '../service/PickerService';

@Component
export struct ImportPage {
  @State phase: string = 'loading';
  @State fileName: string = '';
  @State errorText: string = '';
  @State draftCount: number = 0;
  @State skipped: number = 0;
  @State duplicates: number = 0;
  @State warningText: string = '';
  @State preview: BillDraft[] = [];
  @State hiddenCount: number = 0;
  @State saving: boolean = false;
  private allDrafts: BillDraft[] = [];

  aboutToAppear(): void {
    this.fileName = RouteBox.importName;
    this.load();
  }

  build() {
    NavDestination() {
      Column() {
        PageHeader({
          title: '导入账单',
          onBack: (): void => {
            NavHub.get().pop();
          }
        })
        Column() {
          Text(this.fileName.length > 0 ? this.fileName : '未选择文件')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.ink'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('支持 CSV、TXT、Excel（.xlsx），以及微信、支付宝导出的账单。旧版 .xls 请先另存为 .xlsx 或 CSV。')
            .fontSize(12)
            .fontColor($r('app.color.muted'))
            .margin({ top: 6 })
          if (this.phase === 'ready') {
            Text('将导入 ' + this.draftCount.toString() + ' 笔 · 跳过 ' + this.skipped.toString() +
              ' 行 · 重复 ' + this.duplicates.toString() + ' 笔')
              .fontSize(14)
              .fontColor($r('app.color.ink'))
              .margin({ top: 12 })
          }
          if (this.warningText.length > 0) {
            Text(this.warningText)
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .margin({ top: 8 })
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
        .alignItems(HorizontalAlign.Start)

        if (this.phase === 'loading') {
          Column() {
            LoadingProgress()
              .width(32)
              .height(32)
              .color($r('app.color.ink'))
            Text('正在读取表格')
              .fontSize(14)
              .fontColor($r('app.color.muted'))
              .margin({ top: 12 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else if (this.phase === 'error') {
          Text(this.errorText)
            .fontSize(14)
            .fontColor($r('app.color.expense'))
            .padding({ left: 20, right: 20, top: 24 })
          Blank().layoutWeight(1)
        } else if (this.draftCount === 0) {
          Text('没有可导入的账单。请确认表头里有日期和金额。')
            .fontSize(14)
            .fontColor($r('app.color.muted'))
            .padding({ left: 20, right: 20, top: 24 })
          Blank().layoutWeight(1)
        } else {
          if (this.hiddenCount > 0) {
            Text('列表只展示前 ' + this.preview.length.toString() + ' 笔，确认后会导入全部 ' +
              this.draftCount.toString() + ' 笔')
              .fontSize(12)
              .fontColor($r('app.color.muted'))
              .padding({ left: 20, right: 20, top: 10 })
          }
          List() {
            ForEach(this.preview, (item: BillDraft, index: number) => {
              ListItem() {
                Row() {
                  Column() {
                    Text((item.billType === BillKind.INCOME ? '收入' : '支出') + ' · ' + item.category)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.ink'))
                    Text(item.note.length > 0 ? item.note : item.billDate)
                      .fontSize(12)
                      .fontColor($r('app.color.muted'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .margin({ top: 2 })
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  Column() {
                    Text((item.billType === BillKind.INCOME ? '+' : '-') + formatYuan(item.amountCents))
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(item.billType === BillKind.INCOME ? $r('app.color.income') : $r('app.color.expense'))
                    Text(item.billDate)
                      .fontSize(11)
                      .fontColor($r('app.color.muted'))
                      .margin({ top: 2 })
                  }
                  .alignItems(HorizontalAlign.End)
                }
                .width('100%')
                .padding({ left: 20, right: 20, top: 12, bottom: 12 })
              }
            }, (item: BillDraft, index: number) => index.toString() + item.billDate + item.amountCents.toString())
          }
          .layoutWeight(1)
          .width('100%')
          .scrollBar(BarState.Off)
          Button(this.saving ? '正在写入' : '导入 ' + this.draftCount.toString() + ' 笔')
            .width('92%')
            .height(50)
            .margin({ top: 8, bottom: 16 })
            .type(ButtonType.Normal)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .backgroundColor($r('app.color.ink'))
            .fontColor($r('app.color.page_bg'))
            .borderRadius(16)
            .enabled(!this.saving)
            .onClick(() => {
              this.confirm();
            })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_bg'))
  }

  private async load(): Promise<void> {
    if (RouteBox.importUri.length === 0) {
      this.errorText = '没有选择文件';
      this.phase = 'error';
      return;
    }
    this.phase = 'loading';
    try {
      let existing = await BillRepository.listAll();
      let keys = new Map<string, boolean>();
      for (let i = 0; i < existing.length; i++) {
        let bill = existing[i];
        keys.set(billKey(bill.billType, bill.billDate, bill.amountCents, bill.category, bill.note), true);
      }
      let outcome = await ImportService.parse(abilityContext(this.getUIContext()), RouteBox.importUri, keys);
      this.allDrafts = outcome.drafts;
      this.draftCount = outcome.drafts.length;
      this.skipped = outcome.skipped;
      this.duplicates = outcome.duplicates;
      this.warningText = joinWarnings(outcome.warnings);
      let shown: BillDraft[] = [];
      let count = outcome.drafts.length < 80 ? outcome.drafts.length : 80;
      for (let i = 0; i < count; i++) {
        shown.push(outcome.drafts[i]);
      }
      this.preview = shown;
      this.hiddenCount = outcome.drafts.length - count;
      this.phase = 'ready';
    } catch (err) {
      this.errorText = errorMessage(err, '读取表格失败');
      this.phase = 'error';
    }
  }

  private async confirm(): Promise<void> {
    if (this.saving || this.allDrafts.length === 0) {
      return;
    }
    this.saving = true;
    try {
      let count = await BillRepository.insertDrafts(this.allDrafts);
      let latest = this.allDrafts[0].billDate;
      for (let i = 1; i < this.allDrafts.length; i++) {
        if (this.allDrafts[i].billDate > latest) {
          latest = this.allDrafts[i].billDate;
        }
      }
      BillBus.focusMonth = latest.substring(0, 7);
      BillBus.notify();
      showToast(this.getUIContext(), '已导入 ' + count.toString() + ' 笔');
      NavHub.get().pop();
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '写入账本失败'));
    } finally {
      this.saving = false;
    }
  }
}
