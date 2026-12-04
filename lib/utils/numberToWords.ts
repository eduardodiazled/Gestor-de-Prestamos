import writtenNumber from 'written-number'

/** Spanish amount in words for promissory notes. */
export function numberToSpanish(n: number): string {
    const value = Math.floor(Math.abs(Number(n) || 0))
    if (value === 0) return 'CERO PESOS MONEDA CORRIENTE'
    const words = writtenNumber(value, { lang: 'es' })
    return `${String(words).toUpperCase()} PESOS MONEDA CORRIENTE`
}
