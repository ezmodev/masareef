import type { Alert } from './domain'
import { alertText } from './format'

const SENT_KEY = 'masareef:notified'
export type Permission = NotificationPermission | 'unsupported'

export const permission = (): Permission =>
  import.meta.env.MODE === 'preview' || !('Notification' in window) || !('serviceWorker' in navigator) ? 'unsupported' : Notification.permission

export async function askPermission(): Promise<Permission> {
  return permission() === 'default' ? Notification.requestPermission() : permission()
}

/** Announces each alert once, and again only when it becomes more urgent. */
export async function announce(list: Alert[]) {
  if (permission() !== 'granted') return
  let sent: string[] = []
  try {
    sent = JSON.parse(localStorage.getItem(SENT_KEY) ?? '[]')
    if (!Array.isArray(sent)) sent = []
  } catch {
    // Start again with an empty list.
  }
  const fresh = list.filter((a) => !sent.includes(a.key))
  if (!fresh.length) return
  const registration = await navigator.serviceWorker.getRegistration()
  if (!registration) return
  try {
    await Promise.all(fresh.map((a) => registration.showNotification(alertText(a).title, { body: alertText(a).detail, tag: a.key, icon: './icon-192.png', lang: 'ar', dir: 'rtl' })))
    localStorage.setItem(SENT_KEY, JSON.stringify(list.map((a) => a.key)))
  } catch {
    // The alert still shows inside the app.
  }
}
