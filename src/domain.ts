// All amounts are whole piastres (1 EGP = 100), so sums never drift.
// All dates are local calendar days written as YYYY-MM-DD.

export type TxType = 'income' | 'expense'
export interface Tx {
  id: string
  type: TxType
  amount: number
  date: string
  category: string
  note: string
}
export interface Payment {
  amount: number
  date: string
}
export interface Installment {
  id: string
  name: string
  amount: number // one monthly payment
  count: number
  firstDue: string
  paidBefore: number // already paid before the app was used, so in no month's totals
  payments: Payment[] // paid since, in due order
}
export type LoanDir = 'borrowed' | 'lent'
export interface Loan {
  id: string
  dir: LoanDir
  person: string
  amount: number
  date: string
  due: string // '' when open-ended
  note: string
  payments: Payment[]
}
export interface State {
  version: 1
  txs: Tx[]
  installments: Installment[]
  loans: Loan[]
  leadDays: number // how early to remind
}

export const emptyState = (): State => ({ version: 1, txs: [], installments: [], loans: [], leadDays: 3 })

export const EXPENSE_CATEGORIES = [
  'أكل وبقالة', 'مواصلات', 'سكن وإيجار', 'فواتير', 'موبايل ونت', 'صحة', 'تعليم', 'لبس', 'خروجات', 'هدايا ومناسبات', 'أخرى',
]
export const INCOME_SOURCES = ['مرتب', 'شغل حر', 'مشروع', 'إيجار', 'أرباح', 'أخرى']

export function categoriesFor(state: State, type: TxType): string[] {
  const base = type === 'income' ? INCOME_SOURCES : EXPENSE_CATEGORIES
  return [...new Set([...base, ...state.txs.filter((t) => t.type === type).map((t) => t.category)])]
}

