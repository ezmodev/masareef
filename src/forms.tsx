import { useState, type FormEvent, type ReactNode } from 'react'
import {
  addMonths, amountToInput, categoriesFor, goalSaved, gramsToInput, isDay, KARATS, loanLeft, MAX_INSTALLMENTS, monthSummary, nextDate, paidCount, parseAmount, parseGrams,
  type Goal, type GoldItem, type Installment, type Karat, type Loan, type LoanDir, type Recurring, type State,
} from './domain'
import { amountText, dayFull, money, monthName } from './format'
import { drop, edit, newId, put } from './records'
import type { Update } from './store'
import { Field, Money, Segments, Sheet } from './ui'

const BAD_AMOUNT = 'اكتب مبلغ صحيح، زي 250 أو 99.50'
const BAD_WEIGHT = 'اكتب وزن صحيح، زي 5 أو 4.25'
const BAD_DATE = 'اختار تاريخ صحيح'
const amountError = (karat: Karat | 0) => (karat ? BAD_WEIGHT : BAD_AMOUNT)
const readAmount = (text: string, karat: Karat | 0) => (karat ? parseGrams(text) : parseAmount(text))
const showAmount = (n: number, karat: Karat | 0) => (karat ? gramsToInput(n) : amountToInput(n))
/** An empty field means zero; null means the text is wrong. */
const readOptional = (text: string) => (text.trim() === '' || /^[0٠]$/.test(text.trim()) ? 0 : parseAmount(text))

const readCount = (s: string) => {
  const p = s.trim() === '0' || s.trim() === '٠' ? 0 : parseAmount(s)
  return p !== null && p % 100 === 0 && p / 100 <= MAX_INSTALLMENTS ? p / 100 : null
}

export interface Common {
  state: State
  update: Update
  today: string
  onClose: () => void
}

function Form({ onSubmit, onDelete, save = 'حفظ', children }: { onSubmit: () => void; onDelete?: () => void; save?: string; children: ReactNode }) {
  return (
    <form
      noValidate
      onSubmit={(e: FormEvent) => {
        e.preventDefault()
        onSubmit()
      }}
    >
      {children}
      <footer>
        <button className="primary" type="submit">
          {save}
        </button>
        {onDelete && (
          <button className="danger" type="button" onClick={onDelete}>
            حذف
          </button>
        )}
      </footer>
    </form>
  )
}

const AmountInput = ({ id, value, onChange, focus }: { id: string; value: string; onChange: (v: string) => void; focus?: boolean }) => (
  <input id={id} className="amount" inputMode="decimal" autoComplete="off" dir="ltr" placeholder="0" value={value} autoFocus={focus} onChange={(e) => onChange(e.target.value)} />
)
const DateInput = ({ id, value, onChange }: { id: string; value: string; onChange: (v: string) => void }) => (
  <input id={id} type="date" value={value} onChange={(e) => onChange(e.target.value)} />
)

const KaratInput = ({ id, value, onChange }: { id: string; value: Karat; onChange: (k: Karat) => void }) => (
  <Field label="العيار">
    <select id={id} value={value} onChange={(e) => onChange(Number(e.target.value) as Karat)}>
      {KARATS.map((k) => (
        <option key={k} value={k}>
          عيار {k}
        </option>
      ))}
    </select>
  </Field>
)

