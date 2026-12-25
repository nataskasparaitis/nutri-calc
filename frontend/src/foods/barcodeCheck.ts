export function barcodeError(value: string) {
  if (!/^(?:\d{8}|\d{12,14})$/.test(value)) return "Enter 8, 12, 13 or 14 digits."
  const sum = [...value].reverse().reduce((n, c, i) => n + Number(c) * (i % 2 ? 3 : 1), 0)
  if (!sum || sum % 10 !== 0)
    return "The check digit does not match. Check all digits on the package."
}
