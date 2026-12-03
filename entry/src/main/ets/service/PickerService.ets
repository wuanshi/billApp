import { common } from '@kit.AbilityKit';
import { camera, cameraPicker } from '@kit.CameraKit';
import { fileUri, picker } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';

export function fileNameOf(uri: string): string {
  let name = '';
  try {
    name = new fileUri.FileUri(uri).name;
  } catch (err) {
    name = '';
  }
  if (name.length > 0) {
    return name;
  }
  let slash = uri.lastIndexOf('/');
  if (slash >= 0 && slash < uri.length - 1) {
    let tail = uri.substring(slash + 1);
    try {
      return decodeURIComponent(tail);
    } catch (err) {
      return tail;
    }
  }
  return '账单文件';
}

export async function pickDocument(context: common.UIAbilityContext): Promise<string> {
  let options = new picker.DocumentSelectOptions();
  options.maxSelectNumber = 1;
  options.fileSuffixFilters = ['账单表格|.csv,.txt,.xlsx,.xls'];
  let view = new picker.DocumentViewPicker(context);
  let uris = await view.select(options);
  if (uris.length === 0) {
    return '';
  }
  return uris[0];
}

export async function pickPhoto(): Promise<string> {
  let options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
  options.maxSelectNumber = 1;
  let view = new photoAccessHelper.PhotoViewPicker();
  let result = await view.select(options);
  if (result.photoUris.length === 0) {
    return '';
  }
  return result.photoUris[0];
}

export async function takePhoto(context: common.UIAbilityContext): Promise<string> {
  let profile: cameraPicker.PickerProfile = {
    cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
  };
  let result = await cameraPicker.pick(context, [cameraPicker.PickerMediaType.PHOTO], profile);
  if (result.resultCode !== 0 || result.resultUri.length === 0) {
    return '';
  }
  return result.resultUri;
}

export function abilityContext(ui: UIContext): common.UIAbilityContext {
  let host = ui.getHostContext();
  if (!host) {
    throw new Error('页面还没准备好');
  }
  return host as common.UIAbilityContext;
}
