import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { Dashboard } from './Dashboard'
import { alerts, emptyState, monthOf, toDay, type Due, type Installment, type Loan, type LoanDir, type Tx, type TxType } from './domain'
import { InstallmentForm, LoanForm, PayForm, TxForm } from './forms'
import { Installments, Loans, Transactions } from './Lists'
import { announce } from './notify'
import { AlertsPanel, Settings } from './Panels'
import { sampleState } from './sample'
import { useStore } from './store'
import { Icon } from './ui'

const PREVIEW = import.meta.env.MODE === 'preview'

type Tab = 'home' | 'list' | 'installments' | 'loans'
type Open =
  | { is: 'tx'; tx?: Tx; type?: TxType }
  | { is: 'installment'; item?: Installment }
  | { is: 'loan'; loan?: Loan; dir?: LoanDir }
  | { is: 'pay'; target: { installment: Installment } | { loan: Loan } }
  | { is: 'alerts' }
  | { is: 'settings' }

/** Today's date, kept right when the app stays open past midnight. */
function useToday() {
  const [today, setToday] = useState(() => toDay(new Date()))
  useEffect(() => {
    const check = () => setToday(toDay(new Date()))
    const timer = setInterval(check, 60000)
    document.addEventListener('visibilitychange', check)
    return () => {
      clearInterval(timer)
      document.removeEventListener('visibilitychange', check)
    }
  }, [])
  return today
}

const TABS: [Tab, string, 'home' | 'list' | 'card' | 'people'][] = [
  ['home', 'الرئيسية', 'home'],
  ['list', 'الحركات', 'list'],
  ['installments', 'الأقساط', 'card'],
  ['loans', 'السلف', 'people'],
]

export function App() {
  const today = useToday()
  const store = useStore(PREVIEW ? () => sampleState(today) : emptyState)
  const { state, update, undo, toast, problem } = store
  const [tab, setTab] = useState<Tab>('home')
  const [month, setMonth] = useState(monthOf(today))
  const [open, setOpen] = useState<Open | null>(null)
  const list = useMemo(() => alerts(state, today), [state, today])

  useEffect(() => void announce(list), [list])
  useEffect(() => setMonth(monthOf(today)), [monthOf(today)])
  useEffect(() => scrollTo(0, 0), [tab])

  const close = () => setOpen(null)
  const common = { state, update, today, onClose: close }
  const pay = (d: Due) => {
    const installment = state.installments.find((i) => i.id === d.id)
    const loan = state.loans.find((l) => l.id === d.id)
    if (d.kind === 'installment' && installment) setOpen({ is: 'pay', target: { installment } })
    else if (loan) setOpen({ is: 'pay', target: { loan } })
  }
  const addTx = () => setOpen({ is: 'tx' })
  const editTx = (tx: Tx) => setOpen({ is: 'tx', tx })

  let sheet: ReactNode = null
  if (open?.is === 'tx') sheet = <TxForm key="tx" {...common} tx={open.tx} type={open.type} />
  if (open?.is === 'installment') sheet = <InstallmentForm key="installment" {...common} item={open.item} />
  if (open?.is === 'loan') sheet = <LoanForm key="loan" {...common} loan={open.loan} dir={open.dir} />
  if (open?.is === 'pay') sheet = <PayForm key="pay" {...common} target={open.target} />
  if (open?.is === 'alerts') sheet = <AlertsPanel key="alerts" list={list} onPay={pay} onClose={close} />
  if (open?.is === 'settings') sheet = <Settings key="settings" store={store} today={today} onClose={close} />

  return (
    <div className={`app on-${tab}`}>
      <header className="top">
        <strong>مصاريف</strong>
        <button type="button" className="round" aria-label={`التنبيهات (${list.length})`} onClick={() => setOpen({ is: 'alerts' })}>
          <Icon name="bell" />
          {list.length > 0 && <b>{list.length}</b>}
        </button>
        <button type="button" className="round" aria-label="الإعدادات" onClick={() => setOpen({ is: 'settings' })}>
          <Icon name="gear" />
        </button>
      </header>
      {PREVIEW && <p className="banner">نسخة تجربة ببيانات وهمية. تقدر تمسحها من الإعدادات وتجرب بأرقامك.</p>}
      {problem === 'unsaved' && <p className="banner bad" role="alert">المتصفح مش قادر يحفظ البيانات. أي حاجة تسجلها دلوقتي ممكن تضيع لما تقفل الصفحة.</p>}
      {problem === 'damaged' && <p className="banner bad" role="alert">البيانات المحفوظة مش سليمة ومقدرناش نقراها. احتفظنا بنسخة منها، وتقدر تسترجع نسخة احتياطية من الإعدادات.</p>}
      <main>
        {tab === 'home' && <Dashboard state={state} today={today} month={month} setMonth={setMonth} onPay={pay} onAdd={addTx} onEdit={editTx} onAll={() => setTab('list')} />}
        {tab === 'list' && <Transactions state={state} month={month} setMonth={setMonth} onEdit={editTx} onAdd={addTx} />}
        {tab === 'installments' && (
          <Installments state={state} today={today} update={update} onAdd={() => setOpen({ is: 'installment' })} onEdit={(item) => setOpen({ is: 'installment', item })} onPay={(installment) => setOpen({ is: 'pay', target: { installment } })} />
        )}
        {tab === 'loans' && (
          <Loans state={state} today={today} update={update} onAdd={(dir) => setOpen({ is: 'loan', dir })} onEdit={(loan) => setOpen({ is: 'loan', loan })} onPay={(loan) => setOpen({ is: 'pay', target: { loan } })} />
        )}
      </main>
      <nav aria-label="الأقسام">
        {TABS.slice(0, 2).map(tabButton)}
        <button type="button" className="add" aria-label="حركة جديدة" onClick={addTx}>
          <Icon name="plus" />
        </button>
        {TABS.slice(2).map(tabButton)}
      </nav>
      {sheet}
      {toast && (
        <div className="toast" role="status">
          <span>{toast.text}</span>
          {toast.undo && (
            <button type="button" onClick={undo}>
              تراجع
            </button>
          )}
        </div>
      )}
    </div>
  )

  function tabButton([id, label, icon]: (typeof TABS)[number]) {
    return (
      <button key={id} type="button" aria-current={tab === id ? 'page' : undefined} onClick={() => setTab(id)}>
        <Icon name={icon} />
        {label}
      </button>
    )
  }
}
