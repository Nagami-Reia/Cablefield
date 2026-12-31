// Offline conversion of the owner's local model. Drop emblem geometry and baked desktop.
import fs from 'node:fs';
const b = fs.readFileSync(process.argv[2]),
  offset = 20 + b.readUInt32LE(12);
const gltf = JSON.parse(b.toString('utf8', 20, offset)),
  bin = b.subarray(offset + 8);
const lid = gltf.meshes[0];
for (const p of lid.primitives.filter((p) => gltf.materials[p.material].name === 'Mirror')) {
  for (const i of [p.indices, ...Object.values(p.attributes)]) {
    const v = gltf.bufferViews[gltf.accessors[i].bufferView];
    bin.fill(0, v.byteOffset, v.byteOffset + v.byteLength);
  }
}
lid.primitives = lid.primitives.filter((p) => gltf.materials[p.material].name !== 'Mirror');
gltf.nodes[1].name = 'Notebook';
const image = gltf.images.find((i) => i.name === 'Display');
const view = gltf.bufferViews[image.bufferView];
bin.fill(0, view.byteOffset, view.byteOffset + view.byteLength);
image.bufferView = gltf.images.find((i) => i.name === 'Grille').bufferView;
gltf.materials[3] = { name: 'Blank', pbrMetallicRoughness: { baseColorFactor: [0, 0, 0, 1] } };
let json = Buffer.from(JSON.stringify(gltf));
const n = Math.ceil(json.length / 4) * 4;
const out = Buffer.alloc(28 + n + bin.length, 32);
b.copy(out, 0, 0, 20);
out.writeUInt32LE(out.length, 8);
out.writeUInt32LE(n, 12);
json.copy(out, 20);
b.copy(out, 20 + n, offset);
fs.writeFileSync(new URL('Models/Notebook.glb', import.meta.url), out);
