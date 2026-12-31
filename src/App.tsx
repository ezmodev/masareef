import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { alerts, applyRecurring, emptyState, monthOf, toDay, type Due, type Goal, type GoldItem, type Installment, type Loan, type LoanDir, type Recurring, type Tx, type TxType } from './domain'
import { Entry } from './Entry'
import { BudgetForm, GoalForm, GoldForm, InstallmentForm, LoanForm, MonthDetails, MoveForm, PayForm, PriceForm, RecurringForm, SellForm } from './forms'
import { announce } from './notify'
import { AlertsPanel, Settings } from './Panels'
import { sampleState } from './sample'
import { BudgetScreen, Home, InstallmentsScreen, LoansScreen, RecurringScreen, SavingsScreen, Transactions } from './screens'
import { useStore } from './store'
import { Icon, Segments, type IconName } from './ui'

const PREVIEW = import.meta.env.MODE === 'preview'

type Screen = 'home' | 'list' | 'budget' | 'recurring' | 'installments' | 'loans' | 'savings'
type Open =
  | { is: 'entry'; tx?: Tx; type?: TxType }
  | { is: 'installment'; item?: Installment }
  | { is: 'loan'; loan?: Loan; dir?: LoanDir }
  | { is: 'pay'; target: { installment: Installment } | { loan: Loan } }
  | { is: 'budget'; category?: string }
  | { is: 'recurring'; rule: Recurring }
  | { is: 'goal'; goal?: Goal }
  | { is: 'move'; goal: Goal }
  | { is: 'gold'; item?: GoldItem }
  | { is: 'sell'; item: GoldItem }
  | { is: 'price' }
  | { is: 'details' }
  | { is: 'alerts' }
  | { is: 'settings' }

const NAV: { to: Screen; also: Screen; label: string; icon: IconName }[] = [
  { to: 'home', also: 'list', label: 'الرئيسية', icon: 'home' },
  { to: 'budget', also: 'recurring', label: 'الميزانية', icon: 'budget' },
  { to: 'installments', also: 'loans', label: 'عليك وليك', icon: 'debts' },
  { to: 'savings', also: 'savings', label: 'الادخار', icon: 'save' },
]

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

