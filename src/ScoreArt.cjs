// Two 24px crops in a 64x32 BGRA atlas. Generate before signing the DLL.
const fs = require('node:fs');
const crypto = require('node:crypto');
const sheet = Buffer.alloc(128 + 64 * 32 * 4);
for (const [word, value] of Object.entries({
    0: 0x20534444, 1: 124, 2: 0x100f, 3: 32, 4: 64, 5: 256,
    19: 32, 20: 0x41, 22: 32, 23: 0xff0000, 24: 0xff00, 25: 0xff,
    26: 0xff000000, 27: 0x1000
})) sheet.writeUInt32LE(value, word * 4);

function mix(a, b, t) {
    return a.map((v, i) => v + (b[i] - v) * t);
}
function sample(x, y, hot) {
    const r = Math.hypot(x, y);
    if (r >= 12) return [0, 0, 0, 0];
    if (r >= 10) return hot ? [255, 197, 76, 195 * (12-r)/2] : [0, 0, 0, 0];
    const light = (10 - y) / 20;
    let c;
    if (r >= 9.5) c = hot ? [255, 234, 151] : [50, 36, 20];
    else if (r >= 8.15) c = mix(hot ? [249, 167, 49] : [137, 95, 42],
                                 hot ? [255, 255, 222] : [250, 227, 165], light);
    else if (r >= 7.4) c = hot ? [240, 178, 69] : [67, 45, 28];
    else {
        // A single inset disc and a bevelled bar, both inside the same radius.
        c = mix(hot ? [100, 43, 26] : [54, 35, 37],
                hot ? [189, 91, 45] : [134, 68, 54], light);
        const edge = Math.hypot(Math.max(0, Math.abs(x)-4.5), y);
        if (edge < 1.65) c = hot ? [255, 255, 233] : mix([211, 165, 92], [255, 246, 202], (1.65-y)/3.3);
        else if (edge < 2.2) c = [64, 33, 22];
    }
    return [...c, 255];
}
const N = 16;
for (const hot of [0, 1]) for (let y=0; y<24; y++) for (let x=0; x<24; x++) {
    let R=0, G=0, B=0, A=0;
    for (let j=0; j<N; j++) for (let i=0; i<N; i++) {
        const [r,g,b,a] = sample(x-12+(i+.5)/N, y-12+(j+.5)/N, hot);
        R+=r*a; G+=g*a; B+=b*a; A+=a;
    }
    if (A) sheet.set([B/A, G/A, R/A, A/(N*N)].map(Math.round), 128+4*(64*y+32*hot+x));
}
const sha = crypto.createHash('sha256').update(sheet).digest('hex');
const rows = [];
for (let i=0; i<sheet.length; i+=32) rows.push([...sheet.subarray(i,i+32)].join(','));
fs.writeFileSync(process.argv[2], 'static const unsigned char scoreDDS[]={\n'+rows.join(',\n')+'\n};\n'+
    'static const unsigned short scoreName[]=L"\\\\Civ5NetModIcons\\\\'+sha+'.dds";\n');
if (process.argv[3]) fs.writeFileSync(process.argv[3],sheet);
