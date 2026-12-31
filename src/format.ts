import type { Alert } from './domain'

const LOCALE = 'ar-EG-u-nu-latn' // drop "-u-nu-latn" to show ١٢٣ instead of 123
const whole = new Intl.NumberFormat(LOCALE, { maximumFractionDigits: 0 })
const exact = new Intl.NumberFormat(LOCALE, { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const compact = new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 })
const noon = (day: string) => new Date(`${day}T12:00:00`)

export const CURRENCY = 'ج.م'
export const num = (piastres: number) => (piastres % 100 ? exact : whole).format(piastres / 100).replace(/[\u200e\u200f\u061c]/g, '')
export const money = (piastres: number) => `\u2066${num(piastres)}\u2069 ${CURRENCY}`
export const short = (piastres: number) => compact.format(piastres / 100)
export const monthName = (month: string) => noon(`${month}-01`).toLocaleDateString(LOCALE, { month: 'long', year: 'numeric' })
export const monthShort = (month: string) => noon(`${month}-01`).toLocaleDateString(LOCALE, { month: 'short' })
export const dayName = (day: string) => noon(day).toLocaleDateString(LOCALE, { day: 'numeric', month: 'long' })
export const dayFull = (day: string) => noon(day).toLocaleDateString(LOCALE, { day: 'numeric', month: 'long', year: 'numeric' })

/** Arabic counts change form: يوم، يومين، 3 أيام، 11 يوم. */
const counted = (n: number, one: string, two: string, few: string, many: string) =>
  n === 1 ? one : n === 2 ? two : n >= 3 && n <= 10 ? `${n} ${few}` : `${n} ${many}`
export const daysText = (n: number) => counted(n, 'يوم', 'يومين', 'أيام', 'يوم')
export const installmentsText = (n: number) => counted(n, 'قسط واحد', 'قسطين', 'أقساط', 'قسط')

export const whenText = (days: number) => (days === 0 ? 'النهارده' : days === 1 ? 'بكرة' : days > 0 ? `بعد ${daysText(days)}` : `متأخر ${daysText(-days)}`)

export function alertText(a: Alert): string {
  if (a.level === 'over') return `مصاريفك الشهر ده عدّت دخلك بـ ${money(a.amount)}`
  const what = a.due!.kind === 'installment' ? `قسط ${a.title}` : a.due!.kind === 'borrowed' ? `سلفة عليك لـ ${a.title}` : `فلوس ليك عند ${a.title}`
  return `${what}: ${money(a.amount)}، ${whenText(a.days)}`
}
