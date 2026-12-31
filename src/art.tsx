// The drawings: bead strings and the collar carry data, the scale leans with it, the gold pile is a picture.

const point = (x: number, y: number) => `${x.toFixed(1)} ${y.toFixed(1)}`
/** One bead, its long side along `angle` and its wider end pointing that way. */
function bead(x: number, y: number, angle: number, width: number, height: number) {
  const c = Math.cos(angle)
  const s = Math.sin(angle)
  const corners = [[-height / 2, -width * 0.36], [height / 2, -width / 2], [height / 2, width / 2], [-height / 2, width * 0.36]]
  return `M${corners.map(([a, b]) => point(x + a * c - b * s, y + a * s + b * c)).join('L')}Z`
}
/** Beads to colour. Never none once something counts, and never all before the end. */
function litBeads(value: number, max: number, n: number) {
  if (value <= 0 || max <= 0) return 0
  return value >= max ? n : Math.min(n - 1, Math.max(1, Math.round((value / max) * n)))
}
const Beads = ({ d, color }: { d: string; color: string }) => (d ? <path d={d} fill={color} stroke={color} strokeWidth="3" strokeLinejoin="round" /> : null)

export const ROW_COLORS = ['var(--turq)', 'var(--gold)', 'var(--mist)', 'var(--turq)', 'var(--gold)']
export const rowColor = (i: number, over: boolean) => (over ? 'var(--coral)' : ROW_COLORS[i])

export function Collar({ rows, label }: { rows: { value: number; max: number }[]; label: string }) {
  const start = (-16 * Math.PI) / 180
  const sweep = (212 * Math.PI) / 180
  let inner = 116
  return (
    <svg className="collar" viewBox="0 0 390 346" role="img" aria-label={label}>
      {ROW_COLORS.map((_, k) => {
        const height = k === 4 ? 25 : 11
        const width = k === 4 ? 10.5 : 7.5
        const r = inner + height / 2
        inner += height + 6.5
        const row = rows[k]
        const n = Math.round((r * sweep) / (width + 4.6))
        const lit = row ? litBeads(row.value, row.max, n) : 0
        let on = ''
        let off = ''
        for (let i = 0; i < n; i++) {
          const a = start + (sweep * (i + 0.5)) / n
          const d = bead(195 + r * Math.cos(a), 134 + r * Math.sin(a), a, width, height)
          if (i < lit) on += d
          else off += d
        }
        return (
          <g key={k}>
            <Beads d={off} color="var(--unlit)" />
            <Beads d={on} color={rowColor(k, !!row && row.value > row.max)} />
          </g>
        )
      })}
    </svg>
  )
}

export function Strand({ value, max, count = 20, color, tall = 19 }: { value: number; max: number; count?: number; color: string; tall?: number }) {
  const W = 318
  const n = Math.min(count, 24)
  const step = W / n
  const lit = litBeads(value, max, n)
  let on = ''
  let off = ''
  for (let i = 0; i < n; i++) {
    const d = bead(W - step * (i + 0.5), tall / 2 + 2, Math.PI / 2, Math.min(step - 5, 24), tall - 3)
    if (i < lit) on += d
    else off += d
  }
  return (
    <svg className="strand" viewBox={`0 0 ${W} ${tall + 4}`} aria-hidden="true">
      <path d={`M0 ${tall / 2 + 2}H${W}`} stroke="var(--off)" strokeWidth="2" />
      <Beads d={off} color="var(--off)" />
      <Beads d={on} color={color} />
    </svg>
  )
}

const Bangle = ({ x, y, r }: { x: number; y: number; r: number }) => (
  <g fill="none">
    <ellipse cx={x} cy={y + 5 * r} rx={46 * r} ry={17 * r} stroke="#b87410" strokeWidth={11 * r} />
    <ellipse cx={x} cy={y} rx={46 * r} ry={17 * r} stroke="#f7c04a" strokeWidth={11 * r} />
    <path d={`M${x - 44 * r} ${y - 6 * r}A${46 * r} ${17 * r} 0 0 1 ${x - 6 * r} ${y - 17 * r}`} stroke="#fff3c9" strokeWidth={3.5 * r} strokeLinecap="round" />
  </g>
)

