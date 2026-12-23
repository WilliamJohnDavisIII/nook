.pragma library

// Where each thing was when it was rendered: left, top, width and height, in the room's own
// units. art/room/pack.py prints them.
var boxes = {
    note: [660.62, 90.62, 523.75, 590.62],
    back: [718.12, 113.12, 420.62, 588.75],
    tray: [172.5, 712.5, 1056.88, 165],
    cat: [1040.62, 443.75, 455.62, 223.12],
    tile: [717.5, 795, 48.75, 65.62],
    blanket: [1011.25, 610.62, 604.38, 68.75],
    books: [1010.62, 455.62, 243.75, 208.12],
    plant: [1398.75, 338.12, 172.5, 300.62],
    radio: [1223.12, 389.38, 326.25, 263.75],
    pad: [1200.62, 532.5, 286.25, 129.38],
    yarn: [1191.88, 445, 268.75, 217.5],
    painting: [1166.25, 427.5, 290.62, 220.62],
    candle: [1238.12, 450.62, 210.62, 205],
    teapot: [1162.5, 460.62, 298.75, 199.38],
    duck: [1151.88, 462.5, 333.75, 191.25],
    globe: [1233.12, 390, 189.38, 271.25],
    camera: [1195, 489.38, 253.75, 168.12],
    apples: [1203.75, 468.75, 238.12, 190.62],
    cactus: [1248.12, 391.25, 154.38, 269.38],
    engine: [1170, 469.38, 301.25, 192.5],
    brushes: [1226.25, 377.5, 177.5, 283.75],
    lavender: [1242.5, 373.75, 151.25, 283.75],
    bear: [1216.25, 397.5, 230, 268.12],
    robot: [1229.38, 377.5, 183.75, 281.88],
    volumes: [1166.88, 420, 350.62, 247.5],
    blocks: [1188.12, 478.75, 300.62, 181.25],
    cones: [1216.88, 500.62, 243.75, 156.88],
    cartridges: [1177.5, 456.88, 292.5, 203.12]
};

// The radio's dial, from its corner: across, down, and how wide.
var dial = [265.4, 101.2, 79.9];

// Where a point in the room is in the picture. It's in centimetres: across from the middle of
// a 16:10 screen, up from the shelf, and out from the front of it.
function at(x, y, z) {
    var f = 96 / (96 - z);
    return [800 + x * f * 24, (15.8333 - (y - 12.5) * f) * 24];
}

// What's kept on each shelf besides games: before the first one, and after the last. Every
// shelf starts with something of its own, and whatever's on two shelves is well apart.
var order = ["recent", "favourites", "nes", "snes", "n64", "gc", "wii", "gb", "gbc", "gba", "nds", "genesis", "dreamcast", "ps1", "ps2", "psp"];
var kept = [
    { left: "globe", right: ["duck"] },
    { left: "bear", right: ["painting", "candle"] },
    { left: "cartridges", right: ["pad", "plant"] },
    { left: "brushes", right: ["volumes"] },
    { left: "robot", right: ["radio"] },
    { left: "yarn", right: ["teapot", "apples"] },
    { left: "cactus", right: ["engine"] },
    { left: "books", right: ["camera", "candle"] },
    { left: "duck", right: ["painting", "cones"] },
    { left: "lavender", right: ["bear", "blocks"] },
    { left: "teapot", right: ["globe"] },
    { left: "apples", right: [["radio"], ["pad"]] },
    { left: "camera", right: ["robot", "plant"] },
    { left: "candle", right: ["volumes", "yarn"] },
    { left: "cones", right: ["cartridges", "cactus"] },
    { left: "blocks", right: ["painting", "engine"] }
];
function on(shelf) {
    var i = order.indexOf(shelf);
    if (i < 0) {
        i = 5;
        for (var k = 0; k < shelf.length; ++k)
            i = (i * 33 + shelf.charCodeAt(k)) % 7919;
    }
    return kept[i % kept.length];
}
// Each with where its middle goes, from the end of the shelf it's at. Without a place it goes
// where it was rendered, which is after the last game.
function before(shelf) {
    var name = on(shelf).left, wide = boxes[name][2];
    return [[name, Math.max(240, 112 + wide / 2)]];
}
function after(shelf) {
    var x = 14;
    return on(shelf).right.map(function (name) {
        if (typeof name !== "string")
            return name;
        var middle = x + boxes[name][2] / 2;
        x += boxes[name][2] + 26;
        return [name, middle];
    });
}