export function InstallmentForm({ item, update, today, onClose }: Common & { item?: Installment }) {
  const [name, setName] = useState(item?.name ?? '')
  const [amount, setAmount] = useState(item ? amountToInput(item.amount) : '')
  const [count, setCount] = useState(item ? String(item.count) : '')
  const [before, setBefore] = useState(String(item?.paidBefore ?? 0))
  const [firstDue, setFirstDue] = useState(item?.firstDue ?? today)
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const n = readCount(count)
  const b = readCount(before)
  const paidHere = item?.payments.length ?? 0
  const countBad = !n ? 'اكتب عدد الشهور' : b !== null && b + paidHere > n ? `المدفوع بالفعل (${b + paidHere}) أكتر من عدد الأقساط` : ''

  return (
    <Sheet title={item ? 'تعديل القسط' : 'قسط جديد'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (!name.trim() || value === null || !n || b === null || countBad || !isDay(firstDue)) return
          const next: Installment = { id: item?.id ?? newId(), name: name.trim(), amount: value, count: n, firstDue, paidBefore: b, payments: item?.payments ?? [] }
          update((s) => ({ ...s, installments: put(s.installments, next) }), 'اتحفظ القسط')
          onClose()
        }}
        onDelete={
          item &&
          (() => {
            update((s) => ({ ...s, installments: drop(s.installments, item.id) }), 'اتحذف القسط ودفعاته')
            onClose()
          })
        }
      >
        <Field label="القسط على إيه؟" error={tried && !name.trim() ? 'اكتب اسم للقسط' : ''}>
          <input id="inst-name" value={name} maxLength={60} placeholder="موبايل، عربية، جمعية" autoFocus={!item} onChange={(e) => setName(e.target.value)} />
        </Field>
        <div className="pair">
          <Field label="قيمة القسط في الشهر" error={tried && value === null ? BAD_AMOUNT : ''}>
            <AmountInput id="inst-amount" value={amount} onChange={setAmount} />
          </Field>
          <Field label="عدد الأقساط كلها" error={tried ? countBad : ''}>
            <input id="inst-count" inputMode="numeric" dir="ltr" value={count} onChange={(e) => setCount(e.target.value)} />
          </Field>
          <Field label="تاريخ أول قسط" error={tried && !isDay(firstDue) ? BAD_DATE : ''}>
            <DateInput id="inst-first" value={firstDue} onChange={setFirstDue} />
          </Field>
          <Field label="دفعت كام قسط قبل كده؟" error={tried && b === null ? 'اكتب رقم، أو 0' : ''}>
            <input id="inst-before" inputMode="numeric" dir="ltr" value={before} onChange={(e) => setBefore(e.target.value)} />
          </Field>
        </div>
        {value !== null && !!n && isDay(firstDue) && (
          <p className="note">
            الإجمالي {money(value * n)}، وآخر قسط {dayFull(addMonths(firstDue, n - 1))}
          </p>
        )}
      </Form>
    </Sheet>
  )
}

