import { useEffect, useRef, type ReactNode } from 'react'
import { CURRENCY, num } from './format'

const PATHS = {
  home: 'M4 11l8-7 8 7v9h-5v-6H9v6H4z',
  list: 'M4 6h16M4 12h16M4 18h10',
  card: 'M3 6h18v12H3zM3 10h18M7 15h4',
  people: 'M8 12a3.5 3.5 0 100-7 3.5 3.5 0 000 7zM2 20c0-4 3-6 6-6s6 2 6 6M16 5a3.5 3.5 0 010 7M18 14c2.5.7 4 2.7 4 6',
  bell: 'M6 17V11a6 6 0 1112 0v6l2 2H4zM10 21h4',
  gear: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.5v5M9 14.5v5',
  plus: 'M12 5v14M5 12h14',
  next: 'M14 6l-6 6 6 6',
  prev: 'M10 6l6 6-6 6',
  close: 'M6 6l12 12M18 6L6 18',
  check: 'M5 12.5l4.5 4.5L19 7.5',
}
export const Icon = ({ name }: { name: keyof typeof PATHS }) => (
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

export const Meter = ({ value, max }: { value: number; max: number }) => (
  <div className="meter" aria-hidden="true">
    <i style={{ width: `${max ? Math.min(100, (value / max) * 100) : 0}%` }} />
  </div>
)
