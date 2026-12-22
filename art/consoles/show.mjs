// Renders what the load show needs: each console off and on, whatever opens on it
// opening, what stands in front of the game, and the game itself turning from
// your hand to the way it goes in. Everything's seen by the camera the console's
// own picture was taken with, and shows.js says where it all is.
//   node show.mjs [--spp 300] [--out dir] [--only plates|game|lid] [gb snes ...]
import { writeFileSync, readFileSync, readdirSync, mkdirSync, existsSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { join } from 'node:path'
import { here, scratch, studio, camera, cameraFor, corners, cross, dot, sub, add, times, unit } from './tracer.mjs'

const args = process.argv.slice(2)
const option = (name, fallback) => { const i = args.indexOf('--' + name); return i < 0 ? fallback : args.splice(i, 2)[1] }
const spp = +option('spp', 300), out = option('out', join(here, '../../src/show')), only = option('only', null)
mkdirSync(out, { recursive: true })
const table = join(out, 'shows.js'), head = '.pragma library\n// Written by art/consoles/show.mjs.\nconst shows = '
const shows = existsSync(table) ? JSON.parse(readFileSync(table, 'utf8').slice(head.length)) : {}
const models = {}
for (const f of readdirSync(join(here, 'models'))) { const m = (await import(join(here, 'models', f))).default; if (m.show) models[f.replace('.js', '')] = m }
const ids = args.length ? args : Object.keys(models)

const round = v => Array.isArray(v) ? v.map(round) : +v.toFixed(5)
const span = points => { const lo = [0, 1].map(k => Math.min(...points.map(p => p[k]))), hi = [0, 1].map(k => Math.max(...points.map(p => p[k])))
    return [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2] }
function save(name, frames, size, cols = 1, quality = 90, grey = false) {
    const files = frames.map((raw, i) => { const f = join(scratch, name + i + '.rgba'); writeFileSync(f, raw); return ['(', '-size', size.join('x'), '-depth', '8', 'rgba:' + f, ')'] })
    const png = join(scratch, name + '.png'), rows = Math.ceil(frames.length / cols)
    if (frames.length === 1) execFileSync('magick', [...files[0].slice(1, -1), ...(grey ? ['-alpha', 'off'] : []), png])
    else execFileSync('magick', ['-size', size[0] * cols + 'x' + size[1] * rows, 'canvas:none', ...files.flatMap((f, i) => [...f, '-geometry', `+${i % cols * size[0]}+${Math.floor(i / cols) * size[1]}`, '-composite']), png], { maxBuffer: 1 << 28 })
    execFileSync('magick', [png, '-define', 'webp:alpha-quality=95', '-define', 'webp:method=6', '-define', 'webp:exact=false', '-quality', String(quality), join(out, name + '.webp')])
}

const room = await studio()
try {
    for (const id of ids) {
        const model = models[id], plan = model.show, eye = cameraFor(model), started = Date.now()
        const body = span(corners(model.min, model.max).map(eye.flat))
        const top = plan.reach || model.max                   // how far whatever opens gets
        const pane = span([...corners(model.min, model.max), ...corners(model.min, top)].map(eye.flat)).map((v, i) => i > 1 ? v * 1.02 : v)
        const scale = Math.min(960 / body[2], 800 / body[3]) / 2     // pixels to one on the pane
        const size = pane.slice(2).map(v => Math.round(v * 2 * scale))
        const show = shows[id] = { ...shows[id], kind: plan.kind, cam: round(eye.cam), right: round(eye.right), up: round(eye.up), fwd: round(eye.fwd), pane: round(pane), scale: round(scale) }
        for (const k of ['hand', 'seat', 'from', 'slot', 'late', 'disc', 'discU', 'discV', 'discFrom', 'ride']) if (plan[k]) show[k] = plan[k]
        const wide = { max: top.map((v, i) => Math.max(v, model.max[i])), min: (plan.low || model.min).map((v, i) => Math.min(v, model.min[i])) }
        if (plan.way) show.way = plan.way

        if (!only || only === 'plates') {
            const stage = await room.stage(model), shot = more => stage.shoot({ camera: eye, pane, size, spp: Math.round(spp * 1.3), power: 0, ...wide, ...more })
            const off = await shot({})
            save(id + '-off', [off], size)
            // Where the console itself is in the picture: alpha's edges.
            let [x0, y0, x1, y1] = [1e9, 1e9, 0, 0]
            for (let y = 0; y < size[1]; y++) for (let x = 0; x < size[0]; x++) if (off[(y * size[0] + x) * 4 + 3] > 100) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y) }
            show.body = round([x0 / size[0], y0 / size[1], (x1 + 1 - x0) / size[0], (y1 + 1 - y0) / size[1]])
            const casts = plan.casts ? 1 : 0
            if (casts) save(id + '-in', [await shot({ game: [0, 1] })], size)
            save(id + '-on', [await shot({ game: [0, casts], power: 1, lid: plan.onLid || 0 })], size)
            // The button that opens it, held down.
            if (plan.press) { save(id + '-press', [await shot({ press: 1 })], size); show.press = 1 }
            const plane = plan.plane || (plan.face !== undefined && [0, 0, 1, plan.face])
            if (plane) { save(id + '-front', [await shot({ mode: 1, plane, spp: 64, lid: plan.frontLid || 0 })], size, 1, 95, true); show.front = 1 }
            show.casts = casts
            await stage.close()
        }
        if (plan.lid && (!only || only === 'lid')) {
            const stage = await room.stage(model), n = plan.lid.frames || 28, part = plan.lid.box ? span(corners(...plan.lid.box).map(eye.flat)) : pane, ease = t => plan.lid.ease ? t * t * (3 - 2 * t) : t
            const cell = part.slice(2).map(v => Math.round(v * 2 * scale)), cols = Math.min(n, Math.floor(8192 / cell[0]))
            const shot = async more => { const frames = []; for (let i = 0; i < n; i++) { const lid = ease(i / (n - 1)), extra = typeof more === 'function' ? more(lid) : more
                frames.push(await stage.shoot({ camera: eye, pane: part, size: cell, spp: extra.mode ? Math.round(spp * 0.5) : spp, power: 0, ...wide, lid, ...extra })) } return frames }
            const moving = await shot({})
            save(id + '-lid', moving, cell, cols, 86)
            // How far down it reaches in each, so it stays stood on the floor.
            const foot = moving.map(f => { let y = cell[1] - 1; while (y > 0 && !f.subarray(y * cell[0] * 4, (y + 1) * cell[0] * 4).some((v, k) => k % 4 === 3 && v > 100)) y--; return round((y + 1) / cell[1]) })
            if (plan.disc) save(id + '-light', await shot(lid => ({ mode: 2, face: plan.discU ? cross(plan.discU, plan.discV) : [0, 1, 0], disc: plan.disc.map((v, i) => v + (plan.ride && i < 3 ? plan.ride[i] * lid : 0)) })), cell, cols, 84)
            if (plan.lid.mask) {
                // In front of either plane is in front.
                const [one, two] = [await shot({ mode: 1, plane: plan.lid.mask, spp: 48 }), await shot({ mode: 1, plane: plan.plane, spp: 48 })]
                save(id + '-mask', one.map((f, i) => f.map((v, k) => Math.max(v, two[i][k]))), cell, cols, 92, true)
            }
            Object.assign(show, { lid: { n, cols, rows: Math.ceil(n / cols), pane: round(part), ...(plan.lid.box ? {} : { whole: 1, foot }), ...(plan.lid.ease ? { eased: 1 } : {}), ...(plan.lid.mask ? { mask: 1 } : {}) } })
            await stage.close()
        }
        if (plan.game && (!only || only === 'game')) {
            const game = (await import(join(here, 'games', plan.game + '.js'))).default, stage = await room.stage(game)
            // How it turns on the way: about an axis, by so many degrees.
            const turning = plan.turn || (plan.spin ? { axis: [0, 1, 0], by: plan.spin } : null), axis = turning ? unit(turning.axis) : [0, 1, 0], by = turning ? turning.by * Math.PI / 180 : 0
            const about = (v, a) => add(add(times(v, Math.cos(a)), times(cross(axis, v), Math.sin(a))), times(axis, dot(axis, v) * (1 - Math.cos(a))))
            const n = plan.frames || (turning ? 64 : 20)
            // The same camera, from where the game is when it's ready to go in.
            const end = sub(eye.cam, plan.from), dist = Math.hypot(...end)
            const poses = Array.from({ length: n }, (_, i) => {
                const s = i / (n - 1), k = s * s * (3 - 2 * s), a = by * s
                const turn = v => about(v, -a)
                const at = times(unit(add(times([0, 0, 1], 1 - k), times(unit(end), k))), dist)
                const look = unit(add(times([0, 0, -1], 1 - k), times(eye.fwd, k)))
                // Its own middle, as the one point everything's measured from.
                const view = camera(turn(at), turn(look), turn([0, 1, 0])), mid = view.flat([0, 0, 0])
                return { view, mid, studio: [[1, 0, 0], [0, 1, 0], [0, 0, 1]].flatMap(v => about(v, a)) }
            })
            const half = [0, 1].map(k => Math.max(...poses.flatMap(p => corners(game.min, game.max).map(c => Math.abs(p.view.flat(c)[k] - p.mid[k]) * p.mid[2]))) * 1.01)
            const perUnit = scale / Math.abs(eye.flat(plan.seat)[2]) * 1.0
            const cell = half.map(h => Math.round(h * 2 * perUnit)), cols = Math.min(n, Math.floor(8192 / cell[0]))
            const frames = [], quads = []
            for (const { view, mid, studio } of poses) {
                const box = [mid[0], mid[1], half[0] / mid[2], half[1] / mid[2]]
                frames.push(await stage.shoot({ camera: view, pane: box, size: cell, spp, studio }))
                quads.push(round(game.label.map(c => { const f = view.flat(c); return [((f[0] - box[0]) / box[2] + 1) / 2, (1 - (f[1] - box[1]) / box[3]) / 2] })))
            }
            save(id + '-game', frames, cell, cols, 88)
            const flat = game.label, wide_ = Math.hypot(...sub(flat[1], flat[0])), tall = Math.hypot(...sub(flat[3], flat[0]))
            show.game = { n, cols, rows: Math.ceil(n / cols), half: round(half), quads, ...(turning ? { whole: 1 } : {}), ...(game.round ? { round: 1 } : {}), label: +(wide_ / tall).toFixed(4), size: round([game.max[0] - game.min[0], game.max[1] - game.min[1]]) }
            await stage.close()
        }
        writeFileSync(table, head + JSON.stringify(shows) + '\n')
        console.log(id, size.join('x'), Math.round((Date.now() - started) / 1000) + ' s')
    }
} finally { await room.close() }