export function LoanForm({ loan, dir: startDir = 'borrowed', update, today, onClose }: Common & { loan?: Loan; dir?: LoanDir }) {
  const [dir, setDir] = useState<LoanDir>(loan?.dir ?? startDir)
  const [karat, setKarat] = useState<Karat | 0>(loan?.karat ?? 0)
  const [person, setPerson] = useState(loan?.person ?? '')
  const [amount, setAmount] = useState(loan ? showAmount(loan.amount, loan.karat) : '')
  const [date, setDate] = useState(loan?.date ?? today)
  const [due, setDue] = useState(loan?.due ?? '')
  const [note, setNote] = useState(loan?.note ?? '')
  const [tried, setTried] = useState(false)
  const value = readAmount(amount, karat)
  const repaid = loan ? loan.amount - loanLeft(loan) : 0
  const amountBad = value === null ? amountError(karat) : value < repaid ? `اتسدد منها ${amountText(repaid, karat)} بالفعل` : ''
  const dueBad = due && !isDay(due) ? BAD_DATE : due && due < date ? 'معاد السداد قبل تاريخ السلفة' : ''

  return (
    <Sheet title={loan ? 'تعديل السلفة' : 'سلفة جديدة'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (!person.trim() || value === null || amountBad || dueBad || !isDay(date)) return
          const next: Loan = { id: loan?.id ?? newId(), dir, person: person.trim(), karat, amount: value, date, due, note: note.trim(), payments: loan?.payments ?? [] }
          update((s) => ({ ...s, loans: put(s.loans, next) }), 'اتحفظت السلفة')
          onClose()
        }}
        onDelete={
          loan &&
          (() => {
            update((s) => ({ ...s, loans: drop(s.loans, loan.id) }), 'اتحذفت السلفة ودفعاتها')
            onClose()
          })
        }
      >
        <Segments label="نوع السلفة" value={dir} options={[['borrowed', 'أنا استلفت'], ['lent', 'أنا سلّفت']]} onChange={setDir} />
        <Field label={dir === 'borrowed' ? 'استلفت من مين؟' : 'سلّفت مين؟'} error={tried && !person.trim() ? 'اكتب الاسم' : ''}>
          <input id="loan-person" value={person} maxLength={60} autoFocus={!loan} onChange={(e) => setPerson(e.target.value)} />
        </Field>
        {/* Money and gold cannot be swapped once there are payments in one of them. */}
        {!loan?.payments.length && (
          <Segments
            label="السلفة فلوس ولا دهب"
            value={karat ? 'gold' : 'money'}
            options={[['money', 'فلوس'], ['gold', 'دهب']]}
            onChange={(v) => {
              setKarat(v === 'gold' ? karat || 21 : 0)
              setAmount('')
            }}
          />
        )}
        <div className="pair">
          <Field label={karat ? 'الوزن بالجرام' : 'المبلغ بالجنيه'} error={tried ? amountBad : ''}>
            <AmountInput id="loan-amount" value={amount} onChange={setAmount} />
          </Field>
          {karat !== 0 && <KaratInput id="loan-karat" value={karat} onChange={setKarat} />}
        </div>
        <div className="pair">
          <Field label="تاريخ السلفة" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="loan-date" value={date} onChange={setDate} />
          </Field>
          <Field label="معاد السداد (اختياري)" error={tried ? dueBad : ''}>
            <DateInput id="loan-due" value={due} onChange={setDue} />
          </Field>
        </div>
        <Field label="ملاحظة (اختياري)">
          <input id="loan-note" value={note} maxLength={120} onChange={(e) => setNote(e.target.value)} />
        </Field>
      </Form>
    </Sheet>
  )
}

