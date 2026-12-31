import { addDays, addMonths, emptyState, monthOf, shiftMonth, type State, type Tx, type TxType } from './domain'

/** Made-up data for the preview build, always dated around today. */
export function sampleState(today: string): State {
  const txs: Tx[] = []
  const add = (type: TxType, egp: number, date: string, category: string, note = '') => {
    if (date <= today) txs.push({ id: `s${txs.length}`, type, amount: egp * 100, date, category, note })
  }
  for (let back = 5; back >= 0; back--) {
    const m = shiftMonth(monthOf(today), -back)
    const w = [0, 350, -200, 600, 150, -300][back]
    add('income', 18000, `${m}-01`, 'مرتب')
    if (back % 2 === 0) add('income', 3500, `${m}-12`, 'شغل حر', 'تصميم لوجو')
    add('expense', 4500, `${m}-02`, 'سكن وإيجار')
    add('expense', 2300 + w, `${m}-05`, 'أكل وبقالة', 'مشتريات الشهر')
    add('expense', 640, `${m}-06`, 'فواتير', 'كهربا وغاز')
    add('expense', 390, `${m}-07`, 'موبايل ونت')
    add('expense', 900 + w, `${m}-10`, 'مواصلات')
    add('expense', 750, `${m}-15`, 'خروجات')
    add('expense', 1450 + w, `${m}-18`, 'أكل وبقالة')
    if (back === 1 || back === 4) add('expense', 1600, `${m}-20`, 'لبس')
    if (back === 0 || back === 3) add('expense', 850, `${m}-09`, 'صحة', 'كشف وعلاج')
  }
  const next = addDays(today, 2)
  const later = addDays(today, 12)
  return {
    ...emptyState(),
    txs,
    recurring: [
      { id: 'r1', type: 'income', amount: 1800000, category: 'مرتب', note: '', start: `${monthOf(today)}-01`, done: 1 },
      { id: 'r2', type: 'expense', amount: 450000, category: 'سكن وإيجار', note: '', start: `${shiftMonth(monthOf(today), -1)}-02`, done: `${monthOf(today)}-02` <= today ? 2 : 1 },
    ],
    budgets: [
      { category: 'سكن وإيجار', amount: 450000 }, { category: 'أكل وبقالة', amount: 500000 }, { category: 'مواصلات', amount: 150000 },
      { category: 'فواتير', amount: 80000 }, { category: 'خروجات', amount: 60000 },
    ],
    goals: [
      { id: 'g1', name: 'طوارئ', target: 3000000, opening: 1800000, moves: [{ amount: 200000, date: `${monthOf(today)}-01`, dir: 'in' }] },
      { id: 'g2', name: 'المصيف', target: 2000000, opening: 1200000, moves: [] },
    ],
    gold: [
      { id: 'o1', name: 'غوايش', mg: 8000, karat: 21, date: addMonths(today, -20), paid: 0, sold: null },
      { id: 'o2', name: 'سبيكة', mg: 5000, karat: 24, date: addMonths(today, -8), paid: 0, sold: null },
    ],
    goldPrice: 600000,
    goldPriceDate: today,
    installments: [
      { id: 'i1', name: 'موبايل', amount: 125000, count: 12, firstDue: addMonths(next, -7), paidBefore: 3, payments: [3, 2, 1, 0].map((n) => ({ amount: 125000, date: addMonths(today, -n - 1) })) },
      { id: 'i2', name: 'غسالة', amount: 90000, count: 10, firstDue: addMonths(later, -2), paidBefore: 0, payments: [{ amount: 90000, date: addMonths(today, -2) }, { amount: 90000, date: addMonths(today, -1) }] },
    ],
    loans: [
      { id: 'l3', dir: 'borrowed', person: 'خالتي منى', karat: 21, amount: 10000, date: addMonths(today, -4), due: '', note: '', payments: [{ amount: 4000, date: addMonths(today, -1) }] },
      { id: 'l1', dir: 'borrowed', person: 'أحمد', karat: 0, amount: 300000, date: addMonths(today, -2), due: addDays(today, 6), note: '', payments: [{ amount: 100000, date: addMonths(today, -1) }] },
      { id: 'l2', dir: 'lent', person: 'محمود', karat: 0, amount: 150000, date: addMonths(today, -1), due: addDays(today, 3), note: '', payments: [] },
    ],
  }
}
