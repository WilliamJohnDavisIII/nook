// The logos printed on the sides of boxes, as they read before the box is stood
// up. Everything's drawn along the box's length, so a side turns them all at once.
import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import { sheet, text, logo, piece } from './art.js'
import { cube } from './models/n64.js'

const out = join(dirname(fileURLToPath(import.meta.url)), '../../src/spines')
mkdirSync(out, { recursive: true })

// The four long buttons and the arc on every American SNES box, out of thin lines.
const emblem = () => {
    const lines = Array.from({ length: 24 }, (_, i) => `<rect x="${i * 4.2}" y="0" width="2.3" height="84" fill="#4a4b50"/>`).join('')
    const button = (x, y) => `<ellipse cx="${x}" cy="${y}" rx="22" ry="8.6" transform="rotate(48 ${x} ${y})" fill="#131316"/>`
    return `<g transform="translate(0 100) rotate(-90)">${lines}${button(21, 24)}${button(54, 32)}${button(21, 55)}${button(54, 63)}<path d="M46 0 Q84 20 94 74" fill="none" stroke="#131316" stroke-width="3.4"/></g>`
}
const genesis = fill => dx => text(100 + dx, 30 + dx, 37, 'GENESIS', { fill, spacing: 3, more: 'textLength="192" lengthAdjust="spacingAndGlyphs"' })

const pictures = {
    snes: [emblem(), 84, 100],
    n64: ['<rect width="116" height="100" fill="#f3f2f4"/>' + text(50, 24, 17, 'NINTENDO', { fill: '#1d2a8c', more: 'textLength="82" lengthAdjust="spacingAndGlyphs"' }) + text(100, 17, 12, '64', { fill: '#e0262d' }) + cube(30, 40, 56), 116, 100],
    gb: [piece('Nintendo_Game_Boy_Logo.svg', [0, 0, 1, 1], 0, 0, 114, 20, '#35339a'), 114, 20],
    nds: [piece('Nintendo_DS_Logo.svg', [0, 0, 0.955, 1], 0, 0, 124, 20, '#1b1b1d'), 125, 20],
    gc: [piece('Nintendo_GameCube_Official_Logo.svg', [0, 0, 1, 1], 0, 0, 177.4, 40, '#f4f4f6'), 177.4, 40],
    ps: ['<rect width="100" height="100" fill="#f6f6f7"/>' + logo('Playstation_logo_colour.svg', 9, 16, 82, 68), 100, 100],
    ps2: [piece('PlayStation_2_logo.svg', [0.23, 0.66, 0.48, 0.34], 0, 0, 142, 30, '#f2f2f4'), 142, 30],
    psp: [piece('PSP_Logo.svg', [0, 0, 0.945, 0.56], 0, 0, 220, 40, '#d6d8dc'), 220, 40],
    wii: [piece('Wii.svg', [0, 0, 0.91, 1], 0, 0, 83.7, 40, '#8c8f93'), 83.7, 40],
    genesis: [genesis('#3a0508')(1.4) + genesis('#f6f4f2')(0), 202, 36],
    'genesis-badge': [logo('Genesis_logo.svg', 0, 0, 168, 40), 168, 40],
    dreamcast: [text(0, 30, 30, 'Sega', { fill: '#222226', weight: 400, anchor: 'start' }) + piece('Dreamcast_logo.svg', [0.2, 0, 0.63, 0.75], 70, 3, 33, 31, '#e2521b') + piece('Dreamcast_logo.svg', [0, 0.76, 1, 0.24], 105, 5, 139, 25.2, '#222226'), 244, 38]
}
for (const [name, [inside, w, h]] of Object.entries(pictures)) {
    execFileSync('rsvg-convert', ['-h', String(h === 100 ? 260 : 130), '-o', join(out, name + '.png')], { input: sheet(w, h, inside).svg })
    console.log(name)
}
