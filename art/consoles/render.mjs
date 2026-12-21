// Renders the console models to transparent pictures.
//   node render.mjs [--spp 400] [--width 1400] [--out dir] [snes n64 ...]
import { readFileSync, writeFileSync, readdirSync, mkdirSync, mkdtempSync, rmSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import puppeteer from 'puppeteer-core'

const here = dirname(fileURLToPath(import.meta.url))
const args = process.argv.slice(2)
const option = (name, fallback) => { const i = args.indexOf('--' + name); return i < 0 ? fallback : args.splice(i, 2)[1] }
const spp = +option('spp', 400), width = +option('width', 1400), out = option('out', join(here, '../../src/consoles'))
const only = option('variant', null)
const ids = args.length ? args : readdirSync(join(here, 'models')).map(f => f.replace('.js', ''))
const engine = readFileSync(join(here, 'engine.glsl'), 'utf8')
mkdirSync(out, { recursive: true })
const scratch = mkdtempSync(join(tmpdir(), 'nook-render-'))

const sub = (a, b) => a.map((v, i) => v - b[i]), dot = (a, b) => a.reduce((s, v, i) => s + v * b[i], 0)
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const unit = a => a.map(v => v / Math.hypot(...a))

const browser = await puppeteer.launch({ executablePath: process.env.CHROMIUM || '/usr/bin/chromium', headless: true, protocolTimeout: 3600000,
    args: ['--use-angle=gles', '--ignore-gpu-blocklist', '--no-first-run'] })
try {
    for (const id of ids) {
        const model = (await import(join(here, 'models', id + '.js'))).default
        const art = (model.decals || []).map((d, i) => {
            const svg = join(scratch, id + i + '.svg'), png = svg + '.png'
            writeFileSync(svg, d.svg); execFileSync('rsvg-convert', ['-w', String(d.px || 1600), svg, '-o', png])
            return 'data:image/png;base64,' + readFileSync(png).toString('base64')
        })
        const { min, max, el, yaw = 0, fov = 13 } = model
        const e = el * Math.PI / 180, y = yaw * Math.PI / 180
        const back = [Math.sin(y) * Math.cos(e), Math.sin(e), Math.cos(y) * Math.cos(e)]
        const centre = min.map((v, i) => (v + max[i]) / 2), reach = Math.hypot(...sub(max, min)) / 2
        const dist = reach / Math.sin(fov * Math.PI / 360), cam = centre.map((v, i) => v + back[i] * dist)
        const fwd = back.map(v => -v), right = unit(cross(fwd, [0, 1, 0])), up = cross(right, fwd)
        const flat = p => { const v = sub(p, cam), z = dot(v, fwd); return [dot(v, right) / z, dot(v, up) / z] }
        const corners = [0, 1, 2, 3, 4, 5, 6, 7].map(i => flat([i & 1 ? max[0] : min[0], i & 2 ? max[1] : min[1], i & 4 ? max[2] : min[2]]))
        const lens = [0, 1].map(k => Math.max(...corners.map(c => Math.abs(c[k]))) * 1.02)
        const scale = (model.long === 'height' ? width / lens[1] : width / Math.max(...lens))
        const size = lens.map(l => Math.round(l * scale))
        for (const [suffix, value] of Object.entries(model.variants || { '': 0 })) {
            if (only !== null && only !== suffix) continue
            const page = await browser.newPage()
            page.on('console', m => console.log('  ', m.text()))
            const started = Date.now()
            const raw = await page.evaluate(async ({ source, art, size, spp, set }) => {
                const c = document.createElement('canvas'); [c.width, c.height] = size
                const gl = c.getContext('webgl2', { antialias: false }); gl.getExtension('EXT_color_buffer_float'); gl.getExtension('EXT_float_blend')
                const compile = (kind, text) => { const s = gl.createShader(kind); gl.shaderSource(s, text); gl.compileShader(s)
                    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s }
                const program = gl.createProgram()
                gl.attachShader(program, compile(gl.VERTEX_SHADER, '#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.0-1.0,0,1);}'))
                gl.attachShader(program, compile(gl.FRAGMENT_SHADER, source)); gl.linkProgram(program)
                if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program))
                gl.useProgram(program); gl.bindVertexArray(gl.createVertexArray())
                const at = n => gl.getUniformLocation(program, n)
                for (let i = 0; i < 8; i++) {
                    gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
                    if (art[i]) { const im = new Image(); im.src = art[i]; await im.decode(); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im) }
                    else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4))
                    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
                    gl.uniform1i(at('D' + i), i)
                }
                gl.activeTexture(gl.TEXTURE8); const sum = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, sum); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA32F, ...size)
                gl.bindFramebuffer(gl.FRAMEBUFFER, gl.createFramebuffer()); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, sum, 0)
                gl.viewport(0, 0, ...size); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT)
                gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE); gl.enable(gl.SCISSOR_TEST)
                gl.uniform2f(at('uRes'), ...size); gl.uniform2f(at('uLens'), ...set.lens); gl.uniform1f(at('V'), set.value)
                for (const [n, k] of [['uCam', 'cam'], ['uRight', 'right'], ['uUp', 'up'], ['uFwd', 'fwd'], ['uMin', 'min'], ['uMax', 'max']]) gl.uniform3f(at(n), ...set[k])
                // Small tiles, waiting for each, so the desktop stays smooth meanwhile.
                const tile = 256, pixel = new Float32Array(4)
                for (let f = 0; f < spp; f++) {
                    gl.uniform1ui(at('uFrame'), f)
                    for (let y = 0; y < size[1]; y += tile) for (let x = 0; x < size[0]; x += tile) { gl.scissor(x, y, tile, tile); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.flush() }
                    gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, pixel)
                    if (gl.isContextLost()) throw new Error('the GPU gave up')
                    await new Promise(r => setTimeout(r))
                }
                const all = new Float32Array(size[0] * size[1] * 4); gl.readPixels(0, 0, ...size, gl.RGBA, gl.FLOAT, all)
                const bytes = new Uint8Array(size[0] * size[1] * 4)
                // True colours up to a point, then a soft shoulder instead of clipping.
                const film = v => { v = v < 0.6 ? v : 0.6 + 0.4 * (1 - Math.exp(-(v - 0.6) / 0.4)); return v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055 }
                for (let y = 0; y < size[1]; y++) for (let x = 0; x < size[0]; x++) {
                    const i = ((size[1] - 1 - y) * size[0] + x) * 4, o = (y * size[0] + x) * 4, a = all[i + 3]
                    if (a <= 0) continue
                    // In steps of four: nobody can see it, and the files come out a third smaller.
                    for (let k = 0; k < 3; k++) bytes[o + k] = Math.min(255, Math.round(film(all[i + k] / a * set.exposure) * 63.75) * 4)
                    bytes[o + 3] = Math.round(Math.min(1, a / spp) * 255)
                }
                let text = ''; for (let i = 0; i < bytes.length; i += 32768) text += String.fromCharCode(...bytes.subarray(i, i + 32768))
                return btoa(text)
            }, { source: '#version 300 es\n#define STEP ' + (model.step || '0.9') + '\n#define AMBIENT ' + (model.ambient || '1.0') + '\n' + engine.replace('//MODEL', () => model.glsl), art, size, spp,
                 set: { lens, value, cam, right, up, fwd, min, max, exposure: model.exposure || 1 } })
            await page.close()
            const file = join(scratch, id + suffix + '.rgba'), png = join(out, id + suffix + '.png')
            writeFileSync(file, Buffer.from(raw, 'base64'))
            const from = ['-size', size.join('x'), '-depth', '8', 'rgba:' + file]
            const [w, h, x, top] = execFileSync('magick', [...from, '-channel', 'A', '-threshold', '40%', '-trim', '-format', '%w %h %X %Y', 'info:']).toString().trim().split(' ').map(Number)
            // Every picture of a console is cut the same, so the empty one lines up with the full one.
            const crop = model.crop && value !== model.crop ? null : [w, h, x, top]
            execFileSync('magick', [...from, '-crop', `${w}x${h}+${x}+${top}`, '+repage', '-strip', '-define', 'png:compression-level=9', '-define', 'png:compression-filter=5', png])
            // The rail shows them tiny, so its copies are a little lighter and crisper.
            if (!suffix.includes('empty')) { mkdirSync(join(out, 'small'), { recursive: true }); execFileSync('magick', [png, '-filter', 'Lanczos', '-resize', '176x176', '-channel', 'RGB', '-gamma', String(model.small || 1.12), '-unsharp', '0x0.7+0.7+0.01', '+channel', '-strip', join(out, 'small', id + '.png')]) }
            const spots = Object.fromEntries(Object.entries(model.spots || {}).map(([n, p]) => { const f = flat(p); return [n, [((f[0] / lens[0] + 1) / 2 * size[0] - x) / w, ((1 - f[1] / lens[1]) / 2 * size[1] - top) / h].map(v => +v.toFixed(4))] }))
            console.log(JSON.stringify({ id: id + suffix, w, h, ratio: +(h / w).toFixed(4), spots, seconds: Math.round((Date.now() - started) / 1000) }))
        }
    }
} finally { await browser.close(); rmSync(scratch, { recursive: true, force: true }) }
