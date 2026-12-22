// Points a camera at a model and traces it: what render.mjs and show.mjs share.
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import puppeteer from 'puppeteer-core'

export const here = dirname(fileURLToPath(import.meta.url))
export const scratch = mkdtempSync(join(tmpdir(), 'nook-render-'))
const engine = readFileSync(join(here, 'engine.glsl'), 'utf8')

export const sub = (a, b) => a.map((v, i) => v - b[i]), add = (a, b) => a.map((v, i) => v + b[i]), times = (a, k) => a.map(v => v * k)
export const dot = (a, b) => a.reduce((s, v, i) => s + v * b[i], 0)
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
export const unit = a => times(a, 1 / Math.hypot(...a))
export const corners = (min, max) => [0, 1, 2, 3, 4, 5, 6, 7].map(i => [i & 1 ? max[0] : min[0], i & 2 ? max[1] : min[1], i & 4 ? max[2] : min[2]])

// Looking along fwd from cam. flat gives a point's place on a pane one unit away.
export function camera(cam, fwd, sky = [0, 1, 0]) {
    const right = unit(cross(fwd, sky)), up = cross(right, fwd)
    const flat = p => { const v = sub(p, cam), z = dot(v, fwd); return [dot(v, right) / z, dot(v, up) / z, z] }
    return { cam, fwd, right, up, flat }
}
// The camera a console has its picture taken with.
export function cameraFor({ min, max, el, yaw = 0, fov = 13 }) {
    const e = el * Math.PI / 180, y = yaw * Math.PI / 180
    const back = [Math.sin(y) * Math.cos(e), Math.sin(e), Math.cos(y) * Math.cos(e)]
    const centre = times(add(min, max), 0.5), reach = Math.hypot(...sub(max, min)) / 2
    return camera(add(centre, times(back, reach / Math.sin(fov * Math.PI / 360))), times(back, -1))
}

export async function studio() {
    const browser = await puppeteer.launch({ executablePath: process.env.CHROMIUM || '/usr/bin/chromium', headless: true, protocolTimeout: 3600000,
        args: ['--use-angle=' + (process.platform === 'darwin' ? 'metal' : 'gles'), '--ignore-gpu-blocklist', '--no-first-run', '--use-mock-keychain', ...(process.env.CHROMIUM_FLAGS || '').split(' ').filter(Boolean)] })
    return { stage: model => stage(browser, model), close: async () => { await browser.close(); rmSync(scratch, { recursive: true, force: true }) } }
}

let sheets = 0
async function stage(browser, model) {
    const art = (model.decals || []).map(d => {
        const svg = join(scratch, 'sheet' + sheets++ + '.svg'), png = svg + '.png'
        writeFileSync(svg, d.svg); execFileSync('rsvg-convert', ['-w', String(d.px || 1600), svg, '-o', png])
        return 'data:image/png;base64,' + readFileSync(png).toString('base64')
    })
    const page = await browser.newPage()
    page.on('console', m => console.log('  ', m.text()))
    const source = '#version 300 es\n#define STEP ' + (model.step || '0.9') + '\n#define AMBIENT ' + (model.ambient || '1.0') + '\n' + engine.replace('//MODEL', () => model.glsl)
    await page.evaluate(async ({ source, art }) => {
        const c = document.createElement('canvas')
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
        gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE); gl.enable(gl.SCISSOR_TEST); gl.clearColor(0, 0, 0, 0)
        window.shoot = async set => {
            const size = set.size; [c.width, c.height] = size
            gl.activeTexture(gl.TEXTURE8); const sum = gl.createTexture(), frame = gl.createFramebuffer()
            gl.bindTexture(gl.TEXTURE_2D, sum); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA32F, ...size)
            gl.bindFramebuffer(gl.FRAMEBUFFER, frame); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, sum, 0)
            gl.viewport(0, 0, ...size); gl.scissor(0, 0, ...size); gl.clear(gl.COLOR_BUFFER_BIT)
            gl.uniform2f(at('uRes'), ...size); gl.uniform4f(at('uPane'), ...set.pane)
            gl.uniform2f(at('uGame'), ...set.game); gl.uniform1f(at('uPower'), set.power); gl.uniform1f(at('uLid'), set.lid); gl.uniform1f(at('uPress'), set.press); gl.uniform1i(at('uMode'), set.mode)
            gl.uniform4f(at('uPlane'), ...set.plane); gl.uniform4f(at('uDisc'), ...set.disc); gl.uniformMatrix3fv(at('uStudio'), false, set.studio)
            for (const [n, k] of [['uCam', 'cam'], ['uRight', 'right'], ['uUp', 'up'], ['uFwd', 'fwd'], ['uMin', 'min'], ['uMax', 'max'], ['uFace', 'face']]) gl.uniform3f(at(n), ...set[k])
            // Small tiles, waiting for each, so the desktop stays smooth meanwhile. TILE=2048 for a computer nobody's at.
            const tile = set.tile, pixel = new Float32Array(4)
            for (let f = 0; f < set.spp; f++) {
                gl.uniform1ui(at('uFrame'), f)
                for (let y = 0; y < size[1]; y += tile) for (let x = 0; x < size[0]; x += tile) { gl.scissor(x, y, tile, tile); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.flush() }
                gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, pixel)
                if (gl.isContextLost()) throw new Error('the GPU gave up')
                await new Promise(r => setTimeout(r))
            }
            const all = new Float32Array(size[0] * size[1] * 4); gl.readPixels(0, 0, ...size, gl.RGBA, gl.FLOAT, all)
            gl.deleteTexture(sum); gl.deleteFramebuffer(frame)
            const bytes = new Uint8Array(size[0] * size[1] * 4)
            // True colours up to a point, then a soft shoulder instead of clipping.
            const film = v => { v = v < 0.6 ? v : 0.6 + 0.4 * (1 - Math.exp(-(v - 0.6) / 0.4)); return v <= 0.0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - 0.055 }
            for (let y = 0; y < size[1]; y++) for (let x = 0; x < size[0]; x++) {
                const i = ((size[1] - 1 - y) * size[0] + x) * 4, o = (y * size[0] + x) * 4, a = all[i + 3]
                if (a <= 0) continue
                // In steps of four: nobody can see it, and the files come out a third smaller.
                for (let k = 0; k < 3; k++) bytes[o + k] = set.mode === 1 ? Math.round(all[i + k] / a * 255) : Math.min(255, Math.round(film(all[i + k] / a * set.exposure) * 63.75) * 4)
                bytes[o + 3] = Math.round(Math.min(1, a / set.spp) * 255)
            }
            let text = ''; for (let i = 0; i < bytes.length; i += 32768) text += String.fromCharCode(...bytes.subarray(i, i + 32768))
            return btoa(text)
        }
    }, { source, art })
    // pane is [centre x, centre y, half width, half height] on the pane flat() uses.
    return {
        shoot: async ({ camera, pane, size, spp, game = [0, 0], power = 1, lid = 0, press = 0, mode = 0, plane = [0, 0, 1, 0], disc = [0, 0, 0, 0], face = [0, 1, 0],
                        studio = [1, 0, 0, 0, 1, 0, 0, 0, 1], min = model.min, max = model.max }) =>
            Buffer.from(await page.evaluate(set => window.shoot(set), { cam: camera.cam, right: camera.right, up: camera.up, fwd: camera.fwd, pane, size, spp, game, power, lid, press, mode, plane, disc, face,
                studio, min, max, tile: +process.env.TILE || 256, exposure: model.exposure || 1 }), 'base64'),
        close: () => page.close()
    }
}
