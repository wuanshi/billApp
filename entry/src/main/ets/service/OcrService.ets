import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { textRecognition } from '@kit.CoreVisionKit';

export async function recognizeImage(uri: string): Promise<string> {
  if (uri.length === 0) {
    throw new Error('没有读取到图片');
  }
  let file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
  let source: image.ImageSource | undefined = undefined;
  let pixel: image.PixelMap | undefined = undefined;
  try {
    source = image.createImageSource(file.fd);
    let sample = 1;
    try {
      let info = await source.getImageInfo();
      let edge = info.size.width > info.size.height ? info.size.width : info.size.height;
      if (edge > 4000) {
        sample = 4;
      } else if (edge > 2000) {
        sample = 2;
      }
    } catch (err) {
      sample = 1;
    }
    let decoding: image.DecodingOptions = {
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888,
      editable: true,
      sampleSize: sample
    };
    pixel = await source.createPixelMap(decoding);
    let vision: textRecognition.VisionInfo = { pixelMap: pixel };
    let config: textRecognition.TextRecognitionConfiguration = {
      isDirectionDetectionSupported: true
    };
    let result = await textRecognition.recognizeText(vision, config);
    let text = result.value;
    if (text.trim().length === 0) {
      let lines: string[] = [];
      for (let i = 0; i < result.blocks.length; i++) {
        if (result.blocks[i].value.length > 0) {
          lines.push(result.blocks[i].value);
        }
      }
      text = lines.join('\n');
    }
    if (text.trim().length === 0) {
      throw new Error('没有识别到文字，请换一张更清晰的小票');
    }
    return text;
  } catch (err) {
    if (err instanceof Error && err.message.indexOf('没有识别到文字') >= 0) {
      throw err;
    }
    throw new Error('当前没有识别出文字。请确认图片清晰，或改用手动记账');
  } finally {
    if (pixel !== undefined) {
      await pixel.release();
    }
    if (source !== undefined) {
      await source.release();
    }
    await fileIo.close(file);
  }
}
