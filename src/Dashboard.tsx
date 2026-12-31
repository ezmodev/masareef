import { byCategory, duesUntil, monthEnd, monthOf, monthSummary, owedTotal, shiftMonth, daysBetween, type Due, type State } from './domain'
import { dayName, money, monthName, monthShort, num, short, whenText } from './format'
import { TxRow } from './Lists'
import { Empty, Icon, Meter, Money } from './ui'
import type { Tx } from './domain'

interface Props {
  state: State
  today: string
  month: string
  setMonth: (m: string) => void
  onPay: (d: Due) => void
  onAdd: () => void
  onEdit: (t: Tx) => void
  onAll: () => void
}

export function Dashboard({ state, today, month, setMonth, onPay, onAdd, onEdit, onAll }: Props) {
  const s = monthSummary(state, month)
  const isNow = month === monthOf(today)
  const dues = isNow ? duesUntil(state, monthEnd(month)) : []
  const owed = owedTotal(dues)
  const loans = s.loansIn - s.loansOut
  const recent = state.txs.filter((t) => monthOf(t.date) === month).sort(newestFirst).slice(0, 5)
  const cats = byCategory(state, month)
  const blank = !state.txs.length && !state.installments.length && !state.loans.length

  return (
    <>
      <section className="hero">
        <div className="month">
          <button type="button" className="round" aria-label="الشهر اللي قبله" onClick={() => setMonth(shiftMonth(month, -1))}>
            <Icon name="prev" />
          </button>
          <strong aria-live="polite">{monthName(month)}</strong>
          <button type="button" className="round" aria-label="الشهر اللي بعده" onClick={() => setMonth(shiftMonth(month, 1))}>
            <Icon name="next" />
          </button>
        </div>
        <p className="hero-label">{s.left < 0 ? 'صرفت أكتر من اللي دخل بـ' : 'الباقي من الشهر'}</p>
        <p className="hero-number">
          <Money value={Math.abs(s.left)} />
        </p>
        {owed > 0 && (
          <p className="hero-after">
            لسه عليك {money(owed)} الشهر ده، {s.left - owed < 0 ? `ناقصك ${money(owed - s.left)}` : `وبعدها يفضل ${money(s.left - owed)}`}
          </p>
        )}
        <dl className="split">
          <div>
            <dt>الدخل</dt>
            <dd><Money value={s.income} /></dd>
          </div>
          <div>
            <dt>المصاريف</dt>
            <dd><Money value={s.expenses} /></dd>
          </div>
          <div>
            <dt>أقساط مدفوعة</dt>
            <dd><Money value={s.installments} /></dd>
          </div>
          <div>
            <dt>صافي السلف</dt>
            <dd><Money value={loans} /></dd>
          </div>
        </dl>
      </section>

      {blank ? (
        <Empty title="ابدأ بمرتبك أو أول مصروف" text="سجّل دخلك ومصاريفك، وضيف الأقساط والسلف من تحت، وهتشوف هنا الباقي معاك واللي عليك." action="سجّل أول حركة" onAction={onAdd} />
      ) : (
        <div className="grid">
          {isNow && (
            <section>
              <h2>عليك وليك لحد آخر الشهر</h2>
              {dues.length ? (
                <ul className="rows">
                  {dues.map((d) => (
                    <DueRow key={`${d.id}${d.date}`} due={d} today={today} first={dues.find((x) => x.id === d.id) === d} onPay={onPay} />
                  ))}
                </ul>
              ) : (
                <p className="quiet">مفيش أقساط أو سلف مستحقة لحد آخر الشهر.</p>
              )}
            </section>
          )}
          <section>
            <h2>الفلوس راحت فين</h2>
            {cats.length ? (
              <ul className="cats">
                {cats.map((c) => (
                  <li key={c.category} title={`${Math.round((c.amount / s.expenses) * 100)}% من المصاريف`}>
                    <span>{c.category}</span>
                    <Money value={c.amount} />
                    <Meter value={c.amount} max={cats[0].amount} />
                  </li>
                ))}
              </ul>
            ) : (
              <p className="quiet">مفيش مصاريف متسجلة في الشهر ده.</p>
            )}
          </section>
          <Trend state={state} month={month} setMonth={setMonth} />
          <section>
            <h2>
              آخر الحركات
              <button type="button" className="link" onClick={onAll}>
                عرض الكل
              </button>
            </h2>
            {recent.length ? (
              <ul className="rows">
                {recent.map((t) => (
                  <TxRow key={t.id} tx={t} onEdit={onEdit} />
                ))}
              </ul>
            ) : (
              <p className="quiet">مفيش حركات في الشهر ده.</p>
            )}
          </section>
        </div>
      )}
    </>
  )
}

