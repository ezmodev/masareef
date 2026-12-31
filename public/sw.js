// Pages come from the network first so updates arrive; everything seen once also works offline.
const CACHE = 'masareef-1'
self.addEventListener('install', (e) => {
  self.skipWaiting()
  e.waitUntil(caches.open(CACHE).then((c) => c.add('./')))
})
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()))
self.addEventListener('fetch', (e) => {
  const { request } = e
  if (request.method !== 'GET' || new URL(request.url).origin !== location.origin) return
  if (request.url.startsWith(new URL('./app/', self.registration.scope).href)) return // the Flutter version looks after itself
  const save = (res) => {
    if (!res.ok) return res
    const copy = res.clone()
    e.waitUntil(caches.open(CACHE).then((c) => c.put(request.mode === 'navigate' ? './' : request, copy)))
    return res
  }
  if (request.mode === 'navigate') e.respondWith(fetch(request).then(save).catch(() => caches.match('./')))
  else if (request.url.includes('/assets/')) e.respondWith(caches.match(request).then((hit) => hit || fetch(request).then(save)))
  else e.respondWith(fetch(request).then(save).catch(() => caches.match(request).then((hit) => hit || Response.error())))
})
self.addEventListener('notificationclick', (e) => {
  e.notification.close()
  e.waitUntil(
    self.clients.matchAll({ type: 'window' }).then((all) => (all[0] ? all[0].focus() : self.clients.openWindow('./'))),
  )
})
