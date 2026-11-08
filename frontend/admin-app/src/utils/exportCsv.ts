const FORMULA_PREFIXES = ['=', '+', '-', '@', '\t', '\r']

/**
 * Sanitizes a CSV cell against spreadsheet formula injection (CSV Injection / CWE-1236)
 * and escapes quotes according to RFC 4180.
 */
export function sanitizeCsvCell(value: unknown): string {
  if (value === null || value === undefined) return '""'
  let str = String(value)

  // Prefix formula-triggering characters with a single quote so Excel/Sheets treat as text
  const trimmedLeading = str.trimStart()
  if (
    trimmedLeading.length > 0 &&
    FORMULA_PREFIXES.some((prefix) => str.startsWith(prefix) || trimmedLeading.startsWith(prefix))
  ) {
    // Allow plain negative numbers (e.g., "-12.5") without mangling unless followed by non-digit formula chars
    if (!/^-\d+(\.\d+)?$/.test(trimmedLeading)) {
      str = `'${str}`
    }
  }

  return `"${str.replaceAll('"', '""')}"`
}

export function exportCsv(filename: string, rows: Record<string, unknown>[]) {
  if (!rows || rows.length === 0) return

  const headers = Object.keys(rows[0])
  const csvLines = [
    headers.map((h) => sanitizeCsvCell(h)).join(','),
    ...rows.map((row) =>
      headers.map((header) => sanitizeCsvCell(row[header] ?? '')).join(','),
    ),
  ]

  // Include UTF-8 BOM so Microsoft Excel renders LKR and international characters properly
  const csvContent = `\uFEFF${csvLines.join('\r\n')}`
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename.endsWith('.csv') ? filename : `${filename}.csv`
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  URL.revokeObjectURL(url)
}