export const newestFirst = (a: Tx, b: Tx) => b.date.localeCompare(a.date)

const DUE_LABEL = { installment: 'قسط', borrowed: 'سلفة عليك', lent: 'فلوس ليك' }
export function DueRow({ due, today, first, onPay }: { due: Due; today: string; first: boolean; onPay: (d: Due) => void }) {
  const days = daysBetween(today, due.date)
  return (
    <li>
      <div className="grow">
        <strong>{due.title}</strong>
        <small className={days < 0 ? 'late' : ''}>
          {DUE_LABEL[due.kind]}، {dayName(due.date)} ({whenText(days)})
        </small>
      </div>
      <Money value={due.amount} />
      {/* Installments are paid in order, so only the oldest one can be paid. */}
      {first && (
        <button type="button" className="small" onClick={() => onPay(due)}>
          {due.kind === 'lent' ? 'استلمت' : 'دفعت'}
        </button>
      )}
    </li>
  )
}

function Trend({ state, month, setMonth }: Pick<Props, 'state' | 'month' | 'setMonth'>) {
  const data = Array.from({ length: 6 }, (_, i) => {
    const m = shiftMonth(month, i - 5)
    return { m, ...monthSummary(state, m) }
  })
  const top = niceTop(Math.max(...data.flatMap((d) => [d.income, d.out])))
  return (
    <section>
      <h2>آخر 6 شهور</h2>
      <p className="legend">
        <span className="in">الدخل</span>
        <span className="out">المصاريف والأقساط</span>
      </p>
      <div className="chart">
        {[1, 0.5, 0].map((f) => (
          <span key={f} className="tick" style={{ bottom: `${f * 100}%` }}>
            <bdi>{short(top * f)}</bdi>
          </span>
        ))}
        <div className="columns">
          {data.map((d) => (
            <button
              key={d.m}
              type="button"
              aria-current={d.m === month || undefined}
              aria-label={`${monthName(d.m)}: دخل ${money(d.income)}، مصاريف وأقساط ${money(d.out)}`}
              onClick={() => setMonth(d.m)}
            >
              <i className="in" style={{ height: `${(d.income / top) * 100}%` }} />
              <i className="out" style={{ height: `${(d.out / top) * 100}%` }} />
              <span className="tip">
                <b>{monthName(d.m)}</b>
                <span>دخل {money(d.income)}</span>
                <span>خرج {money(d.out)}</span>
              </span>
            </button>
          ))}
        </div>
      </div>
      <div className="months" aria-hidden="true">
        {data.map((d) => (
          <span key={d.m}>{monthShort(d.m)}</span>
        ))}
      </div>
      <details>
        <summary>الأرقام في جدول</summary>
        <table>
          <thead>
            <tr>
              <th>الشهر</th>
              <th>الدخل</th>
              <th>الخارج</th>
            </tr>
          </thead>
          <tbody>
            {data.map((d) => (
              <tr key={d.m}>
                <td>{monthName(d.m)}</td>
                <td><bdi>{num(d.income)}</bdi></td>
                <td><bdi>{num(d.out)}</bdi></td>
              </tr>
            ))}
          </tbody>
        </table>
      </details>
    </section>
  )
}

/** Rounds up to a clean axis top: 1, 2, 4 or 10 times a power of ten. */
function niceTop(max: number) {
  if (max <= 0) return 100000
  const unit = 10 ** Math.floor(Math.log10(max))
  return unit * [1, 2, 4, 10].find((k) => k * unit >= max)!
}
