import { useState, type ReactNode } from 'react'
import { Collar, GoldPile, rowColor, Scale, Strand } from './art'
import {
  addDays, addMonths, budgetLines, byCategory, dueDate, duesUntil, daysBetween, goalSaved, goldValue, installmentLeft, loanLeft, monthEnd, monthOf, monthSummary,
  nextDate, ownedGold, owedTotal, paidCount, shiftMonth,
  type Due, type Goal, type GoldItem, type Installment, type Karat, type Loan, type LoanDir, type Recurring, type State, type Tx, type TxType,
} from './domain'
import { amountText, dayFull, dayName, grams, money, monthName, num, whenText } from './format'
import { edit } from './records'
import type { Update } from './store'
import { AddButton, categoryIcon, Disc, Empty, Grams, Icon, Money, Segments, Top } from './ui'

export const newestFirst = (a: Tx, b: Tx) => b.date.localeCompare(a.date)
const percent = (spent: number, max: number) => `${Math.round((spent / max) * 100)}%`

// ---------- home ----------
interface HomeProps {
  state: State
  today: string
  month: string
  setMonth: (m: string) => void
  bell: ReactNode
  onDetails: () => void
  onBudget: () => void
  onPay: (d: Due) => void
  onAdd: () => void
  onEdit: (t: Tx) => void
  onAll: () => void
}
export function Home({ state, today, month, setMonth, bell, onDetails, onBudget, onPay, onAdd, onEdit, onAll }: HomeProps) {
  const s = monthSummary(state, month)
  const isNow = month === monthOf(today)
  // Late in the month the list reaches into the next one, so a payment due tomorrow is never hidden.
  const nextWeek = addDays(today, 7)
  const dues = isNow ? duesUntil(state, nextWeek > monthEnd(month) ? nextWeek : monthEnd(month)) : []
  const owed = owedTotal(dues)
  // The five biggest budgets, in the order the user added them, so a row keeps its place all month.
  const top = [...state.budgets].sort((a, b) => b.amount - a.amount).slice(0, 5).map((b) => b.category)
  const rows = budgetLines(state, month).filter((b) => top.includes(b.category))
  const recent = state.txs.filter((t) => monthOf(t.date) === month).sort(newestFirst).slice(0, 5)
  const blank = !state.txs.length && !state.installments.length && !state.loans.length

  return (
    <>
      <div className="hero">
        <Top title="مصاريف">{bell}</Top>
        <MonthPicker month={month} setMonth={setMonth} />
        <button type="button" className="inout" aria-label={`الداخل ${money(s.cashIn)}، الخارج ${money(s.cashOut)}. اعرض التفاصيل`} onClick={onDetails}>
          <span>
            داخل <strong><bdi>{num(s.cashIn)}</bdi></strong>
          </span>
          <span>
            خارج <strong><bdi>{num(s.cashOut)}</bdi></strong>
          </span>
        </button>
        <div className="neck">
          <Collar
            rows={rows.map((r) => ({ value: r.spent, max: r.amount }))}
            label={rows.length ? rows.map((r) => `${r.category}: اتصرف ${percent(r.spent, r.amount)} من الميزانية`).join('، ') : 'قلادة لسه من غير ألوان، بتتلون لما تحدد ميزانية'}
          />
          <p>
            <span>{s.left < 0 ? 'ناقصك' : 'الباقي معاك'}</span>
            <strong style={{ fontSize: num(Math.abs(s.left)).length > 7 ? 36 : 54 }}>
              <bdi>{num(Math.abs(s.left))}</bdi>
            </strong>
            <span>جنيه</span>
          </p>
        </div>
      </div>
      <button type="button" className="legend" onClick={onBudget}>
        {rows.length ? (
          rows.map((r, i) => (
            <span key={r.category} className={r.spent > r.amount ? 'over' : ''}>
              <i style={{ background: rowColor(i, r.spent > r.amount) }} />
              <span>{r.category}</span>
              <strong><bdi>{percent(r.spent, r.amount)}</bdi></strong>
            </span>
          ))
        ) : (
          <b>حدد ميزانية لكل بند عشان القلادة تتلون</b>
        )}
      </button>
      <main>
        {blank && <Empty title="ابدأ بمرتبك أو أول مصروف" text="سجّل اللي داخل واللي خارج، وهتشوف الباقي معاك فوق." action="سجّل أول حركة" onAction={onAdd} />}
        {dues.length > 0 && (
          <section>
            <h2>
              جاي عليك {owed > 0 && <Money value={owed} />}
            </h2>
            <ul className="rows">
              {dues.map((d, i) => (
                <DueRow key={`${d.id}${d.date}`} due={d} today={today} first={dues.findIndex((x) => x.id === d.id) === i} onPay={onPay} />
              ))}
            </ul>
          </section>
        )}
        {!blank && (
          <section>
            <h2>
              آخر الحركات
              <button type="button" className="link" onClick={onAll}>
                كل الحركات
              </button>
            </h2>
            {recent.length ? <TxList list={recent} onEdit={onEdit} /> : <p className="quiet">مفيش حركات في {monthName(month)}.</p>}
          </section>
        )}
      </main>
    </>
  )
}

