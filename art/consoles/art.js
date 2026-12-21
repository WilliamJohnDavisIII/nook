import { execFileSync } from 'node:child_process'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const logos = join(dirname(fileURLToPath(import.meta.url)), 'logos')
// A sheet of artwork, w by h, holding whatever's drawn on it.
export const sheet = (w, h, inside, px) => ({ px, svg: `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}">${inside}</svg>` })
export const text = (x, y, size, words, { fill = '#fff', weight = 700, italic = false, anchor = 'middle', spacing = 0, more = '' } = {}) =>
    `<text x="${x}" y="${y}" font-family="Liberation Sans" font-size="${size}" font-weight="${weight}" fill="${fill}" text-anchor="${anchor}" letter-spacing="${spacing}" ${italic ? 'font-style="italic"' : ''} ${more}>${words}</text>`
// A logo from the folder, fitted into a box, in its own colours or all in one.
export const logo = (file, x, y, w, h, colour) => {
    const id = 'f' + Math.round(x * 97 + y * 31), data = execFileSync('rsvg-convert', ['-h', '700', join(logos, file)], { maxBuffer: 1 << 26 }).toString('base64')
    const image = `<image x="${x}" y="${y}" width="${w}" height="${h}" preserveAspectRatio="xMidYMid meet" xlink:href="data:image/png;base64,${data}"/>`
    if (!colour) return image
    const n = [1, 3, 5].map(i => parseInt(colour.slice(i, i + 2), 16) / 255)
    return `<filter id="${id}" color-interpolation-filters="sRGB"><feColorMatrix values="0 0 0 0 ${n[0]} 0 0 0 0 ${n[1]} 0 0 0 0 ${n[2]} 0 0 0 1 0"/></filter><g filter="url(#${id})">${image}</g>`
}
// Just a piece of a logo (its place given as shares of the whole), in one colour.
// key says what counts as ink: its shape ('alpha'), or its light or dark parts.
export const piece = (file, [px, py, pw, ph], x, y, w, h, colour, key = 'alpha', fit = 'xMidYMid meet') => {
    const image = execFileSync('rsvg-convert', ['-h', '900', join(logos, file)], { maxBuffer: 1 << 26 })
    const mask = { alpha: ['-alpha', 'extract'], light: ['-background', 'black', '-flatten', '-channel', 'G', '-separate'], dark: ['-background', 'white', '-flatten', '-channel', 'G', '-separate', '-negate'] }[key]
    const crop = ['-gravity', 'NorthWest', '-crop', `${pw * 100}%x${ph * 100}%+%[fx:w*${px}]+%[fx:h*${py}]`]
    const [iw, ih] = execFileSync('magick', ['png:-', '-format', '%w %h', 'info:'], { input: image }).toString().split(' ').map(Number)
    crop[3] = [Math.round(pw * iw) + 'x' + Math.round(ph * ih), Math.round(px * iw), Math.round(py * ih)].join('+')
    const out = execFileSync('magick', ['png:-', ...mask, '+channel', ...crop, '+repage', '-background', colour, '-alpha', 'shape', 'png32:-'], { input: image, maxBuffer: 1 << 26 })
    return `<image x="${x}" y="${y}" width="${w}" height="${h}" preserveAspectRatio="${fit}" xlink:href="data:image/png;base64,${out.toString('base64')}"/>`
}
// A logo's own colours, but only part of it.
export const window_ = (file, [px, py, pw, ph], x, y, w, h) =>
    `<svg x="${x}" y="${y}" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" overflow="hidden">${logo(file, -px * w / pw, -py * h / ph, w / pw, h / ph).replace('xMidYMid meet', 'none')}</svg>`
// The moulded Nintendo badge most of them carry.
export const badge = () => sheet(100, 26, piece('Nintendo.svg', [0.07, 0.17, 0.86, 0.66], 0, 0, 100, 26, '#ffffff', 'light', 'none'), 900)
