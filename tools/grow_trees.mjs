// Grows the trees with EZ-Tree (MIT) and writes their raw shapes for
// tools/pack_trees.gd to turn into meshes.
// Run from a folder where "three" and "@dgreenheck/ez-tree" are installed:
//   node <path>/tools/grow_trees.mjs <folder to write to>
import { createRequire } from 'node:module';
import { copyFileSync, mkdirSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

// The library loads its pictures when it starts, which only a browser can do.
globalThis.document = { createElementNS: () => ({ addEventListener() {}, removeEventListener() {} }) };
const need = createRequire(pathToFileURL(process.cwd() + '/'));
// Its package is marked as a module, so the CommonJS build needs its own ending.
copyFileSync('node_modules/@dgreenheck/ez-tree/build/ez-tree.umd.js', 'node_modules/ez-tree.cjs');
const { Tree } = need('./node_modules/ez-tree.cjs');

const out = process.argv[2];
mkdirSync(out, { recursive: true });

// Each kind starts from a preset. "tall" is its height in meters, and "leaf"
// picks the cut-out: 0 oak, 1 ash, 2 aspen, 3 pine.
const kinds = {
  oak: { preset: 'Oak Medium', seed: 35729, tall: 13.5, leaf: 0, count: 5, size: 6.4 },
  maple: { preset: 'Oak Medium', seed: 4410, tall: 12.0, leaf: 0, count: 5, size: 6.4, angle: 46 },
  ash: { preset: 'Ash Medium', seed: 29919, tall: 14.5, leaf: 1, count: 6, size: 7.6 },
  poplar: { preset: 'Aspen Medium', seed: 8111, tall: 15.0, leaf: 2, count: 14, size: 6.6 },
  pine: { preset: 'Pine Medium', seed: 13977, tall: 16.0, leaf: 3, count: 10, size: 5.2, limbs: 60 },
};

for (const [name, kind] of Object.entries(kinds)) {
  const tree = new Tree();
  tree.loadPreset(kind.preset);
  const o = tree.options;
  o.seed = kind.seed;
  o.leaves.count = kind.count;
  o.leaves.size = kind.size;
  if (kind.angle) o.branch.angle[1] = kind.angle;
  if (kind.limbs) o.branch.children[0] = kind.limbs;
  // Fewer sides and joints than the presets, since a whole forest is drawn.
  Object.assign(o.branch.sections, name === 'pine' ? { 0: 8, 1: 3 } : { 0: 8, 1: 5, 2: 3, 3: 1 });
  Object.assign(o.branch.segments, name === 'pine' ? { 0: 7, 1: 3 } : { 0: 8, 1: 5, 2: 3, 3: 3 });
  tree.generate();
  const { branches, leaves } = tree;
  let top = 0;
  for (const part of [branches.verts, leaves.verts]) for (let i = 1; i < part.length; i += 3) top = Math.max(top, part[i]);
  const scale = kind.tall / top;
  const shape = {
    leaf: kind.leaf,
    branch: { at: branches.verts.map((v) => v * scale), normal: branches.normals, uv: branches.uvs, index: branches.indices },
    leaves: { at: leaves.verts.map((v) => v * scale) },
  };
  writeFileSync(`${out}/${name}.json`, JSON.stringify(shape));
  console.log(name, 'wood triangles', branches.indices.length / 3, 'leaf triangles', leaves.verts.length / 6, 'raw height', top.toFixed(1));
}
