import { useState } from 'react'
import {
  daysBetween, dueDate, installmentLeft, loanLeft, monthOf, paidCount, shiftMonth,
  type Installment, type Loan, type LoanDir, type State, type Tx, type TxType,
} from './domain'
import { dayFull, dayName, installmentsText, money, monthName, whenText } from './format'
import { newestFirst } from './Dashboard'
import type { Update } from './store'
import { Empty, Icon, Meter, Money, Segments } from './ui'

export const TxRow = ({ tx, onEdit }: { tx: Tx; onEdit: (t: Tx) => void }) => (
  <li>
    <button type="button" className="row" onClick={() => onEdit(tx)}>
      <span className="grow">
        <strong>{tx.category}</strong>
        <small>
          {dayName(tx.date)}
          {tx.note && `، ${tx.note}`}
        </small>
      </span>
      <span className={tx.type}>
        <Money value={tx.amount} sign={tx.type === 'income' ? '+' : '−'} />
      </span>
    </button>
  </li>
)

export function Transactions({ state, month, setMonth, onEdit, onAdd }: { state: State; month: string; setMonth: (m: string) => void; onEdit: (t: Tx) => void; onAdd: () => void }) {
  const [type, setType] = useState<TxType | 'all'>('all')
  const [query, setQuery] = useState('')
  const q = query.trim()
  // A search looks through every month; without one the list shows the chosen month.
  const list = state.txs
    .filter((t) => (q ? t.category.includes(q) || t.note.includes(q) : monthOf(t.date) === month) && (type === 'all' || t.type === type))
    .sort(newestFirst)
  const total = list.reduce((a, t) => a + (t.type === 'income' ? t.amount : -t.amount), 0)

  return (
    <>
      <div className="head">
        <h1>الدخل والمصاريف</h1>
        <div className="month">
          <button type="button" className="round" aria-label="الشهر اللي قبله" onClick={() => setMonth(shiftMonth(month, -1))}>
            <Icon name="prev" />
          </button>
          <strong>{monthName(month)}</strong>
          <button type="button" className="round" aria-label="الشهر اللي بعده" onClick={() => setMonth(shiftMonth(month, 1))}>
            <Icon name="next" />
          </button>
        </div>
      </div>
      <div className="filters">
        <Segments label="عرض" value={type} options={[['all', 'الكل'], ['income', 'الدخل'], ['expense', 'المصاريف']]} onChange={setType} />
        <input id="search" type="search" placeholder="دوّر في كل الشهور" aria-label="بحث في كل الشهور" value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      {list.length ? (
        <>
          <p className="total">
            {q ? 'صافي النتائج' : type === 'all' ? 'الصافي' : 'الإجمالي'} <Money value={type === 'expense' ? -total : total} />
          </p>
          <ul className="rows">
            {list.map((t) => (
              <TxRow key={t.id} tx={t} onEdit={onEdit} />
            ))}
          </ul>
        </>
      ) : (
        <Empty title={q ? 'مفيش نتايج' : 'مفيش حركات هنا'} text={q ? 'جرّب كلمة تانية من اسم البند أو الملاحظة.' : 'سجّل دخل أو مصروف في الشهر ده.'} action={q ? undefined : 'حركة جديدة'} onAction={onAdd} />
      )}
    </>
  )
}

const withoutLast = <T extends { payments: unknown[] }>(x: T): T => ({ ...x, payments: x.payments.slice(0, -1) })

interface CardProps {
  state: State
  today: string
  update: Update
}

export function Installments({ state, today, update, onAdd, onEdit, onPay }: CardProps & { onAdd: () => void; onEdit: (i: Installment) => void; onPay: (i: Installment) => void }) {
  const open = state.installments.filter((i) => paidCount(i) < i.count).sort((a, b) => dueDate(a, paidCount(a)).localeCompare(dueDate(b, paidCount(b))))
  const done = state.installments.filter((i) => paidCount(i) >= i.count)
  const left = open.reduce((a, i) => a + installmentLeft(i), 0)
  const monthly = open.reduce((a, i) => a + i.amount, 0)

  const card = (i: Installment) => {
    const paid = paidCount(i)
    const next = paid < i.count ? dueDate(i, paid) : ''
    const days = next ? daysBetween(today, next) : 0
    return (
      <li key={i.id} className="item">
        <header>
          <h3>{i.name}</h3>
          <button type="button" className="link" onClick={() => onEdit(i)}>
            تعديل
          </button>
        </header>
        <p className="big">
          <Money value={i.amount} /> <small>في الشهر</small>
        </p>
        <Meter value={paid} max={i.count} />
        <p className="facts">
          <span>اتدفع {paid} من {i.count}</span>
          <span>{next ? `باقي ${money(installmentLeft(i))}` : 'خلص'}</span>
        </p>
        <footer>
          {next && (
            <>
              <button type="button" className="primary" onClick={() => onPay(i)}>
                دفعت القسط
              </button>
              <small className={days < 0 ? 'late' : ''}>
                {dayFull(next)}، {whenText(days)}
              </small>
            </>
          )}
        </footer>
        <History
          payments={i.payments}
          onUndo={() => update((s) => ({ ...s, installments: s.installments.map((o) => (o.id === i.id ? withoutLast(o) : o)) }), 'اتلغت آخر دفعة')}
        />
      </li>
    )
  }

  return (
    <>
      <div className="head">
        <h1>الأقساط</h1>
        <button type="button" className="primary" onClick={onAdd}>
          <Icon name="plus" /> قسط جديد
        </button>
      </div>
      {state.installments.length ? (
        <>
          {open.length > 0 && (
            <p className="total">
              باقي عليك <Money value={left} /> في {installmentsText(open.reduce((a, i) => a + i.count - paidCount(i), 0))}، بمعدل <Money value={monthly} /> في الشهر
            </p>
          )}
          <ul className="cards">{open.map(card)}</ul>
          {done.length > 0 && (
            <>
              <h2>أقساط خلصت</h2>
              <ul className="cards done">{done.map(card)}</ul>
            </>
          )}
        </>
      ) : (
        <Empty title="مفيش أقساط متسجلة" text="ضيف القسط مرة واحدة، والتطبيق يحسب المواعيد والباقي ويفكرك قبل كل معاد." action="ضيف أول قسط" onAction={onAdd} />
      )}
    </>
  )
}

