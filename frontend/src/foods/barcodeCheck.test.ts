import { it, expect } from "vitest"
import { barcodeError } from "./barcodeCheck"
it("accepts supported string GTINs without stripping leading zeros", () => {
  for (const code of ["01234565", "036000291452", "4006381333931", "04006381333931"])
    expect(barcodeError(code)).toBeUndefined()
  for (const code of ["", "00000000", "01234566", "123456789", "1234567x"])
    expect(barcodeError(code)).toBeTruthy()
})
