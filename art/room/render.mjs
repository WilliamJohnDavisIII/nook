// node render2.mjs <theme 0-3> <spp> <scale> <out> [shelf 0-1] [crop x0,y0,x1,y1 from the top left, 0 to 1]
//   Renders four light layers of the room to raw files.
import { gzipSync } from 'node:zlib'
import { readFileSync, writeFileSync, readdirSync } from 'node:fs'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'
import puppeteer from 'puppeteer-core'
const here = dirname(fileURLToPath(import.meta.url)), root = join(here, '..')
const [room = '0', spp = '16', scale = '0.5', out = 'test', shelf = '0', crop = '0,0,1,1', cat = 'tabby'] = process.argv.slice(2), bare = /^[89]$/.test(process.env.SCREEN), thing = process.env.THING || 0, albedo = !!process.env.ALBEDO, W = Math.round((bare ? 2400 : 1920) * scale), H = Math.round((bare ? 1000 : 1200) * scale)
const url = (f, t = 'image/png') => 'data:' + t + ';base64,' + readFileSync(join(root, f)).toString('base64')
// basis-<kind>: each of the theme's colours as one of red, green and blue, to be told apart later. zero-<kind>: only what's no part of it.
const basis = /^(basis|zero)-([012])$/.exec(room), on = basis && basis[1] === 'basis' ? 1 : 0
const finish = basis ? { room: +basis[2], pale: [on, 0, 0], dark: [0, on, 0], wall: [0, 0, on], shade: [1, 1, 1], wool: [0, 0, 0] } : JSON.parse(readFileSync(join(here, 'finishes.json'), 'utf8'))[room]
const scene = JSON.parse(readFileSync(join(here, 'scene4.json'), 'utf8'))
const floats = f => 'data:application/octet-stream;base64,' + readFileSync(join(root, f)).toString('base64')
const files = { catNodes: floats('cats/' + cat + '.nodes'), catTris: floats('cats/' + cat + '.tris'), catCoat: url('cats/' + cat + '.jpeg', 'image/jpeg'), soft: '#version 300 es\n' + readFileSync(join(here, 'soft.glsl'), 'utf8').replace('uPass == 5 ? t', bare && !+thing ? 'false ? t' : 'uPass == 5 ? t'), font: url('fonts/Caveat[wght].ttf', 'font/ttf'), covers: scene.covers.map(f => url(f)), gc: url('src/spines/gc.png'), wii: url('src/spines/wii.png'), consoles: scene.consoles.map(c => c ? url('src/consoles/' + c + '.png') : null) }
const browser = await puppeteer.launch({ executablePath: process.env.CHROMIUM || '/usr/bin/chromium', headless: true, protocolTimeout: 7200000, args: ['--use-angle=' + (process.platform === 'darwin' ? 'metal' : 'gles'), '--ignore-gpu-blocklist', '--no-first-run', '--use-mock-keychain'] })
try {
    const page = await browser.newPage(); page.on('console', m => console.log('  ', m.text()))
    const started = Date.now()
    await page.evaluate(async ({ source, files, scene, W, H, spp, crop, bare, albedo }) => {
        const face = new FontFace('Hand', 'url(' + files.font + ')', { weight: '400 700' }); await face.load(); document.fonts.add(face)
        const load = async u => { const i = new Image(); i.src = u; await i.decode(); return i }
        const sheet = (w, h) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return [c, c.getContext('2d')] }
        const covers = await Promise.all(files.covers.map(load)), [cc, cx] = sheet(5120, 1456); covers.forEach((im, i) => cx.drawImage(im, i * 1024, 0, 1024, 1456))
        const marks = [await load(files.gc), await load(files.wii)], [sc, sx] = sheet(512, 1690)
        scene.sides.forEach((s, i) => { sx.save(); sx.translate((i + 1) * 128, 0); sx.rotate(Math.PI / 2); sx.fillStyle = s.paper; sx.fillRect(0, 0, 1690, 128); sx.textBaseline = 'middle'
            const wii = s.kind === 'wii', im = marks[wii ? 1 : 0]; if (!wii) { sx.fillStyle = '#0c0c0e'; sx.fillRect(1690 * 0.7, 0, 1690, 128) }
            const h = 128 * (wii ? 0.56 : 0.6), w = h * im.width / im.height; sx.drawImage(im, 1690 * (wii ? 0.09 : 0.855) - w / 2, 64 - h / 2, w, h)
            sx.fillStyle = s.ink; let size = 74; do { sx.font = 'bold ' + size + 'px Arial'; size -= 2 } while (sx.measureText(s.title).width > 1690 * 0.62); sx.textAlign = 'center'; sx.fillText(s.title, 1690 * (wii ? 0.575 : 0.355), 66); sx.restore() })
        const [kc, kx] = sheet(2048, 2048); kx.scale(2, 2); for (let i = 0; i < files.consoles.length; i++) { const ox = i % 4 * 256, oy = Math.floor(i / 4) * 256
            if (files.consoles[i]) { const im = await load(files.consoles[i]), k = Math.min(236 / im.width, 158 / im.height); kx.drawImage(im, ox + 128 - im.width * k / 2, oy + 256 - im.height * k, im.width * k, im.height * k) }
            else { kx.fillStyle = '#c9a463'; kx.beginPath(); kx.arc(ox + 128, oy + 158, 92, 0, 7); kx.fill(); kx.fillStyle = '#f3e8cf'; kx.beginPath(); kx.arc(ox + 128, oy + 158, 74, 0, 7); kx.fill(); kx.strokeStyle = '#33291f'; kx.lineWidth = 11; kx.lineCap = 'round'; kx.beginPath(); kx.moveTo(ox + 128, oy + 108); kx.lineTo(ox + 128, oy + 158); kx.lineTo(ox + 164, oy + 176); kx.stroke() } }
        const [tc, tx] = sheet(4096, 4096), paper = (x, y, w, h) => { tx.fillStyle = '#efe3c8'; tx.fillRect(x, y, w, h); for (let i = 0; i < w * h / 900; i++) { tx.fillStyle = Math.random() < 0.5 ? 'rgba(120,85,40,.05)' : 'rgba(255,250,235,.12)'; tx.fillRect(x + Math.random() * w, y + Math.random() * h, 3 + Math.random() * 26, 2) }
            const g = tx.createLinearGradient(0, y, 0, y + h); g.addColorStop(0, 'rgba(110,70,25,.18)'); g.addColorStop(.18, 'rgba(110,70,25,0)'); g.addColorStop(.85, 'rgba(110,70,25,0)'); g.addColorStop(1, 'rgba(110,70,25,.16)'); tx.fillStyle = g; tx.fillRect(x, y, w, h) }
        tx.textAlign = 'center'; tx.textBaseline = 'alphabetic'
        ;[['', ''], ['', '']].forEach((c, i) => { const y = i * 819, h = 778; paper(0, y, 4096, h); tx.fillStyle = '#2f3a52'; let s = 470; do { tx.font = '600 ' + s + 'px Hand'; s -= 10 } while (tx.measureText(c[0]).width > 3700); tx.fillText(c[0], 2048, y + 440); tx.fillStyle = '#7a5c3e'; tx.font = '600 245px Hand'; tx.fillText(c[1], 2048, y + 680) })
        ;[['', ''], ['', '']].forEach((c, i) => { const y = 2048 + i * 737, h = 683; paper(0, y, 2048, h); tx.fillStyle = '#2f3a52'; tx.font = '700 350px Hand'; tx.fillText(c[0], 1024, y + 330); tx.fillStyle = '#7a5c3e'; tx.font = '600 250px Hand'; tx.fillText(c[1], 1024, y + 590) })
        { const x = 2253, y = 2048, r = 819; tx.fillStyle = '#f1e7d0'; tx.fillRect(x, y, 1638, 1638); tx.save(); tx.translate(x + r, y + r); tx.strokeStyle = '#2b2620'; tx.fillStyle = '#2b2620'
          for (let i = 0; i < 60; i++) { tx.save(); tx.rotate(i * Math.PI / 30); tx.lineWidth = i % 5 ? 7 : 18; tx.beginPath(); tx.moveTo(0, -765); tx.lineTo(0, i % 5 ? -735 : -700); tx.stroke(); tx.restore() }
          tx.font = '600 190px "Times New Roman"'; tx.textBaseline = 'middle'; for (let i = 1; i < 13; i++) tx.fillText(i, Math.sin(i * Math.PI / 6) * 570, -Math.cos(i * Math.PI / 6) * 570 + 8)
          tx.lineCap = 'round'; const hand = (a, l, w) => { tx.save(); tx.rotate(a); tx.lineWidth = w; tx.beginPath(); tx.moveTo(0, 90); tx.lineTo(0, -l); tx.stroke(); tx.restore() }; if (!bare) { hand((8 + 24 / 60) * Math.PI / 6, 370, 42); hand(24 * Math.PI / 30, 610, 27); tx.beginPath(); tx.arc(0, 0, 46, 0, 7); tx.fill() } tx.restore() }
        const raw = async u => new Float32Array(await (await fetch(u)).arrayBuffer()), catNodes = await raw(files.catNodes), catTris = await raw(files.catTris), catCoat = await load(files.catCoat)
        const setup = () => { const c = document.createElement('canvas'), gl = c.getContext('webgl2', { antialias: false }); gl.getExtension('EXT_color_buffer_float'); gl.getExtension('EXT_float_blend')
        const compile = (kind, text) => { const s = gl.createShader(kind); gl.shaderSource(s, text); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s }
        const program = gl.createProgram(); gl.attachShader(program, compile(gl.VERTEX_SHADER, '#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.0-1.0,0,1);}')); gl.attachShader(program, compile(gl.FRAGMENT_SHADER, source)); gl.linkProgram(program)
        if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program)); gl.useProgram(program); gl.bindVertexArray(gl.createVertexArray())
        ;[cc, sc, kc, tc].forEach((im, i) => { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im)
            for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v); gl.uniform1i(gl.getUniformLocation(program, 'CSKT'[i]), i) })
        ;[['CN', catNodes], ['CT', catTris]].forEach(([name, a], i) => { gl.activeTexture(gl.TEXTURE12 + i); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, 4096, a.length / 16384, 0, gl.RGBA, gl.FLOAT, a); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.NEAREST); gl.uniform1i(gl.getUniformLocation(program, name), 12 + i) })
        gl.activeTexture(gl.TEXTURE14); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture()); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, catCoat); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.uniform1i(gl.getUniformLocation(program, 'CC'), 14)
        const spots = [0, 1, 2, 3].map(i => gl.COLOR_ATTACHMENT0 + i), target = () => { gl.activeTexture(gl.TEXTURE8); const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); const tex = spots.map(s => { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA32F, W, H); for (const k of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, k, gl.NEAREST); gl.framebufferTexture2D(gl.FRAMEBUFFER, s, gl.TEXTURE_2D, t, 0); return t }); gl.drawBuffers(spots); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); return { fb, tex } }
        const aux = target(), spare = target(), light = target(); if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) throw new Error('no four layers here')
        gl.viewport(0, 0, W, H); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE); gl.enable(gl.SCISSOR_TEST); gl.uniform2f(gl.getUniformLocation(program, 'uRes'), W, H)
        const at = gl.getUniformLocation(program, 'uFrame'), pixel = new Float32Array(4), tile = 160;
        gl.uniform1i(gl.getUniformLocation(program, 'uAux'), 1); gl.bindFramebuffer(gl.FRAMEBUFFER, aux.fb); gl.readBuffer(gl.COLOR_ATTACHMENT0)
        for (let f = 0; f < 40; f++) { gl.uniform1ui(at, f + 9000); for (let y = 0; y < H; y += tile) for (let x = 0; x < W; x += tile) { if (x + tile < crop[0] * W || x > crop[2] * W || H - y < crop[1] * H || H - y - tile > crop[3] * H) continue; gl.scissor(x, y, tile, tile); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.readPixels(x, y, 1, 1, gl.RGBA, gl.FLOAT, pixel) } gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.FLOAT, pixel) }
        gl.uniform1i(gl.getUniformLocation(program, 'uAux'), 0); gl.bindFramebuffer(gl.FRAMEBUFFER, light.fb); gl.readBuffer(gl.COLOR_ATTACHMENT0)
        return { gl, program, at, pixel, tile, target, compile, spots, aux, spare, light } }
        // Kept as it goes, in ordinary memory, so when the graphics card gives up it only loses the last few rounds.
        let kept = null, done = 0, falls = 0, last = Date.now(), g
        const alive = () => { g.gl.readPixels(0, 0, 1, 1, g.gl.RGBA, g.gl.FLOAT, g.pixel); if (g.gl.isContextLost()) throw new Error('lost') }
        for (;;) { try {
            g = setup(); const { gl, at, pixel, tile, light, spots } = g; alive()
            if (kept) { gl.activeTexture(gl.TEXTURE8); light.tex.forEach((t, i) => { gl.bindTexture(gl.TEXTURE_2D, t); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, W, H, gl.RGBA, gl.FLOAT, kept[i]) }) }
            for (let f = done; f < spp; f++) { gl.uniform1ui(at, f); for (let y = 0; y < H; y += tile) for (let x = 0; x < W; x += tile) { if (x + tile < crop[0] * W || x > crop[2] * W || H - y < crop[1] * H || H - y - tile > crop[3] * H) continue; gl.scissor(x, y, tile, tile); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.readPixels(x, y, 1, 1, gl.RGBA, gl.FLOAT, pixel) }
            alive(); if (Date.now() - last > 60000) { last = Date.now(); console.log(f + 1 + ' of ' + spp) }
                if ((f + 1) % 12 === 0 || f + 1 === spp) { const now = spots.map(s => { gl.readBuffer(s); const a = new Float32Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.FLOAT, a); return a }); gl.readBuffer(gl.COLOR_ATTACHMENT0); if (gl.isContextLost()) throw new Error('lost'); kept = now; done = f + 1 }
                await new Promise(r => setTimeout(r, 4)) }
            break
        } catch (e) { if (e.message !== 'lost' || ++falls > 12) throw e; console.log('graphics reset, going on from ' + done); await new Promise(r => setTimeout(r, 5000)) } }
        const { gl, compile, aux, spare, light } = g
        // Smooths the light and leaves the pictures and edges alone: the colour of things is divided out first.
        const soft = gl.createProgram(); gl.attachShader(soft, compile(gl.VERTEX_SHADER, '#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.0-1.0,0,1);}')); gl.attachShader(soft, compile(gl.FRAGMENT_SHADER, files.soft)); gl.linkProgram(soft); if (!gl.getProgramParameter(soft, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(soft)); gl.useProgram(soft)
        gl.disable(gl.BLEND); gl.scissor(0, 0, W, H); const u = n => gl.getUniformLocation(soft, n); ['A0', 'A1', 'A2', 'A3', 'B0', 'B1', 'B2'].forEach((n, i) => gl.uniform1i(u(n), 4 + i))
        aux.tex.slice(0, 3).forEach((t, i) => { gl.activeTexture(gl.TEXTURE8 + i); gl.bindTexture(gl.TEXTURE_2D, t) }); let from = light, to = spare
        for (let pass = 0; pass < 6; pass++) { from.tex.forEach((t, i) => { gl.activeTexture(gl.TEXTURE4 + i); gl.bindTexture(gl.TEXTURE_2D, t) }); gl.bindFramebuffer(gl.FRAMEBUFFER, to.fb); gl.uniform1i(u('uPass'), pass); gl.uniform1f(u('uNoise'), 6.5 / Math.sqrt(spp)); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.finish(); [from, to] = [to, from] }
        gl.bindFramebuffer(gl.FRAMEBUFFER, from.fb); if (gl.getError()) throw new Error('gl error while smoothing')
        // Of the bare room: what colour things are and what they're part of, or the light on them.
        if (albedo) gl.bindFramebuffer(gl.FRAMEBUFFER, aux.fb)
        window.layer = i => { gl.readBuffer(gl.COLOR_ATTACHMENT0 + i); const all = new Float32Array(W * H * 4); gl.readPixels(0, 0, W, H, gl.RGBA, gl.FLOAT, all); const short = new Uint16Array(W * H * 3)
            for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const s = ((H - 1 - y) * W + x) * 4, o = (y * W + x) * 3; for (let k = 0; k < 3; k++) short[o + k] = Math.round(Math.sqrt(Math.min(1, all[s + k] / (all[s + 3] || 1) / 20)) * 65535) }
            const bytes = new Uint8Array(short.buffer); let text = ''; for (let i = 0; i < bytes.length; i += 32768) text += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(text) }
    }, { source: '#version 300 es\n#define THEME ' + (finish ? 9 : room) + '\n#define SCREEN ' + (process.env.SCREEN || 0) + '\n#define THING ' + thing + '\n#define SHELF ' + shelf + (process.env.LAMP === '0' ? '\n#define NOLAMP true' : '') + '\n' + readFileSync(join(here, 'scene.glsl'), 'utf8').replace('//OBJECTS', () => readFileSync(join(here, 'objects.glsl'), 'utf8')).replace('//FINISH', finish ? '#define ROOM ' + finish.room + '\nconst vec3 ' + ['pale', 'dark', 'wall', 'shade', 'wool'].map(k => k.toUpperCase() + ' = vec3(' + finish[k].map(x => x.toFixed(4)) + ')').join(', ') + ';' : ''), files, scene, W, H, spp: +spp, crop: crop.split(',').map(Number), bare, albedo })
    const made = Buffer.concat(await (async () => { const all = []; for (let i = 0; i < 4; i++) all.push(Buffer.from(await page.evaluate(i => window.layer(i), i), 'base64')); return all })())
    if (bare) {
        // Packed on the way out, as it goes over the network. Of the albedo only its colour and what it's
        // part of is wanted; light goes in the encoding the pictures use.
        const short = new Uint16Array(made.buffer, made.byteOffset, made.length / 2), n = W * H * 3, tops = [1.6, 4, 2, 2.5]
        if (albedo) short.fill(0, n, n * 3)
        const bytes = albedo ? made : Uint8Array.from(short, (v, i) => Math.min(255, Math.round(Math.cbrt((v / 65535) ** 2 * 20 / tops[Math.floor(i / n)]) * 255)))
        writeFileSync(join(root, 'out', out + '.raw.gz'), gzipSync(bytes, { level: 5 }))
    } else writeFileSync(join(root, 'out', out + '.raw'), made)
    console.log(JSON.stringify({ room, spp, W, H, seconds: Math.round((Date.now() - started) / 1000) }))
} finally { await browser.close() }
