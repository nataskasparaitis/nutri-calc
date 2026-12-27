// Input is a bounded, single-frame PNG from Catalog::PhotoDecoder.
const fs = require("node:fs")
const path = require("node:path")
const zxing = require("@zxing/library")
const { PNG } = require("pngjs")
const { createWorker, OEM, PSM } = require("tesseract.js")

function barcode(image) {
  const { width, height, data } = PNG.sync.read(image)
  const gray = new Uint8ClampedArray(width * height)
  for (let i = 0; i < gray.length; i++) {
    gray[i] = (data[i * 4] + 2 * data[i * 4 + 1] + data[i * 4 + 2]) / 4
  }
  const pixels = new zxing.RGBLuminanceSource(gray, width, height)
  const bitmap = new zxing.BinaryBitmap(new zxing.HybridBinarizer(pixels))
  const formats = zxing.BarcodeFormat
  const hints = new Map([
    [zxing.DecodeHintType.POSSIBLE_FORMATS, [formats.EAN_13, formats.EAN_8, formats.UPC_A]],
    [zxing.DecodeHintType.TRY_HARDER, true],
  ])
  try {
    return new zxing.MultiFormatOneDReader(hints).decode(bitmap, hints).getText()
  } catch (error) {
    if (error instanceof zxing.NotFoundException) return null
    throw error
  }
}

async function scan(image) {
  const code = barcode(image)
  const langPath = fs.mkdtempSync(path.join(require("node:os").tmpdir(), "nutri-ocr-"))
  let worker
  try {
    for (const lang of ["lit", "eng"]) {
      const file = lang + ".traineddata.gz"
      const root = path.dirname(require.resolve("@tesseract.js-data/" + lang))
      fs.copyFileSync(path.join(root, "4.0.0_best_int", file), path.join(langPath, file))
    }
    worker = await createWorker("lit+eng", OEM.LSTM_ONLY, { langPath, cacheMethod: "none" })
    await worker.setParameters({ tessedit_pageseg_mode: PSM.SINGLE_BLOCK })
    const { data } = await worker.recognize(image)
    return { barcode: code, text: data.text.slice(0, 12000) }
  } finally {
    await worker?.terminate()
    for (const file of ["eng.traineddata.gz", "lit.traineddata.gz"]) {
      fs.rmSync(path.join(langPath, file), { force: true })
    }
    fs.rmdirSync(langPath)
  }
}

if (require.main === module) {
  setTimeout(() => process.exit(1), 30000).unref()
  scan(fs.readFileSync(0)).then(
    result => process.stdout.write(JSON.stringify(result)),
    error => { console.error(error.message); process.exitCode = 1 },
  )
}

module.exports = { barcode, scan }