/** Pays the next installment, or part or all of a loan. */
export function PayForm({ target, update, today, onClose }: Common & { target: { installment: Installment } | { loan: Loan } }) {
  const loan = 'loan' in target ? target.loan : null
  const inst = 'installment' in target ? target.installment : null
  const [amount, setAmount] = useState(loan ? showAmount(loanLeft(loan), loan.karat) : amountToInput(inst!.amount))
  const karat = loan?.karat ?? 0
  const [date, setDate] = useState(today)
  const [tried, setTried] = useState(false)
  const value = readAmount(amount, karat)
  const bad = value === null ? amountError(karat) : loan && value > loanLeft(loan) ? `الباقي ${amountText(loanLeft(loan), karat)} بس` : ''
  const title = inst ? `دفع قسط ${inst.name}` : loan!.dir === 'borrowed' ? `سداد لـ ${loan!.person}` : `استلام من ${loan!.person}`

  return (
    <Sheet title={title} onClose={onClose}>
      <Form
        save={loan?.dir === 'lent' ? 'تسجيل الاستلام' : 'تسجيل الدفع'}
        onSubmit={() => {
          setTried(true)
          if (value === null || bad || !isDay(date)) return
          const add = <T extends Installment | Loan>(x: T): T => ({ ...x, payments: [...x.payments, { amount: value, date }] })
          update(
            (s) =>
              inst
                ? { ...s, installments: edit(s.installments, inst.id, (i) => (paidCount(i) < i.count ? add(i) : i)) }
                : { ...s, loans: edit(s.loans, loan!.id, (l) => (value <= loanLeft(l) ? add(l) : l)) },
            'اتسجلت الدفعة',
          )
          onClose()
        }}
      >
        {inst && (
          <p className="note">
            القسط رقم {paidCount(inst) + 1} من {inst.count}
          </p>
        )}
        <div className="pair">
          <Field label={karat ? 'الوزن بالجرام' : 'المبلغ بالجنيه'} error={tried ? bad : ''}>
            <AmountInput id="pay-amount" value={amount} onChange={setAmount} />
          </Field>
          <Field label="التاريخ" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="pay-date" value={date} onChange={setDate} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function BudgetForm({ category: start, state, update, onClose }: Common & { category?: string }) {
  const old = state.budgets.find((b) => b.category === start)
  const free = categoriesFor(state, 'expense').filter((c) => !state.budgets.some((b) => b.category === c))
  const [category, setCategory] = useState(start ?? '')
  const [custom, setCustom] = useState('')
  const [amount, setAmount] = useState(old ? amountToInput(old.amount) : '')
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const chosen = category || custom.trim()
  const taken = !old && state.budgets.some((b) => b.category === chosen)

  return (
    <Sheet title={old ? `ميزانية ${old.category}` : 'ميزانية لبند'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (value === null || !chosen || taken) return
          const next = { category: chosen, amount: value }
          update((s) => ({ ...s, budgets: s.budgets.some((b) => b.category === chosen) ? s.budgets.map((b) => (b.category === chosen ? next : b)) : [...s.budgets, next] }), 'اتحفظت الميزانية')
          onClose()
        }}
        onDelete={
          old &&
          (() => {
            update((s) => ({ ...s, budgets: s.budgets.filter((b) => b.category !== old.category) }), 'اتشالت الميزانية')
            onClose()
          })
        }
      >
        {!old && (
          <fieldset className="chips">
            <legend>البند</legend>
            {free.map((c) => (
              <button key={c} type="button" aria-pressed={c === category} onClick={() => setCategory(c === category ? '' : c)}>
                {c}
              </button>
            ))}
            {!category && <input id="budget-custom" aria-label="بند جديد" placeholder="أو اكتب بند جديد" maxLength={40} value={custom} onChange={(e) => setCustom(e.target.value)} />}
            {tried && (!chosen || taken) && <em role="alert">{taken ? 'البند ده ليه ميزانية بالفعل' : 'اختار البند'}</em>}
          </fieldset>
        )}
        <Field label="أقصى مبلغ في الشهر" error={tried && value === null ? BAD_AMOUNT : ''}>
          <AmountInput id="budget-amount" value={amount} onChange={setAmount} focus={!!old} />
        </Field>
      </Form>
    </Sheet>
  )
}

export function RecurringForm({ rule, update, today, onClose }: Common & { rule: Recurring }) {
  const [amount, setAmount] = useState(amountToInput(rule.amount))
  const [next, setNext] = useState(nextDate(rule))
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const dateBad = !isDay(next) ? BAD_DATE : next <= today ? 'اختار يوم بعد النهارده' : ''

  return (
    <Sheet title={rule.category} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (value === null || dateBad) return
          update(
            (s) => ({ ...s, recurring: edit(s.recurring, rule.id, (r) => ({ ...r, amount: value, ...(next === nextDate(r) ? {} : { start: next, done: 0 }) })) }),
            'اتحفظ البند المتكرر',
          )
          onClose()
        }}
        onDelete={() => {
          update((s) => ({ ...s, recurring: drop(s.recurring, rule.id) }), 'وقف التكرار')
          onClose()
        }}
      >
        <p className="note">التعديل بيبدأ من المرة الجاية، والحركات اللي اتسجلت قبل كده زي ما هي.</p>
        <div className="pair">
          <Field label="المبلغ بالجنيه" error={tried && value === null ? BAD_AMOUNT : ''}>
            <AmountInput id="rule-amount" value={amount} onChange={setAmount} />
          </Field>
          <Field label="المرة الجاية" error={tried ? dateBad : ''}>
            <DateInput id="rule-next" value={next} onChange={setNext} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function GoalForm({ goal, update, onClose }: Common & { goal?: Goal }) {
  const [name, setName] = useState(goal?.name ?? '')
  const [target, setTarget] = useState(goal?.target ? amountToInput(goal.target) : '')
  const [opening, setOpening] = useState(goal?.opening ? amountToInput(goal.opening) : '')
  const [tried, setTried] = useState(false)
  const t = readOptional(target)
  const o = readOptional(opening)
  const openingBad = o === null ? BAD_AMOUNT : goal && goalSaved({ ...goal, opening: o }) < 0 ? 'أقل من اللي اتسحب من الهدف' : ''

  return (
    <Sheet title={goal ? 'تعديل الهدف' : 'ادخار فلوس'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (!name.trim() || t === null || o === null || openingBad) return
          update((s) => ({ ...s, goals: put(s.goals, { id: goal?.id ?? newId(), name: name.trim(), target: t, opening: o, moves: goal?.moves ?? [] }) }), 'اتحفظ الهدف')
          onClose()
        }}
        onDelete={
          goal &&
          (() => {
            update((s) => ({ ...s, goals: drop(s.goals, goal.id) }), 'اتحذف الهدف وحركاته')
            onClose()
          })
        }
      >
        <Field label="بتحوّش لإيه؟" error={tried && !name.trim() ? 'اكتب اسم للهدف' : ''}>
          <input id="goal-name" value={name} maxLength={60} placeholder="طوارئ، المصيف، عربية" autoFocus={!goal} onChange={(e) => setName(e.target.value)} />
        </Field>
        <div className="pair">
          <Field label="عايز توصل لكام؟ (اختياري)" error={tried && t === null ? BAD_AMOUNT : ''}>
            <AmountInput id="goal-target" value={target} onChange={setTarget} />
          </Field>
          <Field label="معاك منه كام دلوقتي؟" hint="مش هيتخصم من الشهر" error={tried ? openingBad : ''}>
            <AmountInput id="goal-opening" value={opening} onChange={setOpening} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function MoveForm({ goal, update, today, onClose }: Common & { goal: Goal }) {
  const [dir, setDir] = useState<'in' | 'out'>('in')
  const [amount, setAmount] = useState('')
  const [date, setDate] = useState(today)
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const saved = goalSaved(goal)
  const bad = value === null ? BAD_AMOUNT : dir === 'out' && value > saved ? `فيه ${money(saved)} بس` : ''

  return (
    <Sheet title={goal.name} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (value === null || bad || !isDay(date)) return
          update((s) => ({ ...s, goals: edit(s.goals, goal.id, (g) => ({ ...g, moves: [...g.moves, { amount: value, date, dir }] })) }), dir === 'in' ? 'اتضاف للادخار' : 'اتسحب من الادخار')
          onClose()
        }}
      >
        <Segments label="إيداع أو سحب" value={dir} options={[['in', 'حوّشت'], ['out', 'سحبت']]} onChange={setDir} />
        <div className="pair">
          <Field label="المبلغ بالجنيه" hint={dir === 'in' ? 'هيتخصم من الباقي في الشهر' : 'هيرجع للباقي في الشهر'} error={tried ? bad : ''}>
            <AmountInput id="move-amount" value={amount} onChange={setAmount} focus />
          </Field>
          <Field label="التاريخ" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="move-date" value={date} onChange={setDate} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function GoldForm({ item, update, today, onClose }: Common & { item?: GoldItem }) {
  const [name, setName] = useState(item?.name ?? '')
  const [weight, setWeight] = useState(item ? gramsToInput(item.mg) : '')
  const [karat, setKarat] = useState<Karat>(item?.karat ?? 21)
  const [paid, setPaid] = useState(item?.paid ? amountToInput(item.paid) : '')
  const [date, setDate] = useState(item?.date ?? today)
  const [tried, setTried] = useState(false)
  const mg = parseGrams(weight)
  const cost = readOptional(paid)

  return (
    <Sheet title={item ? 'تعديل الدهب' : 'ادخار دهب'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (!name.trim() || mg === null || cost === null || !isDay(date)) return
          update((s) => ({ ...s, gold: put(s.gold, { id: item?.id ?? newId(), name: name.trim(), mg, karat, date, paid: cost, sold: item?.sold ?? null }) }), 'اتحفظ الدهب')
          onClose()
        }}
        onDelete={
          item &&
          (() => {
            update((s) => ({ ...s, gold: drop(s.gold, item.id) }), 'اتحذف الدهب')
            onClose()
          })
        }
      >
        <Field label="إيه هو؟" error={tried && !name.trim() ? 'اكتب اسم، زي سبيكة أو غوايش' : ''}>
          <input id="gold-name" value={name} maxLength={60} placeholder="سبيكة، غوايش، جنيه دهب" autoFocus={!item} onChange={(e) => setName(e.target.value)} />
        </Field>
        <div className="pair">
          <Field label="الوزن بالجرام" error={tried && mg === null ? BAD_WEIGHT : ''}>
            <AmountInput id="gold-weight" value={weight} onChange={setWeight} />
          </Field>
          <KaratInput id="gold-karat" value={karat} onChange={setKarat} />
          <Field label="دفعت فيه كام؟" hint="سيبه فاضي لو عندك من زمان أو هدية. اللي تكتبه هيتخصم من شهر الشراء." error={tried && cost === null ? BAD_AMOUNT : ''}>
            <AmountInput id="gold-paid" value={paid} onChange={setPaid} />
          </Field>
          <Field label="تاريخ الشراء" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="gold-date" value={date} onChange={setDate} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function SellForm({ item, update, today, onClose }: Common & { item: GoldItem }) {
  const [amount, setAmount] = useState('')
  const [date, setDate] = useState(today)
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  return (
    <Sheet title={`بيع ${item.name}`} onClose={onClose}>
      <Form
        save="تسجيل البيع"
        onSubmit={() => {
          setTried(true)
          if (value === null || !isDay(date)) return
          update((s) => ({ ...s, gold: edit(s.gold, item.id, (g) => ({ ...g, sold: { amount: value, date } })) }), 'اتسجل البيع')
          onClose()
        }}
      >
        <div className="pair">
          <Field label="بعته بكام؟" hint="هيضاف للداخل في شهر البيع" error={tried && value === null ? BAD_AMOUNT : ''}>
            <AmountInput id="sell-amount" value={amount} onChange={setAmount} focus />
          </Field>
          <Field label="التاريخ" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="sell-date" value={date} onChange={setDate} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

export function PriceForm({ state, update, today, onClose }: Common) {
  const [amount, setAmount] = useState(state.goldPrice ? amountToInput(state.goldPrice) : '')
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  return (
    <Sheet title="سعر الدهب" onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (value === null) return
          update((s) => ({ ...s, goldPrice: value, goldPriceDate: today }), 'اتحدّث سعر الدهب')
          onClose()
        }}
      >
        <Field label="سعر جرام عيار 21 بالجنيه" hint="باقي العيارات بتتحسب منه. السعر مش بيتحدّث لوحده." error={tried && value === null ? BAD_AMOUNT : ''}>
          <AmountInput id="gold-price" value={amount} onChange={setAmount} focus />
        </Field>
        {state.goldPriceDate && <p className="note">آخر تحديث {dayFull(state.goldPriceDate)}</p>}
      </Form>
    </Sheet>
  )
}

/** Where the month's "in" and "out" totals come from. */
export function MonthDetails({ state, month, onClose }: { state: State; month: string; onClose: () => void }) {
  const s = monthSummary(state, month)
  const lines = (title: string, total: number, rows: [string, number][]) => (
    <>
      <h3 className="sum">
        {title} <Money value={total} />
      </h3>
      <ul className="breakdown">
        {rows.filter(([, v]) => v > 0).map(([name, v]) => (
          <li key={name}>
            {name} <Money value={v} />
          </li>
        ))}
      </ul>
    </>
  )
  return (
    <Sheet title={monthName(month)} onClose={onClose}>
      {lines('الداخل', s.cashIn, [['دخل', s.income], ['سلف استلفتها', s.borrowed], ['سلف رجعت ليك', s.repaidToMe], ['من الادخار وبيع الدهب', s.unsaved]])}
      {lines('الخارج', s.cashOut, [['مصاريف', s.expenses], ['أقساط', s.installments], ['سلف سدّدتها', s.repaid], ['سلف سلّفتها', s.lent], ['ادخار وشراء دهب', s.saved]])}
      <p className="note">سلف الدهب بالجرام مش داخلة في الحساب ده.</p>
    </Sheet>
  )
}