const MonthPicker = ({ month, setMonth }: { month: string; setMonth: (m: string) => void }) => (
  <div className="month">
    <button type="button" className="round" aria-label="الشهر اللي قبله" onClick={() => setMonth(shiftMonth(month, -1))}>
      <Icon name="prev" />
    </button>
    <strong aria-live="polite">{monthName(month)}</strong>
    <button type="button" className="round" aria-label="الشهر اللي بعده" onClick={() => setMonth(shiftMonth(month, 1))}>
      <Icon name="next" />
    </button>
  </div>
)

function DueRow({ due, today, first, onPay }: { due: Due; today: string; first: boolean; onPay: (d: Due) => void }) {
  const days = daysBetween(today, due.date)
  const name = due.kind === 'installment' ? `قسط ${due.title}` : due.kind === 'borrowed' ? `سلفة ${due.title}` : `ليك عند ${due.title}`
  const body = (
    <>
      <Disc icon={due.kind === 'installment' ? 'phone' : due.karat ? 'save' : 'person'} tone={due.karat ? 'gold' : due.kind === 'lent' ? 'in' : ''} />
      <span className="grow">
        <strong>{name}</strong>
        <small className={days <= 2 ? 'late' : ''}>
          {dayName(due.date)}، {whenText(days)}
        </small>
      </span>
      {due.karat ? <Grams mg={due.amount} /> : <Money value={due.amount} />}
    </>
  )
  // Installments are paid in order, so only the oldest one opens the payment form.
  return <li>{first ? <button type="button" className="row" onClick={() => onPay(due)}>{body}</button> : <div className="row">{body}</div>}</li>
}

const TxList = ({ list, onEdit }: { list: Tx[]; onEdit: (t: Tx) => void }) => (
  <ul className="rows">
    {list.map((t) => (
      <li key={t.id}>
        <button type="button" className="row" onClick={() => onEdit(t)}>
          <Disc icon={categoryIcon(t.category)} tone={t.type === 'income' ? 'in' : ''} />
          <span className="grow">
            <strong>{t.category}</strong>
            <small>
              {dayName(t.date)}
              {t.note && `، ${t.note}`}
            </small>
          </span>
          <span className={t.type}>
            <Money value={t.amount} sign={t.type === 'income' ? '+' : '−'} />
          </span>
        </button>
      </li>
    ))}
  </ul>
)

