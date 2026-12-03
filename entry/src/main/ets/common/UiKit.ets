import { BusinessError } from '@kit.BasicServicesKit';

export function isCancel(err: Object): boolean {
  let business = err as BusinessError;
  if (business.code === 13900042) {
    return true;
  }
  if (err instanceof Error) {
    let message = err.message.toLowerCase();
    if (message.indexOf('cancel') >= 0) {
      return true;
    }
  }
  return false;
}

export function errorMessage(err: Object, fallback: string): string {
  if (err instanceof Error && err.message.length > 0) {
    return err.message;
  }
  return fallback;
}

export function showToast(ui: UIContext, message: string): void {
  ui.getPromptAction().showToast({ message: message, duration: 2200 });
}
