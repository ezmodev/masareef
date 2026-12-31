import { useEffect, useRef, type ReactNode } from 'react'
import { CURRENCY, gramsNum, num } from './format'

const PATHS = {
  home: 'M4 11l8-7 8 7v9h-5v-6H9v6H4z',
  budget: 'M4 6h16M4 12h16M4 18h16M9 4v4M15 10v4M7 16v4',
  debts: 'M12 4v16M8 20h8M5 7h14M5 7l-3 7a3.2 3.2 0 006 0zM19 7l-3 7a3.2 3.2 0 006 0z',
  save: 'M5 16l2-6h10l2 6zM2 21l1.5-5h7L12 21zM12 21l1.5-5h7L22 21z',
  plus: 'M12 5v14M5 12h14',
  bell: 'M6 17V11a6 6 0 1112 0v6l2 2H4zM10 21h4',
  back: 'M9 5l7 7-7 7',
  house: 'M4 11l8-7 8 7v9H4zM10 20v-6h4v6',
  food: 'M7 3v8M4 3v5a3 3 0 006 0V3M7 11v10M17 3c-3 2-3 8 0 10v8V3',
  bus: 'M5 5h14v12H5zM5 11h14M8 17v3M16 17v3',
  bill: 'M6 3h12v18l-3-2-3 2-3-2-3 2zM9 8h6M9 12h6',
  fun: 'M4 8h13v6a5 5 0 01-5 5H9a5 5 0 01-5-5zM17 10h2a2 2 0 010 4h-2M8 5V3M12 5V3',
  health: 'M12 20C5 15 3 12 3 8.5A4.5 4.5 0 0112 7a4.5 4.5 0 019 1.5C21 12 19 15 12 20z',
  phone: 'M7 3h10v18H7zM11 18h2',
  washer: 'M5 3h14v18H5zM12 17a4 4 0 100-8 4 4 0 000 8zM8 6h1',
  cash: 'M3 7h18v10H3zM12 14.5a2.5 2.5 0 100-5 2.5 2.5 0 000 5z',
  person: 'M12 11a4 4 0 100-8 4 4 0 000 8zM4 21c0-5 4-7 8-7s8 2 8 7',
  repeat: 'M4 12V9a3 3 0 013-3h12M16 3l3 3-3 3M20 12v3a3 3 0 01-3 3H5M8 21l-3-3 3-3',
  del: 'M3 12l6-6h12v12H9zM12 10l5 4M17 10l-5 4',
  wage: 'M4 8h16v11H4zM9 8V5h6v3M4 13h16',
  check: 'M5 12.5l4.5 4.5L19 7.5',
  net: 'M4 10c5-4.5 11-4.5 16 0M7 14c3-2.5 7-2.5 10 0M12 18h.01',
  gear: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.5v5M9 14.5v5',
  next: 'M14 6l-6 6 6 6',
  prev: 'M10 6l6 6-6 6',
  close: 'M6 6l12 12M18 6L6 18',
  tag: 'M4 12V4h8l8 8-8 8zM8 8h.01',
  school: 'M2 9l10-5 10 5-10 5zM6 11v5c3 3 9 3 12 0v-5',
  shirt: 'M8 4L3 8l2 4 2-1v9h10v-9l2 1 2-4-5-4c-1 3-7 3-8 0z',
  gift: 'M4 9h16v4H4zM6 13v8h12v-8M12 9v12M12 9C8 9 7 4 10 4c2 0 2 5 2 5s0-5 2-5c3 0 2 5-2 5',
  list: 'M4 6h16M4 12h16M4 18h10',
}
export type IconName = keyof typeof PATHS
export const Icon = ({ name }: { name: IconName }) => (
  <svg className="icon" viewBox="0 0 24 24" aria-hidden="true">
    <path d={PATHS[name]} />
  </svg>
)

export const Money = ({ value, sign }: { value: number; sign?: '+' | '−' }) => (
  <span className="money">
    <bdi dir="ltr">
      {sign ?? (value < 0 ? '−' : '')}
      {num(Math.abs(value))}
    </bdi>{' '}
    <small>{CURRENCY}</small>
  </span>
)

export function Sheet({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null)
  useEffect(() => {
    const d = ref.current!
    if (!d.open) d.showModal()
  }, [])
  return (
    <dialog ref={ref} aria-label={title} onClose={onClose} onCancel={(e) => e.target !== e.currentTarget && e.stopPropagation()}>
      <header>
        <h2>{title}</h2>
        <button type="button" className="round" aria-label="إغلاق" onClick={onClose}>
          <Icon name="close" />
        </button>
      </header>
      {children}
    </dialog>
  )
}

export const Field = ({ label, hint, error, children }: { label: string; hint?: string; error?: string; children: ReactNode }) => (
  <label className="field">
    <span>{label}</span>
    {children}
    {error ? <em role="alert">{error}</em> : hint && <small>{hint}</small>}
  </label>
)

export function Segments<T extends string>({ value, options, onChange, label }: { value: T; options: [T, string][]; onChange: (v: T) => void; label: string }) {
  return (
    <div className="segments" role="group" aria-label={label}>
      {options.map(([v, text]) => (
        <button key={v} type="button" aria-pressed={v === value} onClick={() => onChange(v)}>
          {text}
        </button>
      ))}
    </div>
  )
}

export const Empty = ({ title, text, action, onAction }: { title: string; text: string; action?: string; onAction?: () => void }) => (
  <div className="empty">
    <h3>{title}</h3>
    <p>{text}</p>
    {action && (
      <button type="button" className="primary" onClick={onAction}>
        {action}
      </button>
    )}
  </div>
)

const CATEGORY_ICONS: Record<string, IconName> = {
  'أكل وبقالة': 'food', مواصلات: 'bus', 'سكن وإيجار': 'house', فواتير: 'bill', 'موبايل ونت': 'net', صحة: 'health', تعليم: 'school',
  لبس: 'shirt', خروجات: 'fun', 'هدايا ومناسبات': 'gift', مرتب: 'wage', 'شغل حر': 'cash', إيجار: 'house', أرباح: 'cash',
}
export const categoryIcon = (category: string) => CATEGORY_ICONS[category] ?? 'tag'

export const Disc = ({ icon, tone = '' }: { icon: IconName; tone?: '' | 'in' | 'gold' | 'warn' }) => (
  <span className={`disc ${tone}`}>
    <Icon name={icon} />
  </span>
)

export const Grams = ({ mg }: { mg: number }) => (
  <span className="money">
    <bdi dir="ltr">{gramsNum(mg)}</bdi> <small>جم</small>
  </span>
)

export const Top = ({ title, onBack, children }: { title: string; onBack?: () => void; children?: ReactNode }) => (
  <header className="top">
    {onBack && (
      <button type="button" className="round back" aria-label="رجوع" onClick={onBack}>
        <Icon name="back" />
      </button>
    )}
    <h1>{title}</h1>
    {children}
  </header>
)

export const AddButton = ({ text, onClick }: { text: string; onClick: () => void }) => (
  <button type="button" className="add-row" onClick={onClick}>
    <Icon name="plus" />
    {text}
  </button>
)
