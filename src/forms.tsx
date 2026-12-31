import { useState, type FormEvent, type ReactNode } from 'react'
import {
  addMonths, amountToInput, categoriesFor, isDay, loanLeft, MAX_INSTALLMENTS, paidCount, parseAmount,
  type Installment, type Loan, type LoanDir, type State, type Tx, type TxType,
} from './domain'
import { dayFull, money } from './format'
import type { Update } from './store'
import { Field, Segments, Sheet } from './ui'

const NEW = '\u0000new'
const BAD_AMOUNT = 'اكتب مبلغ صحيح، زي 250 أو 99.50'
const BAD_DATE = 'اختار تاريخ صحيح'
const newId = () => Array.from(crypto.getRandomValues(new Uint8Array(12)), (b) => b.toString(16).padStart(2, '0')).join('')
/** Replaces the record with the same id, or adds it at the end. */
const put = <T extends { id: string }>(xs: T[], x: T) => (xs.some((o) => o.id === x.id) ? xs.map((o) => (o.id === x.id ? x : o)) : [...xs, x])
const drop = <T extends { id: string }>(xs: T[], id: string) => xs.filter((o) => o.id !== id)

const readCount = (s: string) => {
  const p = s.trim() === '0' || s.trim() === '٠' ? 0 : parseAmount(s)
  return p !== null && p % 100 === 0 && p / 100 <= MAX_INSTALLMENTS ? p / 100 : null
}

interface Common {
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

export function TxForm({ tx, type: startType = 'expense', state, update, today, onClose }: Common & { tx?: Tx; type?: TxType }) {
  const [type, setType] = useState<TxType>(tx?.type ?? startType)
  const [amount, setAmount] = useState(tx ? amountToInput(tx.amount) : '')
  const [category, setCategory] = useState(tx?.category ?? '')
  const [custom, setCustom] = useState('')
  const [date, setDate] = useState(tx?.date ?? today)
  const [note, setNote] = useState(tx?.note ?? '')
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const chosen = category === NEW ? custom.trim() : category

  return (
    <Sheet title={tx ? 'تعديل الحركة' : 'حركة جديدة'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (value === null || !chosen || !isDay(date)) return
          const next: Tx = { id: tx?.id ?? newId(), type, amount: value, date, category: chosen, note: note.trim() }
          update((s) => ({ ...s, txs: put(s.txs, next) }), type === 'income' ? 'اتسجل الدخل' : 'اتسجل المصروف')
          onClose()
        }}
        onDelete={
          tx &&
          (() => {
            update((s) => ({ ...s, txs: drop(s.txs, tx.id) }), 'اتحذفت الحركة')
            onClose()
          })
        }
      >
        <Segments
          label="نوع الحركة"
          value={type}
          options={[['expense', 'مصروف'], ['income', 'دخل']]}
          onChange={(t) => {
            setType(t)
            setCategory('')
          }}
        />
        <Field label="المبلغ بالجنيه" error={tried && value === null ? BAD_AMOUNT : ''}>
          <AmountInput id="tx-amount" value={amount} onChange={setAmount} focus={!tx} />
        </Field>
        <fieldset className="chips">
          <legend>{type === 'income' ? 'مصدر الدخل' : 'البند'}</legend>
          {categoriesFor(state, type).map((c) => (
            <button key={c} type="button" aria-pressed={c === category} onClick={() => setCategory(c)}>
              {c}
            </button>
          ))}
          <button type="button" aria-pressed={category === NEW} onClick={() => setCategory(NEW)}>
            + جديد
          </button>
          {tried && !chosen && <em role="alert">{type === 'income' ? 'اختار مصدر الدخل' : 'اختار البند'}</em>}
        </fieldset>
        {category === NEW && (
          <Field label={type === 'income' ? 'اسم المصدر الجديد' : 'اسم البند الجديد'}>
            <input id="tx-custom" value={custom} maxLength={40} autoFocus onChange={(e) => setCustom(e.target.value)} />
          </Field>
        )}
        <div className="pair">
          <Field label="التاريخ" error={tried && !isDay(date) ? BAD_DATE : ''}>
            <DateInput id="tx-date" value={date} onChange={setDate} />
          </Field>
          <Field label="ملاحظة (اختياري)">
            <input id="tx-note" value={note} maxLength={120} onChange={(e) => setNote(e.target.value)} />
          </Field>
        </div>
      </Form>
    </Sheet>
  )
}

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
  const [person, setPerson] = useState(loan?.person ?? '')
  const [amount, setAmount] = useState(loan ? amountToInput(loan.amount) : '')
  const [date, setDate] = useState(loan?.date ?? today)
  const [due, setDue] = useState(loan?.due ?? '')
  const [note, setNote] = useState(loan?.note ?? '')
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const repaid = loan ? loan.amount - loanLeft(loan) : 0
  const amountBad = value === null ? BAD_AMOUNT : value < repaid ? `اتسدد منها ${money(repaid)} بالفعل` : ''
  const dueBad = due && !isDay(due) ? BAD_DATE : due && due < date ? 'معاد السداد قبل تاريخ السلفة' : ''

  return (
    <Sheet title={loan ? 'تعديل السلفة' : 'سلفة جديدة'} onClose={onClose}>
      <Form
        onSubmit={() => {
          setTried(true)
          if (!person.trim() || value === null || amountBad || dueBad || !isDay(date)) return
          const next: Loan = { id: loan?.id ?? newId(), dir, person: person.trim(), amount: value, date, due, note: note.trim(), payments: loan?.payments ?? [] }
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
        <Field label="المبلغ بالجنيه" error={tried ? amountBad : ''}>
          <AmountInput id="loan-amount" value={amount} onChange={setAmount} />
        </Field>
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
  const [amount, setAmount] = useState(amountToInput(loan ? loanLeft(loan) : inst!.amount))
  const [date, setDate] = useState(today)
  const [tried, setTried] = useState(false)
  const value = parseAmount(amount)
  const bad = value === null ? BAD_AMOUNT : loan && value > loanLeft(loan) ? `الباقي ${money(loanLeft(loan))} بس` : ''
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
                ? { ...s, installments: s.installments.map((i) => (i.id === inst.id && paidCount(i) < i.count ? add(i) : i)) }
                : { ...s, loans: s.loans.map((l) => (l.id === loan!.id && value <= loanLeft(l) ? add(l) : l)) },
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
          <Field label="المبلغ بالجنيه" error={tried ? bad : ''}>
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