// ---------- all transactions ----------
export function Transactions({ state, month, setMonth, onEdit, onAdd, onBack }: { state: State; month: string; setMonth: (m: string) => void; onEdit: (t: Tx) => void; onAdd: () => void; onBack: () => void }) {
  const [type, setType] = useState<TxType | 'all'>('all')
  const [query, setQuery] = useState('')
  const q = query.trim()
  // A search looks through every month; without one the list shows the chosen month.
  const list = state.txs
    .filter((t) => (q ? t.category.includes(q) || t.note.includes(q) : monthOf(t.date) === month) && (type === 'all' || t.type === type))
    .sort(newestFirst)
  const total = list.reduce((a, t) => a + (t.type === 'income' ? t.amount : -t.amount), 0)
  const cats = q || type === 'income' ? [] : byCategory(state, month)

  return (
    <main>
      <Top title="كل الحركات" onBack={onBack} />
      <MonthPicker month={month} setMonth={setMonth} />
      <Segments label="عرض" value={type} options={[['all', 'الكل'], ['income', 'الدخل'], ['expense', 'المصاريف']]} onChange={setType} />
      <input id="search" type="search" placeholder="دوّر في كل الشهور" aria-label="بحث في كل الشهور" value={query} onChange={(e) => setQuery(e.target.value)} />
      {list.length ? (
        <>
          <h2>
            {q ? 'صافي النتائج' : type === 'all' ? 'الدخل ناقص المصاريف' : 'الإجمالي'} <Money value={type === 'expense' ? -total : total} />
          </h2>
          <TxList list={list} onEdit={onEdit} />
          {cats.length > 1 && (
            <section>
              <h2>الفلوس راحت فين</h2>
              <ul className="breakdown">
                {cats.map((c) => (
                  <li key={c.category}>
                    {c.category} <Money value={c.amount} />
                    <Strand value={c.amount} max={cats[0].amount} color="var(--turq)" tall={12} />
                  </li>
                ))}
              </ul>
            </section>
          )}
        </>
      ) : (
        <Empty title={q ? 'مفيش نتايج' : 'مفيش حركات هنا'} text={q ? 'جرّب كلمة تانية من اسم البند أو الملاحظة.' : 'سجّل دخل أو مصروف في الشهر ده.'} action={q ? undefined : 'حركة جديدة'} onAction={onAdd} />
      )}
    </main>
  )
}

const Figure = ({ label, value, children }: { label: string; value: number; children?: ReactNode }) => (
  <div className="summary">
    <p>
      {label}
      <Money value={value} />
    </p>
    <small>{children}</small>
  </div>
)

// ---------- budget ----------
export function BudgetScreen({ state, today, bell, tabs, onEdit }: { state: State; today: string; bell: ReactNode; tabs: ReactNode; onEdit: (category?: string) => void }) {
  const month = monthOf(today)
  const lines = budgetLines(state, month)
  const total = lines.reduce((a, b) => a + b.amount, 0)
  const spent = lines.reduce((a, b) => a + b.spent, 0)
  const others = monthSummary(state, month).expenses - spent
  return (
    <main>
      <Top title="الميزانية">{bell}</Top>
      {tabs}
      {lines.length ? (
        <>
          <Figure label={spent > total ? 'عدّيت الميزانية بـ' : 'لسه تقدر تصرف'} value={Math.abs(total - spent)}>
            من <bdi>{num(total)}</bdi>
            <br />
            لحد {dayName(monthEnd(month))}
          </Figure>
          <ul className="lines">
            {lines.map((b, i) => {
              const over = b.spent > b.amount
              return (
                <li key={b.category}>
                  <button type="button" onClick={() => onEdit(b.category)}>
                    <span className="line-head">
                      <Icon name={categoryIcon(b.category)} />
                      <strong>{b.category}</strong>
                      <small className={over ? 'late' : ''}>{over ? `زيادة ${num(b.spent - b.amount)}` : b.spent === b.amount ? 'اتصرف كله' : `باقي ${num(b.amount - b.spent)}`}</small>
                      <span className="of">
                        <strong><bdi>{num(b.spent)}</bdi></strong> من <bdi>{num(b.amount)}</bdi>
                      </span>
                    </span>
                    <Strand value={b.spent} max={b.amount} color={over ? 'var(--coral)' : ['var(--turq)', 'var(--gold)', 'var(--blue)'][i % 3]} />
                  </button>
                </li>
              )
            })}
          </ul>
          {others > 0 && <p className="note">صرفت كمان {money(others)} في بنود ملهاش ميزانية.</p>}
          <AddButton text="ميزانية لبند جديد" onClick={() => onEdit()} />
        </>
      ) : (
        <Empty title="حدد هتصرف كام في كل بند" text="اختار البند وأقصى مبلغ ليه في الشهر، والخرز يوريك وصلت لفين وينبهك لو عدّيت." action="أول ميزانية" onAction={() => onEdit()} />
      )}
    </main>
  )
}

