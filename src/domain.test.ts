import { describe, expect, it } from 'vitest'
import * as d from './domain'

const state = (over: Partial<d.State> = {}): d.State => ({ ...d.emptyState(), ...over })
const inst = (over: Partial<d.Installment> = {}): d.Installment => ({
  id: 'i', name: 'تلاجة', amount: 100000, count: 6, firstDue: '2026-01-31', paidBefore: 0, payments: [], ...over,
})
const loan = (over: Partial<d.Loan> = {}): d.Loan => ({
  id: 'l', dir: 'borrowed', person: 'أحمد', karat: 0, amount: 500000, date: '2026-02-05', due: '2026-03-10', note: '', payments: [], ...over,
})
const tx = (id: string, type: d.TxType, amount: number, date: string, category = 'أخرى'): d.Tx => ({ id, type, amount, date, category, note: '' })

describe('amounts', () => {
  it('reads Latin and Arabic digits', () => {
    expect(d.parseAmount('1250.5')).toBe(125050)
    expect(d.parseAmount('١٢٥٠٫٥٠')).toBe(125050)
    expect(d.parseAmount('١٬٢٥٠')).toBe(125000)
    expect(d.parseAmount('19.99')).toBe(1999)
  })
  it('refuses unclear or non-positive text', () => {
    for (const s of ['', '0', '-5', '1,5', '1.234', '5 جنيه', '1e5', '.']) expect(d.parseAmount(s), s).toBeNull()
  })
  it('round-trips through the edit field', () => {
    for (const p of [5, 1999, 125050, 100000]) expect(d.parseAmount(d.amountToInput(p))).toBe(p)
  })
})

describe('dates', () => {
  it('keeps the original day after a short month', () => {
    expect([0, 1, 2, 3].map((n) => d.addMonths('2026-01-31', n))).toEqual(['2026-01-31', '2026-02-28', '2026-03-31', '2026-04-30'])
    expect(d.addMonths('2027-12-15', 2)).toBe('2028-02-15')
  })
  it('crosses years and daylight saving changes', () => {
    expect(d.shiftMonth('2026-01', -1)).toBe('2025-12')
    expect(d.daysBetween('2026-04-20', '2026-05-01')).toBe(11)
    expect(d.addDays('2026-12-31', 1)).toBe('2027-01-01')
  })
  it('rejects impossible days', () => {
    expect(d.isDay('2026-02-29')).toBe(false)
    expect(d.isDay('2028-02-29')).toBe(true)
  })
})

describe('monthly summary', () => {
  const s = state({
    txs: [tx('a', 'income', 1000000, '2026-02-01'), tx('b', 'expense', 200000, '2026-02-28'), tx('c', 'expense', 999, '2026-03-01')],
    installments: [inst({ paidBefore: 1, payments: [{ amount: 100000, date: '2026-02-27' }] })],
    loans: [
      loan({ payments: [{ amount: 50000, date: '2026-02-20' }] }),
      loan({ id: 'm', dir: 'lent', amount: 30000, payments: [{ amount: 10000, date: '2026-02-21' }] }),
    ],
  })
  it('adds up what moved in the month', () => {
    expect(d.monthSummary(s, '2026-02')).toEqual({
      income: 1000000, expenses: 200000, installments: 100000, borrowed: 500000, repaidToMe: 10000, lent: 30000, repaid: 50000,
      saved: 0, unsaved: 0, cashIn: 1510000, cashOut: 380000, left: 1130000,
    })
  })
  it('leaves other months and earlier paid installments out', () => {
    expect(d.monthSummary(s, '2026-01').cashOut).toBe(0)
    expect(d.monthSummary(s, '2026-03').left).toBe(-999)
  })
})

describe('gold', () => {
  const price = state({ goldPrice: 600000 })
  it('reads weights down to a milligram', () => {
    expect(d.parseGrams('٤٫٢٥')).toBe(4250)
    expect(d.parseGrams('0.001')).toBe(1)
    expect(d.parseGrams('1.0001')).toBeNull()
    expect(d.parseGrams(d.gramsToInput(8125))).toBe(8125)
  })
  it('values each karat from the 21 karat price', () => {
    expect(d.goldValue(price, 8000, 21)).toBe(4800000)
    expect(d.goldValue(price, 5000, 24)).toBe(3428600)
    expect(d.goldValue(price, 7000, 18)).toBe(3600000)
  })
  it('keeps gold loans out of the month money, but still reminds about them', () => {
    const s = state({ loans: [loan({ karat: 21, amount: 10000, payments: [{ amount: 4000, date: '2026-02-20' }] })] })
    expect(d.monthSummary(s, '2026-02').left).toBe(0)
    const dues = d.duesUntil(s, '2026-03-31')
    expect(dues).toMatchObject([{ amount: 6000, karat: 21 }])
    expect(d.owedTotal(dues)).toBe(0)
  })
})

describe('savings', () => {
  const s = state({
    goals: [{ id: 'g', name: 'المصيف', target: 0, opening: 70000, moves: [{ amount: 50000, date: '2026-02-03', dir: 'in' }, { amount: 20000, date: '2026-02-09', dir: 'out' }] }],
    gold: [
      { id: 'a', name: 'سبيكة', mg: 5000, karat: 24, date: '2026-02-10', paid: 300000, sold: null },
      { id: 'b', name: 'خاتم', mg: 3000, karat: 18, date: '2026-02-10', paid: 0, sold: { amount: 90000, date: '2026-03-01' } },
    ],
  })
  it('takes savings out of the month and brings withdrawals and sales back', () => {
    expect(d.monthSummary(s, '2026-02')).toMatchObject({ saved: 350000, unsaved: 20000, left: -330000 })
    expect(d.monthSummary(s, '2026-03').left).toBe(90000)
  })
  it('counts what was saved before the app only in the goal', () => {
    expect(d.goalSaved(s.goals[0])).toBe(100000)
    expect(d.ownedGold(s).map((g) => g.id)).toEqual(['a'])
  })
})

