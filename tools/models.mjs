// Generates the game's 3D models with the Tripo API and shrinks them for phones.
// Run with: TRIPO_API_KEY=... node tools/models.mjs [id ...]
//   With no ids it makes every model in MODELS that does not already exist in public/models/.
//   Each model costs about $0.20. Raw downloads go to RAW_DIR; the shrunk files the game loads go to OUT_DIR.
import { mkdir, writeFile, access } from 'node:fs/promises';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const API = 'https://openapi.tripo3d.ai/v3'; // Tripo REST API base
const KEY = process.env.TRIPO_API_KEY ?? 'tsk_set-TRIPO_API_KEY'; // account key; sent as a bearer token
const MODEL = 'v3.1-20260211'; // Tripo model version; the standard series, about 20 credits per textured model
const RAW_DIR = process.env.RAW_DIR ?? 'models-raw'; // where full-size downloads are kept (not committed)
const OUT_DIR = 'public/models'; // where the shrunk models the game loads are written
const TEXTURE_SIZE = 512; // longest side of each texture after shrinking (px)
const PARALLEL = 4; // how many models are generated at once
const STYLE = 'cute chibi anime toy style, smooth rounded simple shapes, bright saturated flat colours, clean, no base, no text';

// Every model: id (file name), prompt (what to make), faces (triangle budget).
const cat = (id, coat) => ({ id: `cat-${id}`, faces: 6000, prompt: `A ${coat} cat sitting upright facing forward, front paws together, big head, big eyes, ${STYLE}` });
const kart = (id, what) => ({ id: `kart-${id}`, faces: 6000, prompt: `A tiny toy car body made from ${what}, with no wheels at all and a flat underside, empty open top with no driver, ${STYLE}` }); // no wheels: the game adds its own, which spin
const prop = (id, what) => ({ id: `prop-${id}`, faces: 3000, prompt: `${what}, single object, ${STYLE}` });
const big = (id, what) => ({ id: `prop-${id}`, faces: 5000, prompt: `${what}, single object, ${STYLE}` }); // furniture that stands huge in a room
export const MODELS = [
  cat('nardy', 'orange tabby with a white chest bib and white chin, amber eyes and an unimpressed half-lidded expression'),
  cat('oreo', 'black and white tuxedo'),
  cat('patches', 'calico with orange, black and white patches'),
  cat('smokey', 'fluffy solid grey'),
  cat('miso', 'cream siamese with dark brown face, ears and paws, blue eyes'),
  cat('biscuit', 'brown tabby with dark stripes'),
  cat('mochi', 'fluffy pure white, pink nose'),
  cat('void', 'solid black with big round yellow eyes'),
  kart('box', 'an open brown cardboard box'),
  kart('can', 'an open silver sardine tin with the lid peeled back'),
  kart('sink', 'a white porcelain bathroom sink with a chrome tap at the back'),
  kart('scratcher', 'a corrugated cardboard cat scratcher ramp'),
  kart('basket', 'a blue plastic laundry basket'),
  kart('litter', 'a grey plastic cat litter tray'),
  prop('mug', 'A big coffee mug'), prop('toaster', 'A retro toaster with toast popping out'),
  prop('yarnbasket', 'A wicker basket full of colourful yarn balls'),
  prop('coffeecup', 'A takeaway coffee cup with a cat face latte art lid'), prop('cupcake', 'A pink frosted cupcake with cat ears'),
  prop('carrier', 'A blue plastic pet carrier crate'), prop('pillbottle', 'A medicine pill bottle with a paw print label'),
  prop('rubberduck', 'A yellow rubber duck'), prop('soap', 'A bar of soap with bubbles on a soap dish'),
  prop('pillow', 'A plump pillow with a paw print pattern'), prop('slipper', 'A fluffy pink bunny slipper'),
  prop('flowerpot', 'A terracotta flower pot with a sunflower'), prop('wateringcan', 'A green watering can'),
  prop('sock', 'A striped sock'), prop('detergent', 'A laundry detergent bottle'),
  prop('oldtrunk', 'An old wooden treasure trunk'), prop('lamp', 'An antique table lamp'),
  prop('fishbowl', 'A round fishbowl with a goldfish'), prop('kibblebag', 'A bag of cat food kibble with a cat face on it'),
  prop('trashcan', 'A dented metal trash can with a lid'), prop('fishbone', 'A cartoon fish skeleton'),
  prop('hairbrush', 'A pink hairbrush'), prop('shampoo', 'A pet shampoo bottle with bubbles'),
  prop('treatbag', 'A yellow gift bag of cat treats with a paw print and a question mark feel'),
  // Room furniture (see scenery in TRACKS, src/config.js).
  big('fridge', 'A tall retro refrigerator with fridge magnets'), big('faucet', 'A chrome kitchen tap faucet with a curved spout'), big('kettle', 'A red electric kettle'),
  big('couch', 'A plump three-seat sofa couch with cushions'), big('tv', 'A flat screen television on a low wooden stand'), big('bookshelf', 'A tall wooden bookshelf full of colourful books'), big('armchair', 'A cosy armchair'),
  big('espresso', 'A chrome espresso coffee machine'), big('chair', 'A wooden cafe chair'),
  big('cabinet', 'A white medicine cabinet with a red cross and glass doors'), big('desk', 'A curved reception desk with a paw print sign'),
  big('toilet', 'A white toilet'), big('teddy', 'A sitting brown teddy bear'), big('nightstand', 'A wooden bedside nightstand with an alarm clock on top'), big('wardrobe', 'A tall wooden wardrobe closet'),
  big('tree', 'A round leafy garden tree with a thick trunk'), big('doghouse', 'A red wooden dog house kennel'), big('shed', 'A small wooden garden shed'),
  big('washer', 'A white front-loading washing machine full of soap suds'), big('ironingboard', 'An ironing board with an iron on it'),
  big('boxstack', 'A stack of old taped cardboard moving boxes'), big('rockinghorse', 'An old wooden rocking horse toy'),
  big('aquarium', 'A rectangular glass aquarium fish tank with fish and plants'), big('cattree', 'A carpeted cat tree tower with platforms'), big('birdcage', 'A golden bird cage with a parrot'),
  big('dumpster', 'A green metal dumpster with lid open'), big('streetlamp', 'An old iron street lamp post with glowing lantern'),
  big('salonchair', 'A pink salon barber chair'), big('vanity', 'A vanity mirror with round light bulbs on a table'), big('pettub', 'A small pet washing bathtub full of bubbles'),
  // Track hazards (see hazards in TRACKS, src/config.js).
  prop('vacuum', 'A round robot vacuum cleaner with a grumpy cartoon face'), prop('syringe', 'A big cartoon vet syringe with blue liquid'),
  prop('hamsterball', 'A hamster running inside a clear orange plastic hamster ball'), prop('rat', 'A scruffy grey alley rat running on all fours'),
  prop('cobweb', 'A thick white cobweb clump with a small cute spider on it'), prop('coffeespill', 'A paper coffee cup tipped over in a brown puddle of spilled coffee'),
  prop('sprinkler', 'A garden lawn sprinkler spraying water'), prop('hairdryer', 'A pink hair dryer standing upright'),
  prop('tumbledryer', 'A white front-loading tumble dryer machine with a round glass door'), prop('burner', 'A round black stove burner with a glowing red hot spiral coil, flat disc'),
  prop('yarn', 'A pink ball of yarn'), prop('hairball', 'A gross brown fuzzy hairball blob with cartoon eyes'), prop('cucumber', 'A green cucumber'),
];

