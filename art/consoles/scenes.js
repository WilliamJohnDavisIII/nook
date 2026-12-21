// Little made-up games for the screens, drawn in pixels the size each one had.
const cells = (w, h, at, dots) => { let out = ''
    for (let y = 0; y < h; y++) { let from = 0, now = at(0, y)
        for (let x = 1; x <= w; x++) { const next = x < w ? at(x, y) : null; if (next !== now) { out += `<rect x="${from}" y="${y}" width="${x - from + 0.02}" height="1.02" fill="${now}"/>`; from = x; now = next } } }
    return `<g transform="scale(${dots})" shape-rendering="crispEdges">${out}</g>` }
const ridge = (x, base, a, b, seed) => Math.round(base + a * Math.sin(x / 9 + seed) + b * Math.sin(x / 3.7 + seed * 2.3))

// Hills and a sun, with somebody small running along the ground.
export const hills = (w, h, c, width) => cells(w, h, (x, y) => {
    const ground = h - Math.round(h * 0.17), u = x - Math.round(w * 0.36), v = y - (ground - 9)
    const runner = ['..HHH...', '.HHHHH..', '..SSS...', '..SSSC..', '.TTTTC..', 'STTTTS..', '..TTT...', '.LL.LL..', 'LL...LL.'][v]?.[u]
    if (runner && runner !== '.') return c[{ H: 'hat', S: 'skin', C: 'cape', T: 'coat', L: 'boots' }[runner]]
    if (y >= ground) return y === ground ? c.grass : (Math.floor(y / 3) + Math.floor((x + (Math.floor(y / 3) % 2) * 3) / 6)) % 2 ? c.earth : c.soil
    for (const coin of [0.6, 0.68, 0.76]) { const d = Math.hypot(x - w * coin, (y - ground + 11) * 0.8); if (d < 1.9) return d < 0.9 ? c.sun : c.coin }
    const tree = Math.hypot((x - w * 0.88) * 1.0, (y - (ground - 11)) * 0.9); if (tree < 6) return tree < 4 && x < w * 0.88 ? c.leaf : c.near
    if (Math.abs(x - w * 0.88) < 1.2 && y > ground - 11) return c.soil
    if (y > ridge(x, h * 0.70, h * 0.05, 1.2, 1)) return c.near
    if (y > ridge(x, h * 0.55, h * 0.09, 1.6, 4)) return c.far
    const sun = Math.hypot(x - w * 0.72, y - h * 0.24); if (sun < h * 0.1) return c.sun
    for (const [cx, cy, s] of [[0.2, 0.2, 1], [0.48, 0.13, 0.7]]) if (y <= h * cy + 1 && Math.min(Math.hypot(x - w * cx, y - h * cy), Math.hypot(x - w * cx - 5 * s, (y - h * cy) - 0.5) + 1.5, Math.hypot(x - w * cx + 5 * s, y - h * cy) + 2) < 4.4 * s) return c.cloud
    return y > h * 0.36 + ((x + y) % 2) * 2 ? c.low : c.sky
}, width / w)

// A path through a wood, from above, for the lower screen.
export const map = (w, h, c, width) => cells(w, h, (x, y) => {
    const path = Math.abs(y - h * 0.5 - h * 0.26 * Math.sin(x / w * 6.5)) < 2.6, river = Math.abs(x - w * 0.7 - 3 * Math.sin(y / 6)) < 3.2
    const dx = x - w * 0.33, dy = y - h * 0.5 - h * 0.26 * Math.sin(0.33 * 6.5); if (Math.hypot(dx, dy) < 2.3) return c.hat
    if (path) return river ? c.soil : c.coin
    if (river) return (x + y * 2) % 9 ? c.sky : c.cloud
    const gx = Math.floor(x / 10), gy = Math.floor(y / 10), pick = (gx * 7 + gy * 13 + gx * gy) % 5
    const t = Math.hypot(x % 10 - 4.5, y % 10 - 4.5); if (pick < 2 && t < 4.2) return Math.hypot(x % 10 - 3.7, y % 10 - 3.5) < 2.5 ? c.leaf : c.near
    return (x * 3 + y * 5) % 17 ? c.far : c.leaf
}, width / w)

export const day = { sky: '#58a8f0', low: '#a4dcf8', cloud: '#f8fcff', sun: '#ffe066', far: '#58b868', near: '#2c8850', leaf: '#74d060', grass: '#90e050', soil: '#8a5230', earth: '#b8743c', hat: '#f6efe0', skin: '#d99a6c', cape: '#ff7a3c', coat: '#14655f', boots: '#2b2f45', coin: '#f0b030' }
export const dusk = { sky: '#4c3a92', low: '#e8748c', cloud: '#ffc0b0', sun: '#ffe49a', far: '#7a3f90', near: '#3c2766', leaf: '#5c3c88', grass: '#f09c5c', soil: '#46264c', earth: '#6e3a5c', hat: '#40c8c0', skin: '#ffd8b0', cape: '#ff6060', coat: '#f0f0ff', boots: '#2a1838', coin: '#ffd050' }
export const green = { sky: '#9db63c', low: '#a9c043', cloud: '#b9cf52', sun: '#c2d65c', far: '#7c9a35', near: '#4f7a34', leaf: '#6d8e36', grass: '#27502f', soil: '#355f30', earth: '#6d8e36', hat: '#1d4329', skin: '#a9c043', cape: '#4f7a34', coat: '#27502f', boots: '#1d4329', coin: '#1d4329' }
