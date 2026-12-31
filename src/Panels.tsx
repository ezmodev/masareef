import { useState, type ChangeEvent } from 'react'
import { emptyState, parseState, type Alert, type Due } from './domain'
import { alertText } from './format'
import { askPermission, permission } from './notify'
import type { Store } from './store'
import { categoryIcon, Disc, Field, Sheet } from './ui'

const PREVIEW = import.meta.env.MODE === 'preview'

export function AlertsPanel({ list, onPay, onBudget, onClose }: { list: Alert[]; onPay: (d: Due) => void; onBudget: () => void; onClose: () => void }) {
  const [allowed, setAllowed] = useState(permission)
  return (
    <Sheet title="التنبيهات" onClose={onClose}>
      {list.length ? (
        <ul className="rows">
          {list.map((a) => {
            const { title, detail } = alertText(a)
            return (
              <li key={a.key} className="with-action">
                <Disc icon={a.level === 'budget' ? categoryIcon(a.title) : a.due?.kind === 'installment' ? 'phone' : a.due ? 'person' : 'budget'} tone={a.days <= 2 ? 'warn' : ''} />
                <span className="grow">
                  <strong>{title}</strong>
                  <small>{detail}</small>
                </span>
                <button type="button" className="primary" onClick={() => (a.due ? onPay(a.due) : onBudget())}>
                  {!a.due ? 'شوفها' : a.due.kind === 'lent' ? 'استلمت' : 'ادفع'}
                </button>
              </li>
            )
          })}
        </ul>
      ) : (
        <p className="quiet">مفيش حاجة مستحقة قريب.</p>
      )}
      {allowed === 'default' && (
        <button type="button" className="primary" onClick={async () => setAllowed(await askPermission())}>
          فعّل إشعارات الجهاز
        </button>
      )}
      <p className="note">
        {allowed === 'granted' && 'إشعارات الجهاز شغالة، وبتوصلك وقت ما التطبيق يكون مفتوح.'}
        {allowed === 'denied' && 'إشعارات الجهاز مقفولة لهذا الموقع. تقدر تفتحها من إعدادات المتصفح.'}
        {allowed === 'default' && 'الإشعارات بتوصلك وقت ما التطبيق يكون مفتوح.'}
        {allowed === 'unsupported' && (PREVIEW ? 'إشعارات الجهاز مش متاحة في نسخة التجربة، والتنبيهات بتظهر هنا.' : 'المتصفح ده مش بيدعم إشعارات الجهاز، والتنبيهات بتظهر هنا.')}
      </p>
    </Sheet>
  )
}

export function Settings({ store, today, onClose }: { store: Store; today: string; onClose: () => void }) {
  const { state, update, setToast } = store
  const [message, setMessage] = useState('')
  const [wiping, setWiping] = useState(false)
  const text = () => JSON.stringify(state, null, 1)

  const download = () => {
    const url = URL.createObjectURL(new Blob([text()], { type: 'application/json' }))
    const a = document.createElement('a')
    a.href = url
    a.download = `masareef-${today}.json`
    a.click()
    setTimeout(() => URL.revokeObjectURL(url), 10000)
  }
  const copy = () =>
    navigator.clipboard.writeText(text()).then(
      () => setMessage('اتنسخت النسخة الاحتياطية. الصقها في مكان آمن.'),
      () => setMessage('المتصفح منع النسخ.'),
    )
  const restore = async (e: ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    e.target.value = ''
    if (!file) return
    try {
      const next = parseState(JSON.parse(await file.text()))
      if (!next) throw new Error('not a backup')
      update(() => next, 'رجعت بيانات النسخة الاحتياطية')
      onClose()
    } catch {
      setMessage('الملف ده مش نسخة احتياطية سليمة من التطبيق، وبياناتك زي ما هي.')
    }
  }

  return (
    <Sheet title="الإعدادات" onClose={onClose}>
      <Field label="فكّرني قبل المعاد بـ">
        <select id="lead" value={state.leadDays} onChange={(e) => update((s) => ({ ...s, leadDays: Number(e.target.value) }))}>
          {[...new Set([0, 1, 2, 3, 5, 7, 14, state.leadDays])].sort((a, b) => a - b).map((n) => (
            <option key={n} value={n}>
              {n === 0 ? 'يوم المعاد نفسه' : n === 1 ? 'يوم' : n === 2 ? 'يومين' : n <= 10 ? `${n} أيام` : `${n} يوم`}
            </option>
          ))}
        </select>
      </Field>
      <h3>النسخة الاحتياطية</h3>
      <p className="note">بياناتك محفوظة على الجهاز ده بس ومش بتتبعت لأي حد. لو مسحت بيانات المتصفح هتضيع، فاحتفظ بنسخة.</p>
      <div className="buttons">
        {!PREVIEW && (
          <button type="button" className="secondary" onClick={download}>
            تنزيل نسخة
          </button>
        )}
        <button type="button" className="secondary" onClick={copy}>
          نسخ البيانات
        </button>
        <label className="secondary">
          استرجاع من ملف
          <input id="restore" type="file" accept="application/json,.json" onChange={restore} />
        </label>
      </div>
      {message && (
        <p className="note" role="status">
          {message}
        </p>
      )}
      <h3>مسح البيانات</h3>
      {wiping ? (
        <div className="buttons">
          <button
            type="button"
            className="danger"
            onClick={() => {
              update(() => emptyState(), 'اتمسحت كل البيانات')
              onClose()
            }}
          >
            أيوه، امسح كل حاجة
          </button>
          <button type="button" className="secondary" onClick={() => setWiping(false)}>
            لا
          </button>
        </div>
      ) : (
        <button type="button" className="danger" onClick={() => { setToast(null); setWiping(true) }}>
          مسح كل البيانات
        </button>
      )}
    </Sheet>
  )
}
