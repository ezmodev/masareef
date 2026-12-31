import '@fontsource-variable/alexandria'
import { createRoot } from 'react-dom/client'
import { App } from './App'
import './styles.css'

createRoot(document.getElementById('root')!).render(<App />)

if (import.meta.env.PROD && import.meta.env.MODE !== 'preview' && 'serviceWorker' in navigator)
  navigator.serviceWorker.register('./sw.js').catch(() => {
    // The app still works, just not offline.
  })
