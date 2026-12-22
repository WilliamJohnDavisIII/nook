import gb from './gb.js'

// The black ones, for playing on either: the same shell as a Game Boy's.
export default { ...gb, glsl: gb.glsl.replace('0xb1afa9', '0x2b2b30').replace('m.rough = 0.46;', 'm.rough = 0.38;') }