const WEEK = ['سبت', 'حد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة']
export function RecurringScreen({ state, today, bell, tabs, onEdit, onAdd, onInstallment }: { state: State; today: string; bell: ReactNode; tabs: ReactNode; onEdit: (r: Recurring) => void; onAdd: () => void; onInstallment: (i: Installment) => void }) {
  const month = monthOf(today)
  const marks = new Map<number, Set<TxType>>()
  const mark = (date: string, type: TxType) => {
    if (monthOf(date) !== month) return
    const day = Number(date.slice(8))
    marks.set(day, (marks.get(day) ?? new Set()).add(type))
  }
  const [y, m] = month.split('-').map(Number)
  const since = (start: string) => (y - Number(start.slice(0, 4))) * 12 + m - Number(start.slice(5, 7))
  for (const r of state.recurring) if (since(r.start) >= 0) mark(addMonths(r.start, since(r.start)), r.type)
  for (const i of state.installments) if (since(i.firstDue) >= 0 && since(i.firstDue) < i.count) mark(dueDate(i, since(i.firstDue)), 'expense')
  const blanks = (new Date(y, m - 1, 1).getDay() + 1) % 7 // the week starts on Saturday
  const days = Number(monthEnd(month).slice(8))
  const open = state.installments.filter((i) => paidCount(i) < i.count)
  const rules = [...state.recurring].sort((a, b) => a.start.slice(8).localeCompare(b.start.slice(8)))

  return (
    <main>
      <Top title="الميزانية">{bell}</Top>
      {tabs}
      <div className="calendar bleed">
        <p>
          <strong>{monthName(month)}</strong>
          <span>
            <i className="in" /> داخل <i className="out" /> خارج
          </span>
        </p>
        <div aria-hidden="true">
          {WEEK.map((d) => (
            <small key={d}>{d}</small>
          ))}
          {Array.from({ length: blanks }, (_, i) => (
            <span key={`b${i}`} />
          ))}
          {Array.from({ length: days }, (_, i) => {
            const types = marks.get(i + 1)
            const day = `${month}-${String(i + 1).padStart(2, '0')}`
            return (
              <span key={day} className={`${types ? (types.size > 1 ? 'both' : types.has('income') ? 'in' : 'out') : ''} ${day === today ? 'today' : ''}`}>
                {i + 1}
              </span>
            )
          })}
        </div>
      </div>
      {rules.length + open.length ? (
        <ul className="rows">
          {rules.map((r) => (
            <li key={r.id}>
              <button type="button" className="row" onClick={() => onEdit(r)}>
                <Disc icon={categoryIcon(r.category)} tone={r.type === 'income' ? 'in' : ''} />
                <span className="grow">
                  <strong>{r.note || r.category}</strong>
                  <small>
                    يوم {Number(r.start.slice(8))} من كل شهر، الجاية {dayName(nextDate(r))}
                  </small>
                </span>
                <span className={r.type}>
                  <Money value={r.amount} />
                </span>
              </button>
            </li>
          ))}
          {open.map((i) => (
            <li key={i.id}>
              <button type="button" className="row" onClick={() => onInstallment(i)}>
                <Disc icon="phone" />
                <span className="grow">
                  <strong>قسط {i.name}</strong>
                  <small>يوم {Number(i.firstDue.slice(8))} من كل شهر</small>
                </span>
                <Money value={i.amount} />
              </button>
            </li>
          ))}
        </ul>
      ) : (
        <p className="quiet">المرتب والإيجار والاشتراكات: سجّلهم مرة واحدة واختار "كرّرها كل شهر"، وهيتسجلوا لوحدهم.</p>
      )}
      <AddButton text="بند متكرر جديد" onClick={onAdd} />
    </main>
  )
}