describe('recurring entries', () => {
  const rent: d.Recurring = { id: 'r', type: 'expense', amount: 450000, category: 'سكن وإيجار', note: '', start: '2026-01-31', done: 1 }
  it('writes each missed month once', () => {
    const s = d.applyRecurring(state({ recurring: [rent] }), '2026-04-01')
    expect(s.txs.map((t) => t.date)).toEqual(['2026-02-28', '2026-03-31'])
    expect(s.recurring[0].done).toBe(3)
    expect(d.applyRecurring(s, '2026-04-01')).toBe(s)
    expect(d.nextDate(s.recurring[0])).toBe('2026-04-30')
  })
  it('does not bring back an entry the user deleted', () => {
    const s = d.applyRecurring(state({ recurring: [rent] }), '2026-03-01')
    expect(d.applyRecurring({ ...s, txs: [] }, '2026-03-02').txs).toEqual([])
  })
})

describe('budgets', () => {
  it('compares spending with the limit and warns only when it is passed', () => {
    const s = state({ budgets: [{ category: 'أكل', amount: 100 }], txs: [tx('a', 'expense', 100, '2026-02-01', 'أكل')] })
    expect(d.budgetLines(s, '2026-02')).toEqual([{ category: 'أكل', amount: 100, spent: 100 }])
    expect(d.alerts(s, '2026-02-02')).toEqual([])
    s.txs.push(tx('b', 'expense', 1, '2026-02-02', 'أكل'))
    expect(d.alerts(s, '2026-02-02')).toMatchObject([{ level: 'budget', title: 'أكل', amount: 1 }])
  })
})

describe('dues and alerts', () => {
  it('lists each unpaid installment up to the date', () => {
    const dues = d.duesUntil(state({ installments: [inst({ paidBefore: 1 })] }), '2026-04-01')
    expect(dues.map((x) => x.date)).toEqual(['2026-02-28', '2026-03-31'])
  })
  it('drops finished installments and settled loans, and counts what is left of a loan', () => {
    expect(d.duesUntil(state({ installments: [inst({ paidBefore: 6 })], loans: [loan({ payments: [{ amount: 500000, date: '2026-02-06' }] })] }), '2030-01-01')).toEqual([])
    const part = d.duesUntil(state({ loans: [loan({ payments: [{ amount: 200000, date: '2026-02-06' }] })] }), '2026-03-10')
    expect(part[0].amount).toBe(300000)
  })
  it('does not count money owed to the user as an obligation', () => {
    expect(d.owedTotal(d.duesUntil(state({ loans: [loan({ dir: 'lent' })] }), '2026-12-31'))).toBe(0)
  })
  it('grades late, today and soon, inside the reminder window only', () => {
    const at = (today: string) => d.alerts(state({ loans: [loan()] }), today).map((a) => a.level)
    expect(at('2026-03-06')).toEqual([])
    expect(at('2026-03-07')).toEqual(['soon'])
    expect(at('2026-03-10')).toEqual(['today'])
    expect(at('2026-03-11')).toEqual(['late'])
  })
  it('warns when spending passes income', () => {
    const s = state({ txs: [tx('a', 'income', 100, '2026-02-01'), tx('b', 'expense', 150, '2026-02-02')] })
    expect(d.alerts(s, '2026-02-10')).toMatchObject([{ level: 'over', amount: 50 }])
  })
})

describe('saved data', () => {
  const good = state({ txs: [tx('a', 'income', 100, '2026-02-01')], installments: [inst()], loans: [loan()],
    recurring: [{ id: 'r', type: 'income', amount: 5, category: 'مرتب', note: '', start: '2026-02-01', done: 1 }],
    budgets: [{ category: 'أكل', amount: 5 }],
    goals: [{ id: 'g', name: 'x', target: 0, opening: 5, moves: [{ amount: 5, date: '2026-02-01', dir: 'out' }] }],
    gold: [{ id: 'o', name: 'x', mg: 1, karat: 21, date: '2026-02-01', paid: 0, sold: null }],
  })
  it('accepts its own output', () => {
    expect(d.parseState(JSON.parse(JSON.stringify(good)))).toEqual(good)
  })
  it('refuses damaged data', () => {
    const bad: unknown[] = [
      null, {}, { ...good, version: 2 }, { ...good, txs: [{ ...good.txs[0], amount: 1.5 }] },
      { ...good, txs: [good.txs[0], good.txs[0]] }, { ...good, installments: [inst({ paidBefore: 7 })] },
      { ...good, loans: [loan({ payments: [{ amount: 500001, date: '2026-02-06' }] })] }, { ...good, loans: [loan({ due: 'x' })] },
      { ...good, budgets: [good.budgets[0], good.budgets[0]] }, { ...good, gold: [{ ...good.gold[0], karat: 20 }] },
      { ...good, goals: [{ ...good.goals[0], opening: 4 }] },
    ]
    bad.forEach((b, i) => expect(d.parseState(b), String(i)).toBeNull())
  })
})
