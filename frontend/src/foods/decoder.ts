import {
  BarcodeFormat,
  BinaryBitmap,
  DecodeHintType,
  HybridBinarizer,
  MultiFormatReader,
  RGBLuminanceSource,
} from "@zxing/library"

export function decoder() {
  const reader = new MultiFormatReader()
  reader.setHints(
    new Map([
      [
        DecodeHintType.POSSIBLE_FORMATS,
        [BarcodeFormat.EAN_8, BarcodeFormat.EAN_13, BarcodeFormat.UPC_A, BarcodeFormat.ITF],
      ],
    ]),
  )
  const canvas = document.createElement("canvas")
  const context = canvas.getContext("2d", { willReadFrequently: true })
  if (!context) throw Error("Video processing unavailable")
  return async (video: HTMLVideoElement) => {
    if (!video.videoWidth || !video.videoHeight) return []
    const width = Math.min(1080, video.videoWidth)
    const height = Math.min(360, Math.round((video.videoHeight * width) / video.videoWidth))
    canvas.width = width
    canvas.height = height
    const sourceHeight = (height * video.videoWidth) / width
    context.drawImage(
      video,
      0,
      (video.videoHeight - sourceHeight) / 2,
      video.videoWidth,
      sourceHeight,
      0,
      0,
      width,
      height,
    )
    const rgba = context.getImageData(0, 0, width, height).data
    context.clearRect(0, 0, width, height)
    const luminance = new Uint8ClampedArray(width * height)
    for (let i = 0; i < luminance.length; i++) {
      const offset = i * 4
      luminance[i] = (rgba[offset]! + 2 * rgba[offset + 1]! + rgba[offset + 2]!) >> 2
    }
    try {
      const source = new RGBLuminanceSource(luminance, width, height)
      return [reader.decodeWithState(new BinaryBitmap(new HybridBinarizer(source))).getText()]
    } catch {
      return []
    } finally {
      reader.reset()
    }
  }
}
