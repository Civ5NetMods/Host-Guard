// Score buttons above, lobby controls below. Embedded in the signed DLL.
const fs = require('node:fs');
const crypto = require('node:crypto');
const sheet = Buffer.alloc(128 + 64 * 64 * 4);
for (const [word, value] of Object.entries({
    0: 0x20534444, 1: 124, 2: 0x100f, 3: 64, 4: 64, 5: 256,
    19: 32, 20: 0x41, 22: 32, 23: 0xff0000, 24: 0xff00, 25: 0xff,
    26: 0xff000000, 27: 0x1000
})) sheet.writeUInt32LE(value, word * 4);

function mix(a, b, t) {
    return a.map((v, i) => v + (b[i] - v) * t);
}
function sample(x, y, hot) {
    const r = Math.hypot(x, y);
    if (r >= 11) return [0, 0, 0, 0];
    if (r >= 10) return hot ? [255, 197, 76, 195 * (11-r)] : [0, 0, 0, 0];
    const light = (10 - y) / 20;
    let c;
    if (r >= 9.5) c = hot ? [255, 234, 151] : [50, 36, 20];
    else if (r >= 8.15) c = mix(hot ? [249, 167, 49] : [137, 95, 42],
                                 hot ? [255, 255, 222] : [250, 227, 165], light);
    // Keep the dark inner bevel so it doesn't merge with the glow on hover.
    else if (r >= 7.4) c = [67, 45, 28];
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
function gear(x,y) {
    const r = Math.hypot(x,y);
    const phase = Math.atan2(y,x) * 4;
    const tooth = Math.abs(Math.sin(phase)) < .74;
    if (r<3.1 || r>(tooth ? 10.1 : 7.7)) return [0,0,0,0];
    if (r<4 || (r>7 && !tooth) || r>9.5) return [173,127,57,255];
    return [...mix([198,152,77], [255,249,207], (10-y)/20),255];
}
function arrow(x,y) {
    // Chevron centred by its bounds, independent of the font baseline.
    const t = Math.max(0, Math.min(1, ((x+2.5)*5+Math.abs(y)*5)/50));
    const d = Math.hypot(x+2.5-5*t,Math.abs(y)-5*t);
    return d<=1.55 ? [253,228,165,255] : [0,0,0,0];
}
function cross(x,y) {
    const a = Math.abs(x), b = Math.abs(y);
    const t = Math.min(5,(a+b)/2);
    return Math.hypot(a-t,b-t)<=1.4 ? [253,228,165,255] : [0,0,0,0];
}
function draw(left,top,size,pixel) {
    const N = 16;
    for (let y=0; y<size; y++) for (let x=0; x<size; x++) {
        let R=0, G=0, B=0, A=0;
        for (let j=0; j<N; j++) for (let i=0; i<N; i++) {
            const [r,g,b,a] = pixel(x-size/2+(i+.5)/N, y-size/2+(j+.5)/N);
            R+=r*a; G+=g*a; B+=b*a; A+=a;
        }
        if (A) sheet.set([B/A, G/A, R/A, A/(N*N)].map(Math.round), 128+4*(64*(top+y)+left+x));
    }
}
draw(0,0,24,(x,y)=>sample(x,y,false));
draw(32,0,24,(x,y)=>sample(x,y,true));
draw(0,34,28,(x,y)=>gear(x/1.2,y/1.2));
draw(28,32,16,arrow);
draw(28,48,16,(x,y)=>arrow(-x,y));
draw(44,38,20,(x,y)=>cross(x/1.25,y/1.25));
const sha = crypto.createHash('sha256').update(sheet).digest('hex');
const rows = [];
for (let i=0; i<sheet.length; i+=32) rows.push([...sheet.subarray(i,i+32)].join(','));
fs.writeFileSync(process.argv[2], 'static const unsigned char scoreDDS[]={\n'+rows.join(',\n')+'\n};\n'+
    'static const unsigned short scoreName[]=L"\\\\Civ5NetModIcons\\\\'+sha+'.dds";\n');
if (process.argv[3]) fs.writeFileSync(process.argv[3],sheet);
