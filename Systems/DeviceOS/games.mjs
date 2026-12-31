// Rules have no hardware references. Time and semantic input come from the host.
import { Blockfall } from './blockfall.mjs';
export const games = ['snake', 'star', 'blocks', 'blockfall'];
const keys = { Z: 'KeyZ', C: 'KeyC', Up: 'ArrowUp', Left: 'ArrowLeft', Right: 'ArrowRight', Down: 'ArrowDown', Fire: 'Space', Space: 'Space' };
function updateBoard(s, game) {
  s.board = game;
  s.shape = game.shape();
  s.landing = game.landing();
  s.score = game.score;
  s.level = game.level;
  s.phase = game.end ? 'over' : 'playing';
}
function board(s) {
  return s.board instanceof Blockfall ? s.board : Blockfall.restore(JSON.stringify(s.board));
}
export function create(kind, seed) {
  const s = { kind, seed: seed >>> 0, score: 0, round: 0, phase: 'ready', elapsed: 0 };
  if (kind === 'notes')
    s.text = '01   /   FIELD LOG\n\nSignal path\nSource  →  Queue  →  Receiver\n\n';
  if (games.includes(kind)) {
    reset(s);
    if (kind !== 'blockfall') s.phase = 'ready';
  }
  return s;
}
function random(s, n) {
  s.seed = (Math.imul(s.seed, 1664525) + 1013904223) >>> 0;
  return Math.floor((s.seed * n) / 4294967296);
}
function wave(s) {
  s.enemies = Array.from({ length: 12 }, (_, i) => [1 + (i % 6) * 2, 1 + Math.floor(i / 6) * 1.6]);
  s.dir = 1;
  s.drift = 0;
}
function flip(s, cell) {
  const x = cell % 5,
    y = Math.floor(cell / 5);
  for (let i = 0; i < 25; i++) if (i % 5 === x || Math.floor(i / 5) === y) s.grid[i] ^= 1;
}
function reset(s) {
  Object.assign(s, { score: 0, elapsed: 0, phase: 'playing', round: s.round + 1 });
  if (s.kind === 'blockfall') {
    const game = new Blockfall(s.seed);
    game.paused = false;
    updateBoard(s, game);
  }
  if (s.kind === 'snake')
    Object.assign(s, { body: [116, 115, 114, 113], food: 120, velocity: 1, next: 1 });
  if (s.kind === 'star') {
    Object.assign(s, { x: 6, lives: 3, bullets: [], wave: 1, fire: 0, shield: 0 });
    wave(s);
  }
  if (s.kind === 'blocks') {
    s.grid = Array(25).fill(0);
    s.moves = 12;
    s.cursor = 12;
    for (let j = 0; j < 5; j++) flip(s, random(s, 25));
  }
}
export function input(s, key) {
  if (s.kind === 'notes') {
    if (key === 'Backspace') s.text = Array.from(s.text).slice(0, -1).join('');
    else if (key === 'Enter') s.text += '\n';
    else if (typeof key === 'string' && [...key].length === 1) s.text += key;
    s.text = s.text.slice(0, 480);
    return;
  }
  if (!games.includes(s.kind)) return;
  if (key === 'Restart' || (s.phase !== 'playing' && key === 'Fire')) {
    reset(s);
    return;
  }
  if (s.phase !== 'playing') return;
  if (s.kind === 'blockfall') {
    const game = board(s);
    if (Object.hasOwn(keys, key)) game.input(keys[key]);
    updateBoard(s, game);
    return;
  }
  const dir = { Left: -1, Right: 1, Up: -14, Down: 14 }[key];
  if (s.kind === 'snake' && dir && dir !== -s.velocity) s.next = dir;
  if (s.kind === 'star') {
    if (Math.abs(dir) === 1) s.x = Math.max(0, Math.min(12, s.x + dir));
    if (key === 'Fire' && s.fire <= 0) {
      s.bullets.push([s.x, 14]);
      s.fire = 140000;
    }
  }
  if (s.kind === 'blocks') {
    if (dir) s.cursor = (s.cursor + (Math.abs(dir) === 1 ? dir : Math.sign(dir) * 5) + 25) % 25;
    if (Number.isInteger(key) && key >= 0 && key < 25) {
      s.cursor = key;
      key = 'Fire';
    }
    if (key === 'Fire') {
      flip(s, s.cursor);
      s.moves--;
      const left = s.grid.reduce((a, b) => a + b, 0);
      s.score = (25 - left) * 10;
      if (!left) {
        s.phase = 'solved';
        s.score += 100 * s.moves;
      } else if (!s.moves) s.phase = 'over';
    }
  }
}
function snake(s) {
  const head = s.body[0],
    n = head + s.next;
  s.velocity = s.next;
  if (
    n < 0 ||
    n >= 224 ||
    (Math.abs(s.velocity) === 1 && Math.floor(n / 14) !== Math.floor(head / 14)) ||
    s.body.slice(0, -1).includes(n)
  ) {
    s.phase = 'over';
    return;
  }
  s.body.unshift(n);
  if (n !== s.food) {
    s.body.pop();
    return;
  }
  s.score += 25;
  if (s.body.length === 224) {
    s.phase = 'solved';
    return;
  }
  do {
    s.food = random(s, 224);
  } while (s.body.includes(s.food));
}
function star(s) {
  s.fire -= 50000;
  const dx = s.dir * Math.min(0.23, 0.065 + s.wave * 0.012);
  s.drift += dx;
  const drop = Math.abs(s.drift) > 0.94;
  if (drop) s.dir *= -1;
  for (const e of s.enemies) {
    e[0] += dx;
    if (drop) e[1] += 0.8;
  }
  for (const b of s.bullets) {
    b[1] -= 0.85;
    const i = s.enemies.findIndex(
      (e) => Math.abs(e[0] - b[0]) < 0.66 && Math.abs(e[1] - b[1]) < 0.8,
    );
    if (i >= 0) {
      s.enemies.splice(i, 1);
      s.score += 20;
      b[1] = -2;
    }
  }
  s.bullets = s.bullets.filter((b) => b[1] >= 0);
  if (!s.enemies.length) {
    s.score += 120;
    s.wave++;
    wave(s);
  }
  if (s.enemies.some((e) => e[1] > 13)) {
    if (s.shield) s.shield = 0;
    else s.lives--;
    if (!s.lives) s.phase = 'over';
    else wave(s);
  }
}
export function tick(s, dt) {
  if (s.kind === 'blockfall' && s.phase === 'playing') {
    const game = board(s);
    s.elapsed += dt * 60;
    while (s.elapsed >= 1000000 && !game.end) {
      s.elapsed -= 1000000;
      game.tick();
    }
    updateBoard(s, game);
    return;
  }
  if (!['snake', 'star'].includes(s.kind) || s.phase !== 'playing') return;
  s.elapsed += dt;
  while (s.phase === 'playing') {
    const step = s.kind === 'snake' ? Math.max(85000, 145000 - (4000 * s.score) / 25) : 50000;
    if (s.elapsed < step) break;
    s.elapsed -= step;
    if (s.kind === 'snake') snake(s);
    else star(s);
  }
}
