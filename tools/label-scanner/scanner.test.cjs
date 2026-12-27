const test = require("node:test")
const assert = require("node:assert/strict")
const { PNG } = require("pngjs")
const { barcode, scan } = require("./scanner.cjs")

// EAN-13 4006381333931 with a quiet zone on both sides.
function fixture() {
  const bits = "101" + "0001101" + "0100111" + "0101111" + "0111101" + "0001001" + "0110011"
    + "01010" + "1000010" + "1000010" + "1000010" + "1110100" + "1000010" + "1100110" + "101"
  const image = new PNG({ width: 480, height: 170 })
  image.data.fill(255)
  for (let y = 10; y < 160; y++) {
    for (let x = 0; x < bits.length * 4; x++) {
      const i = (480 * y + x + 50) * 4
      if (bits[Math.floor(x / 4)] === "1") image.data.fill(0, i, i + 3)
    }
  }
  return PNG.sync.write(image)
}

test("decodes a printed trade barcode", () => {
  assert.equal(barcode(fixture()), "4006381333931")
})

test("loads both local OCR models and leaves blank images empty", async () => {
  const blank = new PNG({ width: 300, height: 150 })
  blank.data.fill(255)
  const result = await scan(PNG.sync.write(blank))
  assert.equal(result.barcode, null)
  assert.equal(result.text.trim(), "")
})