// ---------- installments and loans ----------
interface ListProps {
  state: State
  today: string
  update: Update
  bell: ReactNode
  tabs: ReactNode
}
const withoutLast = <T extends { payments: unknown[] }>(x: T): T => ({ ...x, payments: x.payments.slice(0, -1) })

export function InstallmentsScreen({ state, today, update, bell, tabs, onAdd, onEdit, onPay }: ListProps & { onAdd: () => void; onEdit: (i: Installment) => void; onPay: (i: Installment) => void }) {
  const open = state.installments.filter((i) => paidCount(i) < i.count).sort((a, b) => dueDate(a, paidCount(a)).localeCompare(dueDate(b, paidCount(b))))
  const done = state.installments.filter((i) => paidCount(i) >= i.count)
  const lastDue = open.map((i) => dueDate(i, i.count - 1)).sort().at(-1)

  const card = (i: Installment, index: number) => {
    const paid = paidCount(i)
    const next = paid < i.count ? dueDate(i, paid) : ''
    const days = next ? daysBetween(today, next) : 0
    return (
      <li key={i.id} className="card">
        <button type="button" className="card-head" aria-label={`تعديل قسط ${i.name}`} onClick={() => onEdit(i)}>
          <Disc icon="phone" />
          <strong className="grow">{i.name}</strong>
          <Money value={i.amount} />
        </button>
        <Strand value={paid} max={i.count} count={i.count} color={index % 2 ? 'var(--turq)' : 'var(--gold)'} tall={28} />
        <p className="facts">
          <span>
            اتدفع {paid} من {i.count}
          </span>
          <span>{next ? `باقي ${money(installmentLeft(i))}` : 'خلص كله'}</span>
        </p>
        {next && (
          <p className="act">
            <span className={days <= 2 ? 'late' : ''}>
              {dayName(next)}، {whenText(days)}
            </span>
            <button type="button" className="primary" onClick={() => onPay(i)}>
              دفعت
            </button>
          </p>
        )}
        <History payments={i.payments} karat={0} onUndo={() => update((s) => ({ ...s, installments: edit(s.installments, i.id, withoutLast) }), 'اتلغت آخر دفعة')} />
      </li>
    )
  }

  return (
    <main>
      <Top title="عليك وليك">{bell}</Top>
      {tabs}
      {state.installments.length ? (
        <>
          {lastDue && (
            <Figure label="باقي عليك أقساط" value={open.reduce((a, i) => a + installmentLeft(i), 0)}>
              <bdi>{num(open.reduce((a, i) => a + i.amount, 0))}</bdi> كل شهر
              <br />
              آخر قسط {monthName(monthOf(lastDue))}
            </Figure>
          )}
          <ul className="cards">{open.map(card)}</ul>
          <AddButton text="قسط جديد" onClick={onAdd} />
          {done.length > 0 && (
            <section>
              <h2>أقساط خلصت</h2>
              <ul className="cards">{done.map(card)}</ul>
            </section>
          )}
        </>
      ) : (
        <Empty title="كل قسط عقد خرز" text="ضيف القسط مرة واحدة، والتطبيق يحسب المواعيد والباقي وينبهك قبل كل معاد." action="أول قسط" onAction={onAdd} />
      )}
    </main>
  )
}