export function App() {
  const today = useToday()
  const store = useStore(PREVIEW ? () => sampleState(today) : emptyState)
  const { state, update, undo, toast, problem } = store
  const [screen, showScreen] = useState<Screen>('home')
  const [month, setMonth] = useState(monthOf(today))
  const [open, setOpen] = useState<Open | null>(null)
  const list = useMemo(() => alerts(state, today), [state, today])

  useEffect(() => {
    if (applyRecurring(state, today) !== state) update((s) => applyRecurring(s, today))
  }, [state, today, update])
  useEffect(() => void announce(list), [list])
  useEffect(() => setMonth(monthOf(today)), [monthOf(today)])
  useEffect(() => void scrollTo(0, 0), [screen, open?.is === 'entry'])

  const setScreen = (next: Screen) => {
    store.setToast(null) // it could cover a button on the next screen
    showScreen(next)
  }
  const close = () => setOpen(null)
  const common = { state, update, today, onClose: close }
  const pay = (d: Due) => {
    const installment = state.installments.find((i) => i.id === d.id)
    const loan = state.loans.find((l) => l.id === d.id)
    if (d.kind === 'installment' && installment) setOpen({ is: 'pay', target: { installment } })
    else if (loan) setOpen({ is: 'pay', target: { loan } })
  }
  const addEntry = () => setOpen({ is: 'entry' })
  const editEntry = (tx: Tx) => setOpen({ is: 'entry', tx })

  const banners = (
    <>
      {PREVIEW && <p className="banner">نسخة تجربة ببيانات وهمية. تقدر تمسحها من الإعدادات.</p>}
      {problem === 'unsaved' && <p className="banner bad" role="alert">المتصفح مش قادر يحفظ البيانات. أي حاجة تسجلها دلوقتي ممكن تضيع لما تقفل الصفحة.</p>}
      {problem === 'damaged' && <p className="banner bad" role="alert">البيانات المحفوظة مش سليمة ومقدرناش نقراها. احتفظنا بنسخة منها، وتقدر تسترجع نسخة احتياطية من الإعدادات.</p>}
    </>
  )
  if (open?.is === 'entry')
    return (
      <div className="app">
        {banners}
        <Entry key={open.tx?.id ?? 'new'} {...common} tx={open.tx} type={open.type} />
      </div>
    )

  let sheet: ReactNode = null
  if (open?.is === 'installment') sheet = <InstallmentForm {...common} item={open.item} />
  if (open?.is === 'loan') sheet = <LoanForm {...common} loan={open.loan} dir={open.dir} />
  if (open?.is === 'pay') sheet = <PayForm {...common} target={open.target} />
  if (open?.is === 'budget') sheet = <BudgetForm {...common} category={open.category} />
  if (open?.is === 'recurring') sheet = <RecurringForm {...common} rule={open.rule} />
  if (open?.is === 'goal') sheet = <GoalForm {...common} goal={open.goal} />
  if (open?.is === 'move') sheet = <MoveForm {...common} goal={open.goal} />
  if (open?.is === 'gold') sheet = <GoldForm {...common} item={open.item} />
  if (open?.is === 'sell') sheet = <SellForm {...common} item={open.item} />
  if (open?.is === 'price') sheet = <PriceForm {...common} />
  if (open?.is === 'details') sheet = <MonthDetails state={state} month={month} onClose={close} />
  if (open?.is === 'alerts') {
    const budgets = () => {
      close()
      setScreen('budget')
    }
    sheet = <AlertsPanel list={list} onPay={pay} onBudget={budgets} onClose={close} />
  }
  if (open?.is === 'settings') sheet = <Settings store={store} today={today} onClose={close} />

  const bell = (
    <>
      <button type="button" className="round" aria-label={`التنبيهات (${list.length})`} onClick={() => setOpen({ is: 'alerts' })}>
        <Icon name="bell" />
        {list.length > 0 && <i className="dot" />}
      </button>
      <button type="button" className="round" aria-label="الإعدادات" onClick={() => setOpen({ is: 'settings' })}>
        <Icon name="gear" />
      </button>
    </>
  )
  const tabs = (options: [Screen, string][], label: string) => <Segments label={label} value={screen} options={options} onChange={setScreen} />
  const budgetTabs = tabs([['budget', 'ميزانية الشهر'], ['recurring', 'البنود المتكررة']], 'الميزانية')
  const debtTabs = tabs([['installments', 'الأقساط'], ['loans', 'السلف']], 'عليك وليك')
  const shared = { state, today, update, bell }

  return (
    <div className={`app on-${screen}`}>
      {banners}
      {screen === 'home' && (
        <Home state={state} today={today} month={month} setMonth={setMonth} bell={bell} onDetails={() => setOpen({ is: 'details' })} onBudget={() => setScreen('budget')} onPay={pay} onAdd={addEntry} onEdit={editEntry} onAll={() => setScreen('list')} />
      )}
      {screen === 'list' && <Transactions state={state} month={month} setMonth={setMonth} onEdit={editEntry} onAdd={addEntry} onBack={() => setScreen('home')} />}
      {screen === 'budget' && <BudgetScreen {...shared} tabs={budgetTabs} onEdit={(category) => setOpen({ is: 'budget', category })} />}
      {screen === 'recurring' && <RecurringScreen {...shared} tabs={budgetTabs} onEdit={(rule) => setOpen({ is: 'recurring', rule })} onAdd={addEntry} onInstallment={() => setScreen('installments')} />}
      {screen === 'installments' && (
        <InstallmentsScreen {...shared} tabs={debtTabs} onAdd={() => setOpen({ is: 'installment' })} onEdit={(item) => setOpen({ is: 'installment', item })} onPay={(installment) => setOpen({ is: 'pay', target: { installment } })} />
      )}
      {screen === 'loans' && <LoansScreen {...shared} tabs={debtTabs} onAdd={(dir) => setOpen({ is: 'loan', dir })} onEdit={(loan) => setOpen({ is: 'loan', loan })} onPay={(loan) => setOpen({ is: 'pay', target: { loan } })} />}
      {screen === 'savings' && (
        <SavingsScreen {...shared} onPrice={() => setOpen({ is: 'price' })} onGold={(item) => setOpen({ is: 'gold', item })} onSell={(item) => setOpen({ is: 'sell', item })} onGoal={(goal) => setOpen({ is: 'goal', goal })} onMove={(goal) => setOpen({ is: 'move', goal })} />
      )}
      <nav aria-label="الأقسام">
        {NAV.map((n, i) => (
          <button key={n.to} type="button" style={{ order: i < 2 ? 0 : 2 }} aria-current={screen === n.to || screen === n.also ? 'page' : undefined} onClick={() => setScreen(n.to)}>
            <Icon name={n.icon} />
            {n.label}
          </button>
        ))}
        <button type="button" className="add" style={{ order: 1 }} aria-label="حركة جديدة" onClick={addEntry}>
          <Icon name="plus" />
        </button>
      </nav>
      {sheet && <div key={open!.is}>{sheet}</div>}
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
}
