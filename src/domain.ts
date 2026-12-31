// Money is whole piastres (1 EGP = 100) and gold is whole milligrams, so sums never drift.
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
export const KARATS = [24, 22, 21, 18] as const
export type Karat = (typeof KARATS)[number]
export interface Loan {
  id: string
  dir: LoanDir
  person: string
  karat: Karat | 0 // 0 = a money loan; otherwise the loan and its payments are milligrams of gold
  amount: number
  date: string
  due: string // '' when open-ended
  note: string
  payments: Payment[]
}
/** Written into the transactions by itself every month, on the same day as `start`. */
export interface Recurring {
  id: string
  type: TxType
  amount: number
  category: string
  note: string
  start: string
  done: number // how many months were already written, so a deleted entry does not come back
}
export interface Budget {
  category: string
  amount: number
}
export interface GoalMove extends Payment {
  dir: 'in' | 'out'
}
export interface Goal {
  id: string
  name: string
  target: number // 0 = no target
  opening: number // saved before the app was used, so in no month's totals
  moves: GoalMove[]
}
export interface GoldItem {
  id: string
  name: string
  mg: number
  karat: Karat
  date: string
  paid: number // 0 = already owned or a gift, so in no month's totals
  sold: Payment | null
}
export interface State {
  version: 1
  txs: Tx[]
  recurring: Recurring[]
  budgets: Budget[]
  goals: Goal[]
  gold: GoldItem[]
  goldPrice: number // one gram of 21 karat, 0 until the user enters it
  goldPriceDate: string
  installments: Installment[]
  loans: Loan[]
  leadDays: number // how early to remind
}

export const emptyState = (): State => ({
  version: 1, txs: [], recurring: [], budgets: [], goals: [], gold: [], goldPrice: 0, goldPriceDate: '',
  installments: [], loans: [], leadDays: 3,
})

export const EXPENSE_CATEGORIES = [
  'أكل وبقالة', 'مواصلات', 'سكن وإيجار', 'فواتير', 'موبايل ونت', 'صحة', 'تعليم', 'لبس', 'خروجات', 'هدايا ومناسبات', 'أخرى',
]
export const INCOME_SOURCES = ['مرتب', 'شغل حر', 'مشروع', 'إيجار', 'أرباح', 'أخرى']

