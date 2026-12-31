import { describe, expect, it } from 'vitest'
import * as d from './domain'

const state = (over: Partial<d.State> = {}): d.State => ({ ...d.emptyState(), ...over })
const inst = (over: Partial<d.Installment> = {}): d.Installment => ({
  id: 'i', name: 'تلاجة', amount: 100000, count: 6, firstDue: '2026-01-31', paidBefore: 0, payments: [], ...over,
})
const loan = (over: Partial<d.Loan> = {}): d.Loan => ({
  id: 'l', dir: 'borrowed', person: 'أحمد', amount: 500000, date: '2026-02-05', due: '2026-03-10', note: '', payments: [], ...over,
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
      income: 1000000, expenses: 200000, installments: 100000, out: 300000,
      loansIn: 510000, loansOut: 80000, left: 1130000,
    })
  })
  it('leaves other months and earlier paid installments out', () => {
    expect(d.monthSummary(s, '2026-01').out).toBe(0)
    expect(d.monthSummary(s, '2026-03').left).toBe(-999)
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
  const good = state({ txs: [tx('a', 'income', 100, '2026-02-01')], installments: [inst()], loans: [loan()] })
  it('accepts its own output', () => {
    expect(d.parseState(JSON.parse(JSON.stringify(good)))).toEqual(good)
  })
  it('refuses damaged data', () => {
    const bad: unknown[] = [
      null, {}, { ...good, version: 2 }, { ...good, txs: [{ ...good.txs[0], amount: 1.5 }] },
      { ...good, txs: [good.txs[0], good.txs[0]] }, { ...good, installments: [inst({ paidBefore: 7 })] },
      { ...good, loans: [loan({ payments: [{ amount: 500001, date: '2026-02-06' }] })] }, { ...good, loans: [loan({ due: 'x' })] },
    ]
    bad.forEach((b, i) => expect(d.parseState(b), String(i)).toBeNull())
  })
})
