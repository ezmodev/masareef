import type { Alert, Karat } from './domain'

const LOCALE = 'ar-EG-u-nu-latn' // drop "-u-nu-latn" to show ١٢٣ instead of 123
const whole = new Intl.NumberFormat(LOCALE, { maximumFractionDigits: 0 })
const exact = new Intl.NumberFormat(LOCALE, { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const noon = (day: string) => new Date(`${day}T12:00:00`)

export const CURRENCY = 'ج.م'
export const num = (piastres: number) => (piastres % 100 ? exact : whole).format(piastres / 100).replace(/[\u200e\u200f\u061c]/g, '')
export const money = (piastres: number) => `\u2066${num(piastres)}\u2069 ${CURRENCY}`
const weight = new Intl.NumberFormat('en', { maximumFractionDigits: 3 })
export const gramsNum = (mg: number) => weight.format(mg / 1000)
export const grams = (mg: number) => `\u2066${gramsNum(mg)}\u2069 جم`
/** Money, or a weight when the amount belongs to a gold loan. */
export const amountText = (amount: number, karat: Karat | 0) => (karat ? grams(amount) : money(amount))
export const monthName = (month: string) => noon(`${month}-01`).toLocaleDateString(LOCALE, { month: 'long', year: 'numeric' })
export const dayName = (day: string) => noon(day).toLocaleDateString(LOCALE, { day: 'numeric', month: 'long' })
export const dayFull = (day: string) => noon(day).toLocaleDateString(LOCALE, { day: 'numeric', month: 'long', year: 'numeric' })

/** Arabic counts change form: يوم، يومين، 3 أيام، 11 يوم. */
const counted = (n: number, one: string, two: string, few: string, many: string) =>
  n === 1 ? one : n === 2 ? two : n >= 3 && n <= 10 ? `${n} ${few}` : `${n} ${many}`
export const daysText = (n: number) => counted(n, 'يوم', 'يومين', 'أيام', 'يوم')
export const installmentsText = (n: number) => counted(n, 'قسط واحد', 'قسطين', 'أقساط', 'قسط')

export const whenText = (days: number) => (days === 0 ? 'النهارده' : days === 1 ? 'بكرة' : days > 0 ? `بعد ${daysText(days)}` : `متأخر ${daysText(-days)}`)

export function alertText(a: Alert): { title: string; detail: string } {
  if (a.level === 'over') return { title: 'الخارج عدّى الداخل', detail: `بـ ${money(a.amount)} الشهر ده` }
  if (a.level === 'budget') return { title: `${a.title}: عدّيت الميزانية`, detail: `بـ ${money(a.amount)} الشهر ده` }
  const due = a.due!
  const what = due.kind === 'installment' ? `قسط ${a.title}` : due.kind === 'borrowed' ? `سلفة ${a.title}` : `ليك عند ${a.title}`
  return { title: `${what} ${whenText(a.days)}`, detail: `${amountText(a.amount, due.karat)}، ${dayName(due.date)}` }
}