const run = promisify(execFile);
const exists = (path) => access(path).then(() => true, () => false);
async function api(path, body) {
  const res = await fetch(API + path, {
    method: body ? 'POST' : 'GET',
    headers: { authorization: `Bearer ${KEY}`, 'content-type': 'application/json' },
    body: body && JSON.stringify(body),
  });
  const json = await res.json();
  if (json.code !== 0) throw new Error(`${path}: ${json.message}`);
  return json.data;
}

// Generates one model, downloads it, and writes the shrunk copy. Returns a one-line report.
async function make({ id, prompt, faces }) {
  const raw = `${RAW_DIR}/${id}.glb`, out = `${OUT_DIR}/${id}.glb`;
  if (!(await exists(raw))) {
    const { task_id } = await api('/generation/text-to-model', { model: MODEL, prompt, face_limit: faces, texture_quality: 'standard' });
    let task;
    for (let waited = 0; ; waited += 5) { // poll every 5 seconds, give up after 15 minutes
      task = await api(`/tasks/${task_id}`);
      if (task.status === 'success') break;
      if (['failed', 'cancelled', 'banned', 'expired', 'unknown'].includes(task.status) || waited > 900) throw new Error(`${id}: task ${task_id} ended as ${task.status}`);
      await new Promise((r) => setTimeout(r, 5000));
    }
    const url = task.output.pbr_model_url ?? task.output.model_url ?? task.output.pbr_model ?? task.output.model;
    if (!url) throw new Error(`${id}: no model in output, keys: ${Object.keys(task.output)}`);
    await writeFile(raw, Buffer.from(await (await fetch(url)).arrayBuffer()));
  }
  // Shrink: small WebP textures, merged meshes, compressed geometry.
  await run('npx', ['gltf-transform', 'optimize', raw, out, '--texture-size', String(TEXTURE_SIZE), '--texture-compress', 'webp', '--compress', 'meshopt', '--simplify', 'false']);
  return `${id} done`;
}

await mkdir(RAW_DIR, { recursive: true });
await mkdir(OUT_DIR, { recursive: true });
const wanted = process.argv.slice(2); // ids named on the command line; empty = all missing
const queue = [];
for (const m of MODELS) {
  if (wanted.length ? wanted.includes(m.id) : !(await exists(`${OUT_DIR}/${m.id}.glb`))) queue.push(m);
}
console.log(`making ${queue.length} models`);
await Promise.all(Array.from({ length: PARALLEL }, async () => {
  while (queue.length) {
    const m = queue.shift();
    console.log(await make(m).catch((e) => `${m.id} FAILED: ${e.message}`));
  }
}));