export function categoriesFor(state: State, type: TxType): string[] {
  const base = type === 'income' ? INCOME_SOURCES : EXPENSE_CATEGORIES
  const used = [...state.txs, ...state.recurring].filter((t) => t.type === type).map((t) => t.category)
  return [...new Set([...base, ...(type === 'expense' ? state.budgets.map((b) => b.category) : []), ...used])]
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
/** Reads Arabic or Latin digits. Returns a whole number of the smallest unit, or null when the text is not a clear positive number. */
function parseUnits(text: string, decimals: number): number | null {
  const s = text
    .trim()
    .replace(/[٠-٩]/g, (c) => String(c.charCodeAt(0) - 0x660))
    .replace(/[۰-۹]/g, (c) => String(c.charCodeAt(0) - 0x6f0))
    .replace(/٬/g, ',')
    .replace(/٫/g, '.')
  // A comma is only accepted as a thousands separator, so "1,5" is refused rather than read as 15.
  const m = /^(\d+|\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$/.exec(s)
  if (!m || (m[2]?.length ?? 0) > decimals) return null
  const value = Math.round(Number(s.replace(/,/g, '')) * 10 ** decimals)
  return value > 0 && value <= 1e13 ? value : null
}
export const parseAmount = (text: string) => parseUnits(text, 2)
export const parseGrams = (text: string) => parseUnits(text, 3)
export const gramsToInput = (mg: number) => String(mg / 1000)
export const amountToInput = (p: number) => (p % 100 ? (p / 100).toFixed(2) : String(p / 100))

const sum = (xs: { amount: number }[]) => xs.reduce((a, x) => a + x.amount, 0)

// ---------- installments ----------
export const paidCount = (i: Installment) => i.paidBefore + i.payments.length
export const dueDate = (i: Installment, index: number) => addMonths(i.firstDue, index)
export const installmentLeft = (i: Installment) => (i.count - paidCount(i)) * i.amount

// ---------- gold ----------
/** Estimated value, to the nearest pound, from the price of a 21 karat gram. */
export const goldValue = (state: State, mg: number, karat: Karat) => Math.round((mg * state.goldPrice * karat) / 21 / 1000 / 100) * 100
export const ownedGold = (state: State) => state.gold.filter((g) => !g.sold)

// ---------- savings ----------
export const goalSaved = (g: Goal) => g.opening + g.moves.reduce((a, m) => a + (m.dir === 'in' ? m.amount : -m.amount), 0)

// ---------- recurring ----------
/** Writes every recurring entry that has come due. Returns the same state when there is nothing to add. */
export function applyRecurring(state: State, today: string): State {
  const added: Tx[] = []
  const recurring = state.recurring.map((r) => {
    let done = r.done
    for (let date = addMonths(r.start, done); date <= today; date = addMonths(r.start, ++done)) {
      const id = `${r.id}-${date}`
      if (!state.txs.some((t) => t.id === id)) added.push({ id, type: r.type, amount: r.amount, date, category: r.category, note: r.note })
    }
    return done === r.done ? r : { ...r, done }
  })
  return recurring.every((r, i) => r === state.recurring[i]) ? state : { ...state, recurring, txs: [...state.txs, ...added] }
}
export const nextDate = (r: Recurring) => addMonths(r.start, r.done)

// ---------- budgets ----------
export interface BudgetLine extends Budget {
  spent: number
}
export function budgetLines(state: State, month: string): BudgetLine[] {
  const spent = new Map(byCategory(state, month).map((c) => [c.category, c.amount]))
  return state.budgets.map((b) => ({ ...b, spent: spent.get(b.category) ?? 0 }))
}

// ---------- loans ----------
export const loanLeft = (l: Loan) => l.amount - sum(l.payments)

// ---------- monthly summary ----------
export interface Summary {
  income: number
  expenses: number
  installments: number
  borrowed: number
  repaidToMe: number
  lent: number
  repaid: number
  saved: number // put into goals or spent on gold
  unsaved: number // taken out of goals or got for gold
  cashIn: number
  cashOut: number
  left: number
}
/** Money that moved in the month. Gold loans are weights, not money, so they are left out. */
export function monthSummary(state: State, month: string): Summary {
  const inMonth = <T extends { date: string }>(xs: T[]) => xs.filter((x) => monthOf(x.date) === month)
  const txs = inMonth(state.txs)
  const income = sum(txs.filter((t) => t.type === 'income'))
  const expenses = sum(txs.filter((t) => t.type === 'expense'))
  const installments = sum(state.installments.flatMap((i) => inMonth(i.payments)))
  const loans = (dir: LoanDir) => state.loans.filter((l) => !l.karat && l.dir === dir)
  const repayments = (dir: LoanDir) => sum(loans(dir).flatMap((l) => inMonth(l.payments)))
  const borrowed = sum(inMonth(loans('borrowed')))
  const lent = sum(inMonth(loans('lent')))
  const repaid = repayments('borrowed')
  const repaidToMe = repayments('lent')
  const moves = inMonth(state.goals.flatMap((g) => g.moves))
  const saved = sum(moves.filter((m) => m.dir === 'in')) + inMonth(state.gold).reduce((a, g) => a + g.paid, 0)
  const unsaved = sum(moves.filter((m) => m.dir === 'out')) + sum(inMonth(state.gold.flatMap((g) => g.sold ?? [])))
  const cashIn = income + borrowed + repaidToMe + unsaved
  const cashOut = expenses + installments + lent + repaid + saved
  return { income, expenses, installments, borrowed, repaidToMe, lent, repaid, saved, unsaved, cashIn, cashOut, left: cashIn - cashOut }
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
  amount: number // milligrams when karat is set
  karat: Karat | 0
}
/** Everything unpaid with a due date up to and including `until`, oldest first. */
export function duesUntil(state: State, until: string): Due[] {
  const dues: Due[] = []
  for (const i of state.installments)
    for (let n = paidCount(i); n < i.count && dueDate(i, n) <= until; n++)
      dues.push({ kind: 'installment', id: i.id, title: i.name, date: dueDate(i, n), amount: i.amount, karat: 0 })
  for (const l of state.loans)
    if (l.due && l.due <= until && loanLeft(l) > 0)
      dues.push({ kind: l.dir, id: l.id, title: l.person, date: l.due, amount: loanLeft(l), karat: l.karat })
  return dues.sort((a, b) => a.date.localeCompare(b.date))
}
export const owedTotal = (dues: Due[]) => sum(dues.filter((d) => d.kind !== 'lent' && !d.karat))

// ---------- alerts ----------
export interface Alert {
  key: string // changes when the alert becomes more urgent, so it is announced again
  level: 'late' | 'today' | 'soon' | 'budget' | 'over'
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
  const month = monthOf(today)
  for (const b of budgetLines(state, month))
    if (b.spent > b.amount) list.push({ key: `budget:${b.category}:${month}`, level: 'budget', title: b.category, amount: b.spent - b.amount, days: 0 })
  const s = monthSummary(state, month)
  if (s.income > 0 && s.left < 0) list.push({ key: `over:${month}`, level: 'over', title: '', amount: -s.left, days: 0 })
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
const isTx = (t: Rec) => (t.type === 'income' || t.type === 'expense') && isMoney(t.amount) && isId(t.category) && isStr(t.note)
const isKarat = (x: unknown) => KARATS.includes(x as Karat)
const isWhole = (x: unknown) => Number.isSafeInteger(x) && (x as number) >= 0
const allOf = (x: unknown, ok: (r: Rec) => boolean) =>
  Array.isArray(x) && x.every((r) => isRec(r) && isId(r.id) && ok(r)) && new Set(x.map((r) => r.id)).size === x.length

/** Returns the state only if every record is sound; never a partly read one. */
export function parseState(x: unknown): State | null {
  if (!isRec(x) || x.version !== 1 || !isCount(x.leadDays, 30)) return null
  const ok =
    allOf(x.txs, (t) => isTx(t) && isDay(t.date)) &&
    allOf(x.recurring, (r) => isTx(r) && isDay(r.start) && isWhole(r.done)) &&
    Array.isArray(x.budgets) && x.budgets.every((b) => isRec(b) && isId(b.category) && isMoney(b.amount)) &&
    new Set(x.budgets.map((b) => b.category)).size === x.budgets.length &&
    allOf(
      x.goals,
      (g) =>
        isId(g.name) && isWhole(g.target) && isWhole(g.opening) && arePayments(g.moves) &&
        (g.moves as Rec[]).every((m) => m.dir === 'in' || m.dir === 'out') && goalSaved(g as unknown as Goal) >= 0,
    ) &&
    allOf(x.gold, (g) => isId(g.name) && isMoney(g.mg) && isKarat(g.karat) && isDay(g.date) && isWhole(g.paid) && (g.sold === null || arePayments([g.sold]))) &&
    isWhole(x.goldPrice) && (x.goldPriceDate === '' || isDay(x.goldPriceDate)) &&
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
        (l.dir === 'borrowed' || l.dir === 'lent') && isId(l.person) && (l.karat === 0 || isKarat(l.karat)) && isMoney(l.amount) && isDay(l.date) &&
        (l.due === '' || isDay(l.due)) && isStr(l.note) && arePayments(l.payments) && loanLeft(l as unknown as Loan) >= 0,
    )
  return ok ? (x as unknown as State) : null
}
export const MAX_INSTALLMENTS = 480