export function LoansScreen({ state, today, update, bell, tabs, onAdd, onEdit, onPay }: ListProps & { onAdd: (d: LoanDir) => void; onEdit: (l: Loan) => void; onPay: (l: Loan) => void }) {
  const [dir, setDir] = useState<LoanDir>('borrowed')
  const side = (d: LoanDir) => {
    const open = state.loans.filter((l) => l.dir === d && loanLeft(l) > 0)
    const cash = open.filter((l) => !l.karat).reduce((a, l) => a + loanLeft(l), 0)
    const mg = open.filter((l) => l.karat).reduce((a, l) => a + loanLeft(l), 0)
    const value = open.reduce((a, l) => a + (l.karat ? goldValue(state, loanLeft(l), l.karat) : loanLeft(l)), 0)
    return { cash, mg, load: { weight: value, cash: cash > 0, gold: mg > 0 }, text: [cash || !mg ? money(cash) : '', mg ? grams(mg) : ''].filter(Boolean).join(' و') }
  }
  const owe = side('borrowed')
  const owed = side('lent')
  // Open loans first, then by due date with open-ended ones last.
  const list = state.loans.filter((l) => l.dir === dir).sort((a, b) => Number(!loanLeft(a)) - Number(!loanLeft(b)) || (a.due || '9').localeCompare(b.due || '9'))

  return (
    <>
      <div className="hero loans">
        <Top title="عليك وليك">{bell}</Top>
        {tabs}
        <Scale owe={owe.load} owed={owed.load} />
        <div className="sides" role="group" aria-label="نوع السلف">
          <button type="button" aria-pressed={dir === 'borrowed'} onClick={() => setDir('borrowed')}>
            عليك <strong>{owe.text}</strong>
          </button>
          <button type="button" aria-pressed={dir === 'lent'} onClick={() => setDir('lent')}>
            ليك <strong>{owed.text}</strong>
          </button>
        </div>
      </div>
      <main>
        {list.length ? (
          <ul className="cards">
            {list.map((l) => {
              const left = loanLeft(l)
              const days = l.due ? daysBetween(today, l.due) : 0
              const back = l.amount - left
              return (
                <li key={l.id} className="card">
                  <button type="button" className="card-head" aria-label={`تعديل سلفة ${l.person}`} onClick={() => onEdit(l)}>
                    <Disc icon={l.karat ? 'save' : 'cash'} tone={l.karat ? 'gold' : ''} />
                    <span className="grow">
                      <strong>{l.person}</strong>
                      <small>{[l.karat ? `دهب عيار ${l.karat}` : 'فلوس', l.note].filter(Boolean).join('، ')}</small>
                    </span>
                    {l.karat ? <Grams mg={left || l.amount} /> : <Money value={left || l.amount} />}
                  </button>
                  <div className="act">
                    <small>
                      {left === 0 ? 'اتسددت كلها' : back ? `${dir === 'borrowed' ? 'سدّدت' : 'رجع'} ${amountText(back, l.karat)} من ${amountText(l.amount, l.karat)}` : `من ${dayFull(l.date)}`}
                      {left > 0 && l.karat !== 0 && state.goldPrice > 0 && (
                        <>
                          <br />
                          تساوي {money(goldValue(state, left, l.karat))} بسعرك المسجل
                        </>
                      )}
                      {left > 0 && l.due && (
                        <>
                          <br />
                          <span className={days <= 2 ? 'late' : ''}>
                            {dayName(l.due)}، {whenText(days)}
                          </span>
                        </>
                      )}
                    </small>
                    {left > 0 && (
                      <button type="button" className="primary" onClick={() => onPay(l)}>
                        {dir === 'borrowed' ? 'سدّدت' : 'استلمت'}
                      </button>
                    )}
                  </div>
                  <History payments={l.payments} karat={l.karat} onUndo={() => update((s) => ({ ...s, loans: edit(s.loans, l.id, withoutLast) }), 'اتلغت آخر دفعة')} />
                </li>
              )
            })}
          </ul>
        ) : (
          <p className="quiet center">{dir === 'borrowed' ? 'مفيش سلف عليك.' : 'مفيش حاجة ليك عند حد.'}</p>
        )}
        <AddButton text="سلفة جديدة" onClick={() => onAdd(dir)} />
      </main>
    </>
  )
}

function History({ payments, karat, onUndo }: { payments: { amount: number; date: string }[]; karat: Karat | 0; onUndo: () => void }) {
  if (!payments.length) return null
  return (
    <details>
      <summary>الدفعات المسجلة ({payments.length})</summary>
      <ul className="breakdown">
        {payments.map((p, i) => (
          <li key={i}>
            {dayFull(p.date)} <span>{amountText(p.amount, karat)}</span>
          </li>
        ))}
      </ul>
      <button type="button" className="link" onClick={onUndo}>
        إلغاء آخر دفعة
      </button>
    </details>
  )
}

