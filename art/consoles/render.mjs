// Renders the console models to transparent pictures.
//   node render.mjs [--spp 400] [--width 1400] [--out dir] [snes n64 ...]
import { writeFileSync, readdirSync, mkdirSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { here, scratch, studio, cameraFor, corners } from './tracer.mjs'

const args = process.argv.slice(2)
const option = (name, fallback) => { const i = args.indexOf('--' + name); return i < 0 ? fallback : args.splice(i, 2)[1] }
const spp = +option('spp', 400), width = +option('width', 1400), out = option('out', join(here, '../../src/consoles'))
const only = option('variant', null)
const ids = args.length ? args : readdirSync(join(here, 'models')).map(f => f.replace('.js', ''))
mkdirSync(out, { recursive: true })

const room = await studio()
try {
    for (const id of ids) {
        const model = (await import(join(here, 'models', id + '.js'))).default
        const camera = cameraFor(model)
        const seen = corners(model.min, model.max).map(camera.flat)
        const lens = [0, 1].map(k => Math.max(...seen.map(c => Math.abs(c[k]))) * 1.02)
        const scale = (model.long === 'height' ? width / lens[1] : width / Math.max(...lens))
        const size = lens.map(l => Math.round(l * scale))
        const stage = await room.stage(model)
        for (const [suffix, value] of Object.entries(model.variants || { '': 0 })) {
            if (only !== null && only !== suffix) continue
            const started = Date.now()
            const raw = await stage.shoot({ camera, pane: [0, 0, ...lens], size, spp, game: [value, value], lid: model.shown || 0 })
            const file = join(scratch, id + suffix + '.rgba'), png = join(out, id + suffix + '.png')
            writeFileSync(file, raw)
            const from = ['-size', size.join('x'), '-depth', '8', 'rgba:' + file]
            const [w, h, x, top] = execFileSync('magick', [...from, '-channel', 'A', '-threshold', '40%', '-trim', '-format', '%w %h %X %Y', 'info:']).toString().trim().split(' ').map(Number)
            execFileSync('magick', [...from, '-crop', `${w}x${h}+${x}+${top}`, '+repage', '-strip', '-define', 'png:compression-level=9', '-define', 'png:compression-filter=5', png])
            // The rail shows them tiny, so its copies are a little lighter and crisper.
            { mkdirSync(join(out, 'small'), { recursive: true }); execFileSync('magick', [png, '-filter', 'Lanczos', '-resize', '176x176', '-channel', 'RGB', '-gamma', String(model.small || 1.12), '-unsharp', '0x0.7+0.7+0.01', '+channel', '-strip', join(out, 'small', id + '.png')]) }
            const spots = Object.fromEntries(Object.entries(model.spots || {}).map(([n, p]) => { const f = camera.flat(p); return [n, [((f[0] / lens[0] + 1) / 2 * size[0] - x) / w, ((1 - f[1] / lens[1]) / 2 * size[1] - top) / h].map(v => +v.toFixed(4))] }))
            console.log(JSON.stringify({ id: id + suffix, w, h, ratio: +(h / w).toFixed(4), spots, seconds: Math.round((Date.now() - started) / 1000) }))
        }
        await stage.close()
    }
} finally { await room.close() }
