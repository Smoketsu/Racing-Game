// Prepares the game's models for the Godot port: reads the full-size downloads in RAW_DIR and writes
// godot/models/<id>.glb with only the colour texture (512 px, WebP) and no geometry compression,
// which Godot imports directly. The bump and shine textures are dropped: they tripled the download for little gain.
// Run with: RAW_DIR=models-raw node tools/godot_models.mjs
import { readdir } from 'node:fs/promises';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { prune, textureCompress, dedup } from '@gltf-transform/functions';
import sharp from 'sharp';

const RAW_DIR = process.env.RAW_DIR ?? 'models-raw'; // where tools/models.mjs keeps the full-size downloads
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
for (const file of (await readdir(RAW_DIR)).filter((f) => f.endsWith('.glb'))) {
  // These models now have their own editable source in tour_models.py.
  if (/^(cat-|kart-|wheel-tour\.|prop-treatbag\.)/.test(file)) continue;
  const doc = await io.read(`${RAW_DIR}/${file}`);
  for (const material of doc.getRoot().listMaterials()) {
    material.setNormalTexture(null).setMetallicRoughnessTexture(null).setOcclusionTexture(null).setEmissiveTexture(null);
    material.setMetallicFactor(0).setRoughnessFactor(0.9); // a matte, toy-like finish
  }
  await doc.transform(prune(), dedup(), textureCompress({ encoder: sharp, targetFormat: 'webp', resize: [512, 512] }));
  await io.write(`godot/models/${file}`, doc);
}
console.log('done');