// ---------- savings ----------
interface SavingsProps {
  state: State
  update: Update
  bell: ReactNode
  onPrice: () => void
  onGold: (g?: GoldItem) => void
  onSell: (g: GoldItem) => void
  onGoal: (g?: Goal) => void
  onMove: (g: Goal) => void
}
export function SavingsScreen({ state, update, bell, onPrice, onGold, onSell, onGoal, onMove }: SavingsProps) {
  const owned = ownedGold(state)
  const sold = state.gold.filter((g) => g.sold)
  const mg = owned.reduce((a, g) => a + g.mg, 0)
  const gold = owned.reduce((a, g) => a + goldValue(state, g.mg, g.karat), 0)
  const cash = state.goals.reduce((a, g) => a + goalSaved(g), 0)
  const priced = state.goldPrice > 0
  return (
    <>
      <div className="hero savings">
        <Top title="الادخار">{bell}</Top>
        <p className="wealth">
          {priced || !mg ? 'معاك فلوس ودهب بـ' : 'معاك فلوس بـ'}
          <Money value={cash + gold} />
        </p>
        <GoldPile />
      </div>
      <div className="split">
        <button type="button" className="gold" onClick={onPrice}>
          دهب، {grams(mg)} <strong>{priced ? <Money value={gold} /> : 'حدد سعر الجرام'}</strong>
        </button>
        <div>
          فلوس <strong><Money value={cash} /></strong>
        </div>
      </div>
      <main>
        <section>
          <h2>
            الدهب
            <button type="button" className="link" onClick={onPrice}>
              {priced ? `جرام 21 بـ ${money(state.goldPrice)}` : 'سعر الجرام'}
            </button>
          </h2>
          {owned.length > 0 && (
            <ul className="rows">
              {owned.map((g) => (
                <li key={g.id} className="with-action">
                  <button type="button" className="row" onClick={() => onGold(g)}>
                    <Disc icon="save" tone="gold" />
                    <span className="grow">
                      <strong>{g.name}</strong>
                      <small>
                        {grams(g.mg)}، عيار {g.karat}
                      </small>
                    </span>
                    {priced && <Money value={goldValue(state, g.mg, g.karat)} />}
                  </button>
                  <button type="button" className="link" aria-label={`بيع ${g.name}`} onClick={() => onSell(g)}>
                    بعته
                  </button>
                </li>
              ))}
            </ul>
          )}
          <AddButton text="ضيف دهب" onClick={() => onGold()} />
        </section>
        <section>
          <h2>أهداف الفلوس</h2>
          {state.goals.length > 0 && (
            <ul className="goals">
              {state.goals.map((g) => {
                const saved = goalSaved(g)
                return (
                  <li key={g.id}>
                    <button type="button" onClick={() => onGoal(g)} aria-label={`تعديل ${g.name}`}>
                      <strong>{g.name}</strong>
                      <small>
                        <b><bdi>{num(saved)}</bdi></b> {g.target > 0 && <>من <bdi>{num(g.target)}</bdi></>}
                      </small>
                      {g.target > 0 && <Strand value={saved} max={g.target} count={10} color="var(--turq)" tall={30} />}
                    </button>
                    <button type="button" className="secondary" onClick={() => onMove(g)}>
                      إيداع أو سحب
                    </button>
                  </li>
                )
              })}
            </ul>
          )}
          <AddButton text="هدف جديد" onClick={() => onGoal()} />
        </section>
        {sold.length > 0 && (
          <details>
            <summary>دهب اتباع ({sold.length})</summary>
            <ul className="breakdown">
              {sold.map((g) => (
                <li key={g.id}>
                  <span>
                    {g.name}، {grams(g.mg)}، {dayFull(g.sold!.date)}: {money(g.sold!.amount)}
                  </span>
                  <button type="button" className="link" onClick={() => update((s) => ({ ...s, gold: edit(s.gold, g.id, (x) => ({ ...x, sold: null })) }), 'اتلغى البيع')}>
                    إلغاء البيع
                  </button>
                </li>
              ))}
            </ul>
          </details>
        )}
      </main>
    </>
  )
}