export interface PanLoad {
  weight: number
  cash: boolean
  gold: boolean
}
/** The right pan holds what the user owes and the left one what others owe them; the heavier side sinks. */
export function Scale({ owe, owed }: { owe: PanLoad; owed: PanLoad }) {
  const total = owe.weight + owed.weight
  const tilt = total ? ((owe.weight - owed.weight) / total) * 0.2 : 0
  const dx = 104 * Math.cos(tilt)
  const dy = 104 * Math.sin(tilt)
  const pan = (x: number, y: number, load: PanLoad) => (
    <g transform={`translate(${x.toFixed(1)} ${y.toFixed(1)})`}>
      <path d="M0 0L-60 104M0 0L60 104" stroke="#aab3ee" strokeWidth="2" />
      {load.gold && <Bangle x={load.cash ? -20 : 0} y={90} r={0.66} />}
      {load.gold && <Bangle x={load.cash ? -20 : 0} y={79} r={0.66} />}
      {load.cash && (
        <g transform={load.gold ? 'translate(33 84) scale(.74)' : 'translate(0 80)'}>
          <rect x="-36" y="2" width="68" height="20" rx="3" fill="#7fe3dd" />
          <rect x="-32" y="-8" width="68" height="20" rx="3" fill="#3fd0c9" />
          <circle cx="2" cy="2" r="6" fill="#0b6f73" />
        </g>
      )}
      <path d="M-66 102H66C62 126 34 136 0 136S-62 126 -66 102Z" fill="#fff" />
      <path d="M66 102C62 126 34 136 0 136C24 130 40 120 44 102Z" fill="#b6bfee" />
    </g>
  )
  return (
    <svg className="scale" viewBox="0 26 390 238" role="img" aria-label={tilt > 0 ? 'ميزان، اللي عليك أتقل من اللي ليك' : tilt < 0 ? 'ميزان، اللي ليك أتقل من اللي عليك' : 'ميزان متعادل'}>
      <path d="M150 262L160 246H230L240 262Z" fill="#0f1965" />
      <path d="M190 48H200V248H190Z" fill="#c9cff2" />
      <path d="M196 48H200V248H196Z" fill="#8f99da" />
      <path d={`M${point(195 - dx, 56 - dy)}L${point(195 + dx, 56 + dy)}`} stroke="#fff" strokeWidth="9" strokeLinecap="round" />
      <circle cx="195" cy="56" r="13" fill="#f7c04a" />
      <circle cx="191" cy="52" r="4" fill="#fff3c9" />
      {pan(195 - dx, 56 - dy, owed)}
      {pan(195 + dx, 56 + dy, owe)}
    </svg>
  )
}

const Bar = ({ x, y }: { x: number; y: number }) => (
  <g transform={`translate(${x} ${y})`}>
    <path d="M14 0L96 0L108 14L4 14Z" fill="#ffe08a" />
    <path d="M4 14L108 14L118 46L-6 46Z" fill="#f2b233" />
    <path d="M96 0L108 14L118 46L126 36L108 2Z" fill="#c47f14" />
    <path d="M28 23L84 23L88 37L24 37Z" fill="#dd981f" />
    <path d="M14 0L96 0L97.5 2L12.5 2Z" fill="#fff3c9" />
  </g>
)
export const GoldPile = () => (
  <svg className="pile" viewBox="0 50 390 156" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
    <path d="M-400 150H800V206H-400Z" fill="#1f9e98" />
    <path d="M34 184H380L352 196H20Z" fill="#167f7b" />
    <Bar x={66} y={142} />
    <Bar x={192} y={142} />
    <Bar x={129} y={96} />
    <Bangle x={330} y={176} r={0.8} />
    <Bangle x={330} y={163} r={0.8} />
    <rect x="14" y="160" width="62" height="28" rx="4" fill="#eafffd" />
    <rect x="20" y="148" width="62" height="28" rx="4" fill="#fff" />
    <circle cx="51" cy="162" r="8" fill="none" stroke="#1f9e98" strokeWidth="2.5" />
    <path d="M170 60l4 12 12 4-12 4-4 12-4-12-12-4 12-4zM282 104l3 8 8 3-8 3-3 8-3-8-8-3 8-3z" fill="#fff" />
  </svg>
)