// ---------- dates ----------
const pad = (n: number) => String(n).padStart(2, '0')
export const toDay = (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`
export const monthOf = (day: string) => day.slice(0, 7)

export function isDay(s: unknown): s is string {
  if (typeof s !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return false
  const [y, m, d] = s.split('-').map(Number)
  return m >= 1 && m <= 12 && d >= 1 && d <= new Date(y, m, 0).getDate()
}

/** Same day n months later; the 31st becomes the last day of a shorter month. */
export function addMonths(day: string, n: number): string {
  const [y, m, d] = day.split('-').map(Number)
  const first = new Date(y, m - 1 + n, 1)
  const last = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
  return toDay(new Date(first.getFullYear(), first.getMonth(), Math.min(d, last)))
}
export const shiftMonth = (month: string, n: number) => monthOf(addMonths(`${month}-01`, n))
export function monthEnd(month: string): string {
  const [y, m] = month.split('-').map(Number)
  return `${month}-${pad(new Date(y, m, 0).getDate())}`
}
export function addDays(day: string, n: number): string {
  const [y, m, d] = day.split('-').map(Number)
  return toDay(new Date(y, m - 1, d + n))
}
export function daysBetween(from: string, to: string): number {
  const utc = (s: string) => {
    const [y, m, d] = s.split('-').map(Number)
    return Date.UTC(y, m - 1, d)
  }
  return Math.round((utc(to) - utc(from)) / 86400000)
}

// ---------- money ----------
/** Reads Arabic or Latin digits. Returns piastres, or null when it is not a clear positive amount. */
export function parseAmount(text: string): number | null {
  const s = text
    .trim()
    .replace(/[٠-٩]/g, (c) => String(c.charCodeAt(0) - 0x660))
    .replace(/[۰-۹]/g, (c) => String(c.charCodeAt(0) - 0x6f0))
    .replace(/٬/g, ',')
    .replace(/٫/g, '.')
  // A comma is only accepted as a thousands separator, so "1,5" is refused rather than read as 15.
  if (!/^(\d+|\d{1,3}(,\d{3})+)(\.\d{1,2})?$/.test(s)) return null
  const value = Math.round(Number(s.replace(/,/g, '')) * 100)
  return value > 0 && value <= 1e13 ? value : null
}
export const amountToInput = (p: number) => (p % 100 ? (p / 100).toFixed(2) : String(p / 100))

const sum = (xs: { amount: number }[]) => xs.reduce((a, x) => a + x.amount, 0)

// ---------- installments ----------
export const paidCount = (i: Installment) => i.paidBefore + i.payments.length
export const dueDate = (i: Installment, index: number) => addMonths(i.firstDue, index)
export const installmentLeft = (i: Installment) => (i.count - paidCount(i)) * i.amount

// ---------- loans ----------
export const loanLeft = (l: Loan) => l.amount - sum(l.payments)

// ---------- monthly summary ----------
export interface Summary {
  income: number
  expenses: number
  installments: number
  loansIn: number // borrowed, plus repayments received
  loansOut: number // lent, plus repayments made
  out: number // expenses + installments
  left: number
}
export function monthSummary(state: State, month: string): Summary {
  const inMonth = <T extends { date: string }>(xs: T[]) => xs.filter((x) => monthOf(x.date) === month)
  const txs = inMonth(state.txs)
  const income = sum(txs.filter((t) => t.type === 'income'))
  const expenses = sum(txs.filter((t) => t.type === 'expense'))
  const installments = sum(state.installments.flatMap((i) => inMonth(i.payments)))
  let loansIn = 0
  let loansOut = 0
  for (const l of state.loans) {
    const principal = sum(inMonth([l]))
    const repaid = sum(inMonth(l.payments))
    loansIn += l.dir === 'borrowed' ? principal : repaid
    loansOut += l.dir === 'borrowed' ? repaid : principal
  }
  const out = expenses + installments
  return { income, expenses, installments, loansIn, loansOut, out, left: income - out + loansIn - loansOut }
}

export function byCategory(state: State, month: string): { category: string; amount: number }[] {
  const totals = new Map<string, number>()
  for (const t of state.txs)
    if (t.type === 'expense' && monthOf(t.date) === month) totals.set(t.category, (totals.get(t.category) ?? 0) + t.amount)
  return [...totals].map(([category, amount]) => ({ category, amount })).sort((a, b) => b.amount - a.amount)
}

// ---------- what is still due ----------
export interface Due {
  kind: 'installment' | 'borrowed' | 'lent'
  id: string
  title: string
  date: string
  amount: number
  index?: number
}
/** Everything unpaid with a due date up to and including `until`, oldest first. */
export function duesUntil(state: State, until: string): Due[] {
  const dues: Due[] = []
  for (const i of state.installments)
    for (let n = paidCount(i); n < i.count && dueDate(i, n) <= until; n++)
      dues.push({ kind: 'installment', id: i.id, title: i.name, date: dueDate(i, n), amount: i.amount, index: n })
  for (const l of state.loans)
    if (l.due && l.due <= until && loanLeft(l) > 0)
      dues.push({ kind: l.dir, id: l.id, title: l.person, date: l.due, amount: loanLeft(l) })
  return dues.sort((a, b) => a.date.localeCompare(b.date))
}
export const owedTotal = (dues: Due[]) => sum(dues.filter((d) => d.kind !== 'lent'))

// ---------- alerts ----------
export interface Alert {
  key: string // changes when the alert becomes more urgent, so it is announced again
  level: 'late' | 'today' | 'soon' | 'over'
  title: string
  amount: number
  days: number
  due?: Due
}
export function alerts(state: State, today: string): Alert[] {
  const list: Alert[] = duesUntil(state, addDays(today, state.leadDays)).map((due) => {
    const days = daysBetween(today, due.date)
    const level = days < 0 ? 'late' : days === 0 ? 'today' : 'soon'
    return { key: `${due.kind}:${due.id}:${due.date}:${level}`, level, title: due.title, amount: due.amount, days, due }
  })
  const s = monthSummary(state, monthOf(today))
  if (s.income > 0 && s.out > s.income)
    list.push({ key: `over:${monthOf(today)}`, level: 'over', title: '', amount: s.out - s.income, days: 0 })
  return list
}

// ---------- reading saved data and backups ----------
type Rec = Record<string, unknown>
const isRec = (x: unknown): x is Rec => typeof x === 'object' && x !== null && !Array.isArray(x)
const isStr = (x: unknown): x is string => typeof x === 'string'
const isId = (x: unknown) => isStr(x) && x !== ''
const isMoney = (x: unknown) => Number.isSafeInteger(x) && (x as number) > 0
const isCount = (x: unknown, max: number) => Number.isInteger(x) && (x as number) >= 0 && (x as number) <= max
const arePayments = (x: unknown) => Array.isArray(x) && x.every((p) => isRec(p) && isMoney(p.amount) && isDay(p.date))
const allOf = (x: unknown, ok: (r: Rec) => boolean) =>
  Array.isArray(x) && x.every((r) => isRec(r) && isId(r.id) && ok(r)) && new Set(x.map((r) => r.id)).size === x.length

/** Returns the state only if every record is sound; never a partly read one. */
export function parseState(x: unknown): State | null {
  if (!isRec(x) || x.version !== 1 || !isCount(x.leadDays, 30)) return null
  const ok =
    allOf(x.txs, (t) => (t.type === 'income' || t.type === 'expense') && isMoney(t.amount) && isDay(t.date) && isId(t.category) && isStr(t.note)) &&
    allOf(
      x.installments,
      (i) =>
        isId(i.name) && isMoney(i.amount) && isCount(i.count, MAX_INSTALLMENTS) && isDay(i.firstDue) &&
        isCount(i.paidBefore, MAX_INSTALLMENTS) && arePayments(i.payments) &&
        paidCount(i as unknown as Installment) <= (i.count as number),
    ) &&
    allOf(
      x.loans,
      (l) =>
        (l.dir === 'borrowed' || l.dir === 'lent') && isId(l.person) && isMoney(l.amount) && isDay(l.date) &&
        (l.due === '' || isDay(l.due)) && isStr(l.note) && arePayments(l.payments) && loanLeft(l as unknown as Loan) >= 0,
    )
  return ok ? (x as unknown as State) : null
}
export const MAX_INSTALLMENTS = 480
