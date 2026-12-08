// Writes every track of the web version (TRACKS in src/config.js) as an editable Godot scene in godot/tracks/.
// Run with: node tools/godot_export.mjs
// Each scene is a Path3D with godot/scripts/track.gd on it (the road follows its curve), the room's walls,
// and the scenery as ordinary nodes. Running it again overwrites the scenes, including any edits made in Godot.
import { writeFile, mkdir } from 'node:fs/promises';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { getBounds } from '@gltf-transform/functions';
import * as C from '../src/config.js';
import { buildTrack, layoutRoom } from '../src/track.js';

const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const f = (v) => +v.toFixed(3); // numbers are written to the millimetre
const vec = (x, y, z) => `Vector3(${f(x)}, ${f(y)}, ${f(z)})`;
const color = (hex) => { const n = parseInt(hex.slice(1), 16); return `Color(${f((n >> 16) / 255)}, ${f(((n >> 8) & 255) / 255)}, ${f((n & 255) / 255)}, 1)`; };
const boundsOf = {}; // model id -> its bounding box, read once from the .glb
async function modelBounds(id) {
  return boundsOf[id] ??= getBounds((await io.read(`godot/models/prop-${id}.glb`)).getRoot().getDefaultScene() ?? (await io.read(`godot/models/prop-${id}.glb`)).getRoot().listScenes()[0]);
}

