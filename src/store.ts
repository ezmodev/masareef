import { useCallback, useEffect, useRef, useState } from 'react'
import { emptyState, parseState, type State } from './domain'

const KEY = 'masareef:v1'
const DAMAGED_KEY = 'masareef:damaged'
export type Problem = '' | 'damaged' | 'unsaved'

function load(fallback: () => State): { state: State; problem: Problem } {
  let raw: string | null
  try {
    raw = localStorage.getItem(KEY)
  } catch {
    return { state: fallback(), problem: 'unsaved' }
  }
  if (raw === null) return { state: fallback(), problem: '' }
  try {
    const state = parseState(JSON.parse(raw))
    if (state) return { state, problem: '' }
  } catch {
    // Not JSON: handled as damaged below.
  }
  try {
    localStorage.setItem(DAMAGED_KEY, raw) // keep the original before anything overwrites it
  } catch {
    // Nowhere to copy it to.
  }
  return { state: fallback(), problem: 'damaged' }
}

export interface Toast {
  text: string
  undo?: State
}

export function useStore(initial: () => State = emptyState) {
  const [first] = useState(() => load(initial))
  const [state, setState] = useState(first.state)
  const [problem, setProblem] = useState(first.problem)
  const [toast, setToast] = useState<Toast | null>(null)
  const current = useRef(state)

  const write = useCallback((next: State) => {
    current.current = next
    setState(next)
    try {
      localStorage.setItem(KEY, JSON.stringify(next))
      setProblem((p) => (p === 'unsaved' ? '' : p))
    } catch {
      setProblem('unsaved')
    }
  }, [])

  const update = useCallback(
    (change: (s: State) => State, text?: string) => {
      const before = current.current
      write(change(before))
      if (text) setToast({ text, undo: before })
    },
    [write],
  )
  const undo = useCallback(() => {
    if (toast?.undo) write(toast.undo)
    setToast(null)
  }, [toast, write])

  useEffect(() => {
    // Another tab saved: take its version, so this one cannot overwrite it with older data.
    const onStorage = (e: StorageEvent) => {
      if (e.key !== KEY && e.key !== null) return
      const next = load(emptyState)
      if (next.problem) return
      current.current = next.state
      setState(next.state)
      setToast(null)
    }
    addEventListener('storage', onStorage)
    navigator.storage?.persist?.().catch(() => {})
    return () => removeEventListener('storage', onStorage)
  }, [])

  useEffect(() => {
    if (!toast) return
    const t = setTimeout(() => setToast(null), 7000)
    return () => clearTimeout(t)
  }, [toast])

  return { state, update, undo, toast, setToast, problem }
}
export type Store = ReturnType<typeof useStore>
export type Update = Store['update']