export function Loans({ state, today, update, onAdd, onEdit, onPay }: CardProps & { onAdd: (d: LoanDir) => void; onEdit: (l: Loan) => void; onPay: (l: Loan) => void }) {
  const [dir, setDir] = useState<LoanDir>('borrowed')
  const mine = state.loans.filter((l) => l.dir === dir)
  const total = (d: LoanDir) => state.loans.filter((l) => l.dir === d).reduce((a, l) => a + loanLeft(l), 0)
  // Open loans first, then by due date with open-ended ones last.
  const sorted = [...mine].sort((a, b) => Number(!loanLeft(a)) - Number(!loanLeft(b)) || (a.due || '9').localeCompare(b.due || '9'))

  return (
    <>
      <div className="head">
        <h1>السلف</h1>
        <button type="button" className="primary" onClick={() => onAdd(dir)}>
          <Icon name="plus" /> سلفة جديدة
        </button>
      </div>
      <div className="sides" role="group" aria-label="نوع السلف">
        <button type="button" aria-pressed={dir === 'borrowed'} onClick={() => setDir('borrowed')}>
          عليّا <Money value={total('borrowed')} />
        </button>
        <button type="button" aria-pressed={dir === 'lent'} onClick={() => setDir('lent')}>
          ليّا <Money value={total('lent')} />
        </button>
      </div>
      {sorted.length ? (
        <ul className="cards">
          {sorted.map((l) => {
            const left = loanLeft(l)
            const days = l.due ? daysBetween(today, l.due) : 0
            return (
              <li key={l.id} className={left ? 'item' : 'item settled'}>
                <header>
                  <h3>{l.person}</h3>
                  <button type="button" className="link" onClick={() => onEdit(l)}>
                    تعديل
                  </button>
                </header>
                <p className="big">{left ? <><Money value={left} /> <small>باقي</small></> : 'اتسددت كلها'}</p>
                <Meter value={l.amount - left} max={l.amount} />
                <p className="facts">
                  <span>أصل السلفة {money(l.amount)}</span>
                  <span>{dayFull(l.date)}</span>
                </p>
                {l.note && <p className="quiet">{l.note}</p>}
                <footer>
                  {left > 0 && (
                    <>
                      <button type="button" className="primary" onClick={() => onPay(l)}>
                        {dir === 'borrowed' ? 'سدّدت' : 'استلمت'}
                      </button>
                      <small className={l.due && days < 0 ? 'late' : ''}>{l.due ? `${dayFull(l.due)}، ${whenText(days)}` : 'من غير معاد محدد'}</small>
                    </>
                  )}
                </footer>
                <History
                  payments={l.payments}
                  onUndo={() => update((s) => ({ ...s, loans: s.loans.map((o) => (o.id === l.id ? withoutLast(o) : o)) }), 'اتلغت آخر دفعة')}
                />
              </li>
            )
          })}
        </ul>
      ) : (
        <Empty
          title={dir === 'borrowed' ? 'مفيش سلف عليك' : 'مفيش فلوس ليك عند حد'}
          text={dir === 'borrowed' ? 'لو استلفت من حد، سجّلها هنا وسدّدها على دفعات.' : 'لو سلّفت حد، سجّلها هنا عشان تفتكر المعاد والباقي.'}
          action="سجّل سلفة"
          onAction={() => onAdd(dir)}
        />
      )}
    </>
  )
}

function History({ payments, onUndo }: { payments: { amount: number; date: string }[]; onUndo: () => void }) {
  if (!payments.length) return null
  return (
    <details>
      <summary>الدفعات المسجلة ({payments.length})</summary>
      <ul>
        {payments.map((p, i) => (
          <li key={i}>
            <span>{dayFull(p.date)}</span>
            <Money value={p.amount} />
          </li>
        ))}
      </ul>
      <button type="button" className="link" onClick={onUndo}>
        إلغاء آخر دفعة
      </button>
    </details>
  )
}