await mkdir('godot/tracks', { recursive: true });
for (const [id, def] of Object.entries(C.TRACKS)) {
  const built = buildTrack(def), room = layoutRoom(built, def), n = built.samples.length;
  const ext = [], sub = [], nodes = []; // the three parts of a scene file: outside files used, resources defined inside, and the nodes
  const models = new Map(); // model id -> its ext_resource id
  const useModel = (m) => { if (!models.has(m)) { models.set(m, `m_${m}`); ext.push(`[ext_resource type="PackedScene" path="res://models/prop-${m}.glb" id="m_${m}"]`); } return models.get(m); };
  const mats = new Map(); // colour -> material sub_resource id
  const useMat = (hex) => { if (!mats.has(hex)) { mats.set(hex, `mat_${mats.size}`); sub.push(`[sub_resource type="StandardMaterial3D" id="mat_${mats.size - 1}"]\nalbedo_color = ${color(hex)}`); } return mats.get(hex); };
  let boxes = 0;
  // A block: a holder node at its base (so it can be turned and tilted about the floor) with the box mesh inside.
  // (hex may also be the id of a material defined in the scene, written as 'sub:<id>')
  const block = (name, parent, [w, h, l], hex, x, y, z, turn = 0, tilt = 0) => {
    sub.push(`[sub_resource type="BoxMesh" id="box_${boxes}"]\nsize = ${vec(w, h, l)}`);
    nodes.push(`[node name="${name}" type="Node3D" parent="${parent}"]\nposition = ${vec(x, y, z)}\nrotation = ${vec(0, turn, tilt)}`,
      `[node name="Mesh" type="MeshInstance3D" parent="${parent}/${name}"]\nposition = ${vec(0, h / 2, 0)}\nmesh = SubResource("box_${boxes++}")\nsurface_material_override/0 = SubResource("${hex.startsWith('sub:') ? hex.slice(4) : useMat(hex)}")`);
  };

  // The curve: one point per corner point of the track, at the height its hills give it, with handles that make a smooth loop.
  const hillAt = (fraction) => {
    const hills = def.hills ?? [];
    if (!hills.length) return 0;
    const next = hills.findIndex(([at]) => at > fraction);
    if (next <= 0) return hills.at(next)[1];
    const [a, ha] = hills[next - 1], [b, hb] = hills[next], u = (fraction - a) / (b - a);
    return ha + (hb - ha) * u * u * (3 - 2 * u);
  };
  const pts = def.points.map(([x, z]) => {
    let near = 0; // the built sample nearest this corner point tells how far round the lap it is
    built.samples.forEach((s, i) => { if ((s.x - x) ** 2 + (s.z - z) ** 2 < (built.samples[near].x - x) ** 2 + (built.samples[near].z - z) ** 2) near = i; });
    return [x, hillAt(near / n), z];
  });
  const data = [];
  pts.forEach((p, i) => {
    const prev = pts.at(i - 1), next = pts[(i + 1) % pts.length];
    const dx = next[0] - prev[0], dz = next[2] - prev[2], len = Math.hypot(dx, dz);
    const before = Math.hypot(p[0] - prev[0], p[2] - prev[2]) / 3, after = Math.hypot(next[0] - p[0], next[2] - p[2]) / 3; // handle lengths: a third of the way to each neighbour
    data.push(f(-dx / len * before), 0, f(-dz / len * before), f(dx / len * after), 0, f(dz / len * after), ...p.map(f)); // in handle, out handle, position
  });
  sub.push(`[sub_resource type="Curve3D" id="curve"]\nclosed = true\n_data = {\n"points": PackedVector3Array(${data.join(', ')}),\n"tilts": PackedFloat32Array(${pts.map(() => 0).join(', ')})\n}\npoint_count = ${pts.length}`);

  const raised = def.room.raised, floorY = -(raised?.height ?? 0);
  const name = def.name.replace(/[^A-Za-z0-9]/g, '');
  nodes.push(`[node name="${name}" type="Path3D"]\ncurve = SubResource("curve")\nscript = ExtResource("track")\nwidth = ${f(def.width)}\nroad_color = ${color(def.colors.road)}\nshoulder_color = ${color(def.colors.groundB)}\nground_color = ${color(def.colors.groundA)}\nsky_color = ${color(def.colors.sky)}\ngap_color = ${color(def.colors.water)}\ntunnel_color = ${color(def.colors.tunnel ?? def.colors.props[2])}\nshelf_color = ${color(def.colors.shelf ?? '#b98b5a')}\nshelf_props = Array[String]([${def.props.map((x) => `"${x}"`).join(', ')}])\nground_pattern = ${['plain', 'checker', 'planks', 'stripes', 'bricks'].indexOf(def.room.ground.pattern)}\nground_color_b = ${color(def.colors.groundB)}\nground_tile = ${f(def.room.ground.tile)}\npool = ${!!def.room.pool}\npool_color = ${color(def.room.pool?.color ?? '#4fc3f7')}\nground_margin = ${f(raised?.edge ?? def.room.margin)}`);

  // Features: markers on the road for jumps, Treat Strips and tunnels (see godot/scripts/feature.gd).
  nodes.push(`[node name="Features" type="Node3D" parent="."]`);
  const marker = (label, kind, index, out = 0, extra = '') => { const s = built.samples[index % n];
    nodes.push(`[node name="${label}" type="Marker3D" parent="Features"]\nposition = ${vec(s.x + s.nx * out, 0, s.z + s.nz * out)}\nscript = ExtResource("feature")\nkind = ${kind}${extra}`); };
  built.jumps.forEach((j, i) => marker(`Jump${i + 1}`, 0, j));
  built.pads.forEach((p, i) => marker(`TreatStrip${i + 1}`, 1, p.index, p.offset));
  built.tunnels.forEach((t, i) => marker(`Tunnel${i + 1}`, 2, t.index, 0, `\nlength = ${t.length}`));
  built.bags.forEach((b, i) => marker(`TreatBags${i + 1}`, 3, b));
  built.hazards.forEach((h, i) => {
    const common = `\neffect = "${h.effect ?? 'none'}"\nmodel = "${h.model ?? ''}"\nsize = ${f(h.size ?? 5)}`;
    if (h.kind === 'mover') marker(`${h.model}${i + 1}`, 4, h.index, h.lateral, `${common}\nalong = ${f(h.along)}\nsweep = ${f(h.sweep)}\nrate = ${f(h.rate)}`);
    else marker(`Zone${i + 1}`, 5, h.index, 0, `\nlength = ${h.length}${common}\ncolor = ${color(h.color)}\nperiod = ${f(h.period ?? 0)}\non = ${f(h.on ?? 0)}\ngrip = ${f(h.grip ?? 1)}\nspeed = ${f(h.speed ?? 1)}\npush = ${f(h.push ?? 0)}`);
  });

  // Branches: shortcuts, alternate routes and skyways, each a path you can redraw (see godot/scripts/branch.gd).
  nodes.push(`[node name="Branches" type="Node3D" parent="."]`);
  built.branches.forEach((b, i) => {
    const every = b.samples.filter((_, k) => k % 5 === 0 && k < b.samples.length - 3), end = built.samples[b.to];
    const line = [...every.map((s) => [s.x, 0, s.z]), [end.x, 0, end.z]], flat = [];
    line.forEach((p, k) => {
      const prev = line[Math.max(0, k - 1)], next = line[Math.min(line.length - 1, k + 1)];
      const dx = next[0] - prev[0], dz = next[2] - prev[2], len = Math.hypot(dx, dz) || 1;
      const before = k ? Math.hypot(p[0] - prev[0], p[2] - prev[2]) / 3 : 0, after = k < line.length - 1 ? Math.hypot(next[0] - p[0], next[2] - p[2]) / 3 : 0;
      flat.push(f(-dx / len * before), 0, f(-dz / len * before), f(dx / len * after), 0, f(dz / len * after), ...p.map(f));
    });
    sub.push(`[sub_resource type="Curve3D" id="branch_${i}"]\n_data = {\n"points": PackedVector3Array(${flat.join(', ')}),\n"tilts": PackedFloat32Array(${line.map(() => 0).join(', ')})\n}\npoint_count = ${line.length}`);
    const kind = b.lift ? 'Skyway' : b.width < built.width ? 'Shortcut' : 'Alternate';
    nodes.push(`[node name="${kind}${i + 1}" type="Path3D" parent="Branches"]\ncurve = SubResource("branch_${i}")\nscript = ExtResource("branch")\nwidth = ${f(b.width)}\ntreat_strip = ${b.pad != null}\nskyway = ${b.lift > 0}`);
  });

  // The room: walls, and for a raised track the block it stands on and the floor far below.
  nodes.push(`[node name="Room" type="Node3D" parent="."]`);
  const midX = room.x0 + room.w / 2, midZ = room.z0 + room.l / 2;
  if (def.room.walls) {
    const { a, b, height, tile, pattern } = def.room.walls;
    // The walls' pattern: the same shader as the floor, told that it is on a wall.
    ext.push(`[ext_resource type="Shader" path="res://scripts/floor.gdshader" id="pattern"]`);
    sub.push(`[sub_resource type="ShaderMaterial" id="wall"]\nshader = ExtResource("pattern")\nshader_parameter/a = ${color(a)}\nshader_parameter/b = ${color(b)}\nshader_parameter/tile = ${f(tile)}\nshader_parameter/kind = ${['plain', 'checker', 'planks', 'stripes', 'bricks'].indexOf(pattern)}\nshader_parameter/upright = true`);
    [['North', midX, room.z0, room.w, 0], ['South', midX, room.z0 + room.l, room.w, 0], ['West', room.x0, midZ, room.l, Math.PI / 2], ['East', room.x0 + room.w, midZ, room.l, Math.PI / 2]]
      .forEach(([side, x, z, length, turn]) => block(`Wall${side}`, 'Room', [length, height, 2], 'sub:wall', x, floorY, z, turn));
  }
  if (raised) {
    const cx = (room.minX + room.maxX) / 2, cz = (room.minZ + room.maxZ) / 2;
    block('Block', 'Room', [room.maxX - room.minX + 2 * raised.edge, raised.height - 0.2, room.maxZ - room.minZ + 2 * raised.edge], raised.side, cx, floorY, cz);
    block('Floor', 'Room', [room.w, 1, room.l], raised.floor.a, midX, floorY - 1, midZ);
  }

  // Scenery: furniture models, blocks and tables, each a node you can move in the editor.
  nodes.push(`[node name="Scenery" type="Node3D" parent="."]`);
  for (const [i, p] of room.pieces.entries()) {
    const y = p.y ?? 0, label = `${p.id ?? p.kind}${i}`;
    if (p.kind === 'model') {
      // A holder at the spot, turned and scaled; inside it the model, turned to face forward and shifted so its base is centred on the holder.
      const { min, max } = await modelBounds(p.id), facing = C.MODEL_YAW[`prop-${p.id}`] ?? C.MODEL_FACING;
      const turned = [[min[0], min[2]], [min[0], max[2]], [max[0], min[2]], [max[0], max[2]]].map(([x, z]) => [x * Math.cos(facing) + z * Math.sin(facing), -x * Math.sin(facing) + z * Math.cos(facing)]);
      const xs = turned.map((c) => c[0]), zs = turned.map((c) => c[1]);
      const size = [Math.max(...xs) - Math.min(...xs), max[1] - min[1], Math.max(...zs) - Math.min(...zs)], k = p.size / Math.max(...size);
      const motion = p.bob || p.spin || p.sway ? `\nscript = ExtResource("sway")\nbob = ${f(p.bob ?? 0)}\nspin = ${f(p.spin ?? 0)}\nsway = ${f(p.sway ?? 0)}` : '';
      nodes.push(`[node name="${label}" type="Node3D" parent="Scenery"]\nposition = ${vec(p.x, y, p.z)}\nrotation = ${vec(0, p.turn, 0)}\nscale = ${vec(k, k, k)}${motion}`,
        `[node name="Model" parent="Scenery/${label}" instance=ExtResource("${useModel(p.id)}")]\nposition = ${vec(-(Math.max(...xs) + Math.min(...xs)) / 2, -min[1], -(Math.max(...zs) + Math.min(...zs)) / 2)}\nrotation = ${vec(0, facing, 0)}`);
    } else if (p.kind === 'box') {
      block(label, 'Scenery', p.size, p.color, p.x, y, p.z, p.turn, (p.tilt ?? 0) * Math.PI / 180);
    } else { // table: a top on four legs
      const [w, h, l] = p.size, leg = C.TABLE_LEG;
      nodes.push(`[node name="${label}" type="Node3D" parent="Scenery"]\nposition = ${vec(p.x, y, p.z)}\nrotation = ${vec(0, p.turn, 0)}`);
      block('Top', `Scenery/${label}`, [w, h / 10, l], p.color, 0, h * 0.9, 0);
      [[-1, -1], [-1, 1], [1, -1], [1, 1]].forEach(([sx, sz], j) => block(`Leg${j}`, `Scenery/${label}`, [leg, h * 0.9, leg], p.color, sx * (w / 2 - leg), 0, sz * (l / 2 - leg)));
    }
  }
  ext.unshift(`[ext_resource type="Script" path="res://scripts/track.gd" id="track"]`, `[ext_resource type="Script" path="res://scripts/feature.gd" id="feature"]`, `[ext_resource type="Script" path="res://scripts/branch.gd" id="branch"]`, `[ext_resource type="Script" path="res://scripts/sway.gd" id="sway"]`);
  await writeFile(`godot/tracks/${id}.tscn`, `[gd_scene load_steps=${ext.length + sub.length + 1} format=3]\n\n${ext.join('\n')}\n\n${sub.join('\n\n')}\n\n${nodes.join('\n\n')}\n`);
  console.log(id, `${pts.length} curve points, ${room.pieces.length} scenery pieces`);
}
