import { centsToInput, parseAmount } from '../common/Format';
import { parseReceipt } from '../common/ReceiptParser';
import { errorMessage, isCancel, showToast } from '../common/UiKit';
import { BillForm, PageHeader } from '../components/BillForm';
import { BillRepository } from '../data/BillRepository';
import { BillBus, BillKind, BillRecord, BillSource, NavHub } from '../model/BillModels';
import { recognizeImage } from '../service/OcrService';
import { abilityContext, pickPhoto, takePhoto } from '../service/PickerService';

@Component
export struct OcrPage {
  @State phase: string = 'choose';
  @State imageUri: string = '';
  @State rawText: string = '';
  @State showRaw: boolean = false;
  @State errorText: string = '';
  @State hint: string = '';
  @State billType: string = BillKind.EXPENSE;
  @State amountText: string = '';
  @State category: string = '餐饮';
  @State note: string = '';
  @State billDate: string = '';
  @State busy: boolean = false;
  @State saving: boolean = false;

  build() {
    NavDestination() {
      Column() {
        PageHeader({
          title: '识别小票',
          onBack: (): void => {
            NavHub.get().pop();
          }
        })
        if (this.phase === 'choose') {
          this.chooser('拍下收款小票，或从相册选一张。识别后可以改金额再入账。')
        } else if (this.phase === 'loading') {
          Column() {
            LoadingProgress()
              .width(36)
              .height(36)
              .color($r('app.color.ink'))
            Text('正在识别小票上的文字')
              .fontSize(14)
              .fontColor($r('app.color.muted'))
              .margin({ top: 12 })
          }
          .width('100%')
          .padding({ top: 48 })
          .alignItems(HorizontalAlign.Center)
        } else if (this.phase === 'error') {
          Scroll() {
            Column() {
              if (this.imageUri.length > 0) {
                this.preview()
              }
              Text(this.errorText)
                .fontSize(14)
                .fontColor($r('app.color.expense'))
                .margin({ top: 16 })
              this.chooser('可以重拍一张，或改成手动记账。')
            }
            .width('100%')
            .padding({ left: 20, right: 20, bottom: 24 })
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        } else {
          Scroll() {
            Column() {
              this.preview()
              Text(this.hint)
                .fontSize(13)
                .fontColor($r('app.color.muted'))
                .margin({ top: 12, bottom: 8 })
              BillForm({
                billType: $billType,
                amountText: $amountText,
                category: $category,
                billDate: $billDate,
                note: $note
              })
              Text(this.showRaw ? '收起识别原文' : '查看识别原文')
                .fontSize(13)
                .fontColor($r('app.color.muted'))
                .margin({ top: 16 })
                .onClick(() => {
                  this.showRaw = !this.showRaw;
                })
              if (this.showRaw) {
                Text(this.rawText)
                  .fontSize(12)
                  .fontColor($r('app.color.ink'))
                  .width('100%')
                  .margin({ top: 8 })
              }
              Button(this.saving ? '正在保存' : '保存到账本')
                .width('100%')
                .height(50)
                .margin({ top: 20 })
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
              Text('重新选择图片')
                .fontSize(14)
                .fontColor($r('app.color.muted'))
                .margin({ top: 14 })
                .onClick(() => {
                  this.reset();
                })
            }
            .width('100%')
            .padding({ left: 20, right: 20, bottom: 28 })
            .alignItems(HorizontalAlign.Start)
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_bg'))
  }

  @Builder
  preview() {
    Image(this.imageUri)
      .width('100%')
      .height(200)
      .objectFit(ImageFit.Contain)
      .borderRadius(16)
      .backgroundColor($r('app.color.card'))
  }

  @Builder
  chooser(detail: string) {
    Column() {
      Text(detail)
        .fontSize(14)
        .fontColor($r('app.color.muted'))
        .width('100%')
      Row({ space: 10 }) {
        Button('拍照')
          .layoutWeight(1)
          .height(48)
          .type(ButtonType.Normal)
          .fontSize(15)
          .backgroundColor($r('app.color.ink'))
          .fontColor($r('app.color.page_bg'))
          .borderRadius(14)
          .enabled(!this.busy)
          .onClick(() => {
            this.fromCamera();
          })
        Button('从相册选择')
          .layoutWeight(1)
          .height(48)
          .type(ButtonType.Normal)
          .fontSize(15)
          .backgroundColor($r('app.color.card'))
          .fontColor($r('app.color.ink'))
          .borderRadius(14)
          .border({ width: 1, color: $r('app.color.line') })
          .enabled(!this.busy)
          .onClick(() => {
            this.fromAlbum();
          })
      }
      .width('100%')
      .margin({ top: 16 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16 })
    .alignItems(HorizontalAlign.Start)
  }

  private reset(): void {
    this.phase = 'choose';
    this.imageUri = '';
    this.rawText = '';
    this.showRaw = false;
    this.errorText = '';
    this.hint = '';
  }

  private async fromCamera(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      let uri = await takePhoto(abilityContext(this.getUIContext()));
      if (uri.length === 0) {
        return;
      }
      await this.runOcr(uri);
    } catch (err) {
      if (!isCancel(err)) {
        this.errorText = '没有打开相机';
        this.phase = 'error';
      }
    } finally {
      this.busy = false;
    }
  }

  private async fromAlbum(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      let uri = await pickPhoto();
      if (uri.length === 0) {
        return;
      }
      await this.runOcr(uri);
    } catch (err) {
      if (!isCancel(err)) {
        this.errorText = '没有打开相册';
        this.phase = 'error';
      }
    } finally {
      this.busy = false;
    }
  }

  private async runOcr(uri: string): Promise<void> {
    this.imageUri = uri;
    this.phase = 'loading';
    this.errorText = '';
    try {
      let text = await recognizeImage(uri);
      let parsed = parseReceipt(text);
      this.rawText = parsed.rawText;
      this.billType = parsed.billType;
      this.amountText = centsToInput(parsed.amountCents);
      this.category = parsed.category;
      this.billDate = parsed.billDate;
      this.note = parsed.note;
      this.hint = parsed.amountCents > 0 ? '请核对金额、分类和日期' : '没有把握识别金额，请对照原文填写';
      this.phase = 'edit';
    } catch (err) {
      this.errorText = errorMessage(err, '识别失败');
      this.phase = 'error';
    }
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
    if (this.billDate.length < 10 || this.category.length === 0) {
      showToast(this.getUIContext(), '请补全分类和日期');
      return;
    }
    this.saving = true;
    try {
      let record = new BillRecord();
      record.billType = this.billType;
      record.amountCents = Math.abs(amount.cents);
      record.category = this.category;
      record.note = this.note.length > 300 ? this.note.substring(0, 300) : this.note;
      record.billDate = this.billDate;
      record.source = BillSource.OCR;
      await BillRepository.save(record);
      BillBus.focusMonth = this.billDate.substring(0, 7);
      BillBus.notify();
      showToast(this.getUIContext(), '已记入账本');
      NavHub.get().pop();
    } catch (err) {
      showToast(this.getUIContext(), errorMessage(err, '保存失败'));
    } finally {
      this.saving = false;
    }
  }
}
