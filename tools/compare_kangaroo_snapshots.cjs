const fs = require("node:fs");
const zlib = require("node:zlib");

function paeth(a, b, c) {
    const estimate = a + b - c;
    const da = Math.abs(estimate - a);
    const db = Math.abs(estimate - b);
    const dc = Math.abs(estimate - c);
    if (da <= db && da <= dc) return a;
    if (db <= dc) return b;
    return c;
}

function readPng(path) {
    const file = fs.readFileSync(path);
    const width = file.readUInt32BE(16);
    const height = file.readUInt32BE(20);
    const channels = file[25] === 6 ? 4 : 3;
    if (file[24] !== 8 || ![2, 6].includes(file[25]) || file[28] !== 0) {
        throw new Error("Expected a non-interlaced RGB/RGBA8 screenshot");
    }
    const chunks = [];
    for (let offset = 8; offset < file.length;) {
        const length = file.readUInt32BE(offset);
        if (file.toString("ascii", offset + 4, offset + 8) === "IDAT") {
            chunks.push(file.subarray(offset + 8, offset + 8 + length));
        }
        offset += length + 12;
    }
    const raw = zlib.inflateSync(Buffer.concat(chunks));
    const stride = width * channels;
    const pixels = Buffer.alloc(height * stride);
    for (let y = 0; y < height; y++) {
        const filter = raw[y * (stride + 1)];
        for (let x = 0; x < stride; x++) {
            const index = y * stride + x;
            const left = x >= channels ? pixels[index - channels] : 0;
            const up = y > 0 ? pixels[index - stride] : 0;
            const corner = y > 0 && x >= channels ? pixels[index - stride - channels] : 0;
            const predictors = [0, left, up, Math.floor((left + up) / 2), paeth(left, up, corner)];
            pixels[index] = raw[y * (stride + 1) + x + 1] + predictors[filter];
        }
    }
    return { width, height, channels, pixels };
}

const before = JSON.parse(fs.readFileSync("tests/kangaroo-profile-before.log"));
const after = JSON.parse(fs.readFileSync("tests/kangaroo-profile-after.log"));
if (JSON.stringify(before.physics) !== JSON.stringify(after.physics)) {
    throw new Error("Gameplay collision snapshots differ");
}
console.log("COLLISIONS identical", before.physics.length);
for (const view of ["start", "course", "coast", "cliff", "section1", "section3", "section5"]) {
    const a = readPng("tests/kangaroo-profile-before-" + view + ".png");
    const b = readPng("tests/kangaroo-profile-after-" + view + ".png");
    if (a.width !== b.width || a.height !== b.height) throw new Error("Snapshot sizes differ");
    let changed = 0, above3 = 0, above10 = 0, edgeDifferences = 0, sum = 0, maximum = 0;
    for (let index = 0; index < a.width * a.height; index++) {
        let pixelMaximum = 0;
        for (let channel = 0; channel < 3; channel++) {
            const difference = Math.abs(a.pixels[index * a.channels + channel] - b.pixels[index * b.channels + channel]);
            sum += difference;
            pixelMaximum = Math.max(pixelMaximum, difference);
        }
        if (pixelMaximum > 0) changed++;
        if (pixelMaximum > 3) above3++;
        if (pixelMaximum > 10) {
            above10++;
            const x = index % a.width;
            const y = Math.floor(index / a.width);
            let contrast = 0;
            for (let dy = -1; dy <= 1; dy++) {
                for (let dx = -1; dx <= 1; dx++) {
                    const nx = Math.max(0, Math.min(a.width - 1, x + dx));
                    const ny = Math.max(0, Math.min(a.height - 1, y + dy));
                    for (let channel = 0; channel < 3; channel++) {
                        contrast = Math.max(contrast, Math.abs(
                            a.pixels[index * a.channels + channel] -
                            a.pixels[(ny * a.width + nx) * a.channels + channel]));
                    }
                }
            }
            if (contrast > 10) edgeDifferences++;
        }
        maximum = Math.max(maximum, pixelMaximum);
    }
    console.log(view, JSON.stringify({ changed, above3, above10, edgeDifferences, mean: sum / (a.width * a.height * 3), maximum }));
}
