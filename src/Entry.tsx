import { useState } from 'react'
import { amountToInput, categoriesFor, isDay, parseAmount, type Recurring, type State, type Tx, type TxType } from './domain'
import { drop, newId, put } from './records'
import type { Update } from './store'
import { categoryIcon, Icon, Top } from './ui'

const KEYS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'del']
const NEW = '\u0000new'

/** The full-screen form for one income or expense. */
export function Entry({ tx, type: startType = 'expense', state, update, today, onClose }: { tx?: Tx; type?: TxType; state: State; update: Update; today: string; onClose: () => void }) {
  const [type, setType] = useState<TxType>(tx?.type ?? startType)
  const [amount, setAmount] = useState(tx ? amountToInput(tx.amount) : '')
  const [category, setCategory] = useState(tx?.category ?? '')
  const [custom, setCustom] = useState('')
  const [date, setDate] = useState(tx?.date ?? today)
  const [note, setNote] = useState(tx?.note ?? '')
  const [noting, setNoting] = useState(!!tx?.note)
  const [repeat, setRepeat] = useState(false)
  const [all, setAll] = useState(false)
  const [tried, setTried] = useState(false)

  const value = parseAmount(amount)
  const chosen = category === NEW ? custom.trim() : category
  const problem = value === null ? 'اكتب المبلغ' : !chosen ? (type === 'income' ? 'اختار مصدر الدخل' : 'اختار البند') : !isDay(date) ? 'اختار تاريخ صحيح' : ''

  // The five most used come first; the rest are behind "المزيد".
  const uses = (c: string) => state.txs.reduce((n, t) => n + Number(t.type === type && t.category === c), 0)
  const sorted = categoriesFor(state, type).sort((a, b) => uses(b) - uses(a))
  const shown = all ? sorted : [...new Set([...sorted.slice(0, 5), ...(category && category !== NEW ? [category] : [])])]

  const press = (key: string) =>
    setAmount((a) => {
      if (key === 'del') return a.slice(0, -1)
      if (key === '.') return a.includes('.') ? a : `${a || '0'}.`
      if (/\.\d\d$/.test(a) || a.length >= 9) return a
      return a === '0' ? key : a + key
    })

  const save = () => {
    setTried(true)
    if (problem || value === null) return
    const next: Tx = { id: tx?.id ?? newId(), type, amount: value, date, category: chosen, note: note.trim() }
    const rule: Recurring = { id: newId(), type, amount: value, category: chosen, note: next.note, start: date, done: 1 }
    update((s) => ({ ...s, txs: put(s.txs, next), recurring: repeat ? [...s.recurring, rule] : s.recurring }), type === 'income' ? 'اتسجل الدخل' : 'اتسجل المصروف')
    onClose()
  }

  return (
    <form
      className={`entry ${type}`}
      noValidate
      onSubmit={(e) => {
        e.preventDefault()
        save()
      }}
    >
      <div className="field-color">
        <Top title={tx ? 'تعديل الحركة' : 'حركة جديدة'} onBack={onClose}>
          {tx && (
            <button
              type="button"
              className="plain"
              onClick={() => {
                update((s) => ({ ...s, txs: drop(s.txs, tx.id) }), 'اتحذفت الحركة')
                onClose()
              }}
            >
              حذف
            </button>
          )}
        </Top>
        <div className="kind" role="group" aria-label="نوع الحركة">
          {(['expense', 'income'] as const).map((t) => (
            <button
              key={t}
              type="button"
              aria-pressed={t === type}
              onClick={() => {
                if (t === type) return
                setType(t)
                setCategory('')
              }}
            >
              {t === 'expense' ? 'مصروف' : 'دخل'}
            </button>
          ))}
        </div>
        <label className="figure">
          {/* The keypad below replaces the phone keyboard; a real keyboard still types here. */}
          <input id="entry-amount" aria-label="المبلغ بالجنيه" inputMode="none" autoComplete="off" autoFocus dir="ltr" placeholder="0" value={amount} style={{ width: `${Math.max(1, amount.length) * 0.72 + 0.3}em` }} onChange={(e) => setAmount(e.target.value)} />
          <span>جنيه</span>
        </label>
      </div>
      <div className="entry-body">
        <div className="tiles" role="group" aria-label={type === 'income' ? 'مصدر الدخل' : 'البند'}>
          {shown.map((c) => (
            <button key={c} type="button" aria-pressed={c === category} onClick={() => setCategory(c)}>
              <Icon name={categoryIcon(c)} />
              <span>{c}</span>
            </button>
          ))}
          {all ? (
            <button type="button" aria-pressed={category === NEW} onClick={() => setCategory(NEW)}>
              <Icon name="plus" />
              <span>جديد</span>
            </button>
          ) : (
            <button type="button" onClick={() => setAll(true)}>
              <Icon name="list" />
              <span>المزيد</span>
            </button>
          )}
        </div>
        {category === NEW && <input id="entry-custom" aria-label="الاسم الجديد" placeholder={type === 'income' ? 'اسم مصدر الدخل' : 'اسم البند'} maxLength={40} autoFocus value={custom} onChange={(e) => setCustom(e.target.value)} />}
        <div className="extras">
          <input id="entry-date" type="date" aria-label="التاريخ" value={date} onChange={(e) => setDate(e.target.value)} />
          {!tx && (
            <button type="button" aria-pressed={repeat} aria-label="كرّرها كل شهر" onClick={() => setRepeat(!repeat)}>
              <Icon name="repeat" />
              كل شهر
            </button>
          )}
          <button type="button" aria-expanded={noting} onClick={() => setNoting(!noting)}>
            ملاحظة
          </button>
          {noting && <input id="entry-note" aria-label="ملاحظة" placeholder="اكتب ملاحظة" autoFocus={!tx} maxLength={120} value={note} onChange={(e) => setNote(e.target.value)} />}
        </div>
        <div className="keypad" dir="ltr">
          {KEYS.map((k) => (
            <button key={k} type="button" aria-label={k === 'del' ? 'مسح رقم' : undefined} onClick={() => press(k)}>
              {k === 'del' ? <Icon name="del" /> : k}
            </button>
          ))}
        </div>
      </div>
      <div className="entry-save">
        {tried && problem && <em role="alert">{problem}</em>}
        <button type="submit" className="primary">
          {tx ? 'احفظ التعديل' : type === 'income' ? 'سجّل الدخل' : 'سجّل المصروف'}
        </button>
      </div>
    </form>
  )
}
