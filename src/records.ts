export const newId = () => Array.from(crypto.getRandomValues(new Uint8Array(12)), (b) => b.toString(16).padStart(2, '0')).join('')
/** Replaces the record with the same id, or adds it at the end. */
export const put = <T extends { id: string }>(xs: T[], x: T) => (xs.some((o) => o.id === x.id) ? xs.map((o) => (o.id === x.id ? x : o)) : [...xs, x])
export const drop = <T extends { id: string }>(xs: T[], id: string) => xs.filter((o) => o.id !== id)
/** Changes one record, reading it at the time of the change. */
export const edit = <T extends { id: string }>(xs: T[], id: string, change: (x: T) => T) => xs.map((o) => (o.id === id ? change(o) : o))
