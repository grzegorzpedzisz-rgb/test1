// ===== Model kostki NxN =====
const FACE_COL = { U: 'Y', D: 'W', F: 'G', B: 'B', R: 'O', L: 'R' };
const FACE_N = { U: [0,1,0], D: [0,-1,0], F: [0,0,1], B: [0,0,-1], R: [1,0,0], L: [-1,0,0] };
// oś, strona (+1/-1), znak obrotu zgodnego z zegarem (prawoskrętnie wokół osi)
const FACE_AX = { R: [0, 1, -1], L: [0, -1, 1], U: [1, 1, -1], D: [1, -1, 1], F: [2, 1, -1], B: [2, -1, 1] };

function rot90(v, axis, s) {
  const x = v[0], y = v[1], z = v[2];
  if (axis === 0) return s > 0 ? [x, -z, y] : [x, z, -y];
  if (axis === 1) return s > 0 ? [z, y, -x] : [-z, y, x];
  return s > 0 ? [-y, x, z] : [y, -x, z];
}
const eq = (a, b) => a[0] === b[0] && a[1] === b[1] && a[2] === b[2];
const vadd = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross3 = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];

const MOVE_RE = /^(\d*)([URFDLBurfdlbMESxyz])(w?)(2'|2|'|)$/;
function moveSpec(N, tok) {
  const m = MOVE_RE.exec(tok);
  if (!m) return null;
  const num = m[1], f = m[2], w = m[3], suf = m[4];
  const t = suf === "'" ? -1 : (suf === '' ? 1 : 2);
  const h = (N - 1) / 2;
  if ('xyz'.includes(f)) { if (num || w) return null; return { axis: 'xyz'.indexOf(f), layers: null, s: -1, t }; }
  if ('MES'.includes(f)) {
    if (num || w || N < 3) return null;
    const d = { M: [0, 1], E: [1, 1], S: [2, -1] }[f];
    const inner = []; for (let v = -h + 1; v <= h - 1; v++) inner.push(v);
    return { axis: d[0], layers: inner, s: d[1], t };
  }
  const lower = f !== f.toUpperCase();
  const F = f.toUpperCase();
  const [axis, side, s] = FACE_AX[F];
  const layers = [];
  if (w || lower) {
    const k = num ? +num : 2;
    if (k < 1 || k > N) return null;
    for (let j = 0; j < k; j++) layers.push(side * (h - j));
  } else if (num) {
    const k = +num; if (k < 1 || k > N) return null;
    layers.push(side * (h - (k - 1)));
  } else layers.push(side * h);
  return { axis, layers, s, t };
}
function parseSeq(s) { return (Array.isArray(s) ? s : String(s).trim().split(/\s+/)).filter(Boolean); }
function baseOf(m) { return m.replace(/(2'|2|')$/, ''); }
function invMove(m) {
  if (m.endsWith("2'")) return m.slice(0, -1);
  if (m.endsWith('2')) return m;
  if (m.endsWith("'")) return m.slice(0, -1);
  return m + "'";
}
function invSeq(seq) { return parseSeq(seq).slice().reverse().map(invMove); }
function turnsOf(m) { if (m.endsWith('2') || m.endsWith("2'")) return 2; return m.endsWith("'") ? 3 : 1; }
function simplify(moves) {
  const out = [];
  for (const m of parseSeq(moves)) {
    if (out.length && baseOf(out[out.length - 1]) === baseOf(m)) {
      const prev = out.pop();
      const sum = (turnsOf(prev) + turnsOf(m)) % 4;
      if (sum) out.push(baseOf(m) + ['', '', '2', "'"][sum]);
      continue;
    }
    out.push(m);
  }
  return out;
}

class Cube {
  constructor(N = 3) {
    this.N = N; this.c = [];
    const h = (N - 1) / 2;
    for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) for (let k = 0; k < N; k++) {
      const p = [i - h, j - h, k - h];
      if (Math.abs(p[0]) !== h && Math.abs(p[1]) !== h && Math.abs(p[2]) !== h) continue;
      const st = [];
      for (const f in FACE_N) if (dot(FACE_N[f], p) === h) st.push({ n: FACE_N[f].slice(), col: FACE_COL[f] });
      this.c.push({ id: this.c.length, p, home: p.slice(), st, m: [[1, 0, 0], [0, 1, 0], [0, 0, 1]] });
    }
  }
  clone() {
    const k = Object.create(Cube.prototype); k.N = this.N;
    k.c = this.c.map(q => ({ id: q.id, p: q.p.slice(), home: q.home, st: q.st.map(s => ({ n: s.n.slice(), col: s.col })), m: q.m.map(v => v.slice()) }));
    return k;
  }
  valid(m) { return !!moveSpec(this.N, m); }
  move(m) {
    const sp = moveSpec(this.N, m);
    if (!sp) throw new Error('Zły ruch: ' + m);
    const times = sp.t === 2 ? 2 : 1, s = sp.t === -1 ? -sp.s : sp.s;
    for (const q of this.c) {
      if (sp.layers && !sp.layers.includes(q.p[sp.axis])) continue;
      for (let i = 0; i < times; i++) {
        q.p = rot90(q.p, sp.axis, s);
        for (const st of q.st) st.n = rot90(st.n, sp.axis, s);
        q.m = q.m.map(v => rot90(v, sp.axis, s));
      }
    }
  }
  seq(s) { for (const m of parseSeq(s)) this.move(m); return this; }
  at(p) { return this.c.find(q => eq(q.p, p)); }
  colorAt(q, n) { const s = q.st.find(s => eq(s.n, n)); return s ? s.col : null; }
  center(n) { return this.at(n).st[0].col; }           // tylko 3x3
  centerDir(col) { for (const k in FACE_N) if (this.center(FACE_N[k]) === col) return FACE_N[k]; }
  find(cols) { return this.c.find(q => q.st.length === cols.length && cols.every(c => q.st.some(s => s.col === c))); }
  pieceOk(q) { return q.st.every(s => this.center(s.n) === s.col); }
  solved() { return this.c.every(q => this.pieceOk(q)); }
  // ułożona niezależnie od orientacji całej kostki (dowolny rozmiar)
  solvedAnyN() {
    const h = (this.N - 1) / 2;
    for (const f in FACE_N) {
      const n = FACE_N[f]; let col = null;
      for (const q of this.c) {
        if (dot(q.p, n) !== h) continue;
        const c = this.colorAt(q, n);
        if (col === null) col = c; else if (c !== col) return false;
      }
    }
    return true;
  }
  // klucz stanu niezależny od orientacji całej kostki (3x3, względem środków)
  key() {
    const u = this.centerDir('Y'), f = this.centerDir('G'), r = cross3(u, f);
    const tr = v => [dot(v, r), dot(v, u), dot(v, f)].join('');
    return this.c.filter(q => q.st.length > 1).map(q => q.st.map(s => s.col + tr(s.n)).sort().join('')).sort().join('|');
  }
}

const Y_NAMES = ['', 'y', 'y2', "y'"];
const U_NAMES = ['', 'U', 'U2', "U'"];
function rotK(v, k) { for (let i = 0; i < k; i++) v = rot90(v, 1, -1); return v; }

// ===== Pomieszania (styl WCA – losowe ruchy) =====
function randomScramble(N = 3, len) {
  const faces = N === 2 ? ['R', 'U', 'F'] : ['U', 'D', 'F', 'B', 'R', 'L'];
  len = len || { 2: 10, 3: 21, 4: 40, 5: 60 }[N] || 25;
  const out = [];
  let lastAx = -1, axFaces = new Set();
  while (out.length < len) {
    const f = faces[Math.floor(Math.random() * faces.length)];
    let mv = f;
    if (N >= 4 && Math.random() < 0.4) mv = f + 'w';
    if (N === 4 && mv.startsWith('3')) mv = mv.slice(1);
    const ax = FACE_AX[f][0];
    const tag = mv;
    if (ax === lastAx && axFaces.has(tag)) continue;
    if (ax !== lastAx) { axFaces = new Set(); lastAx = ax; }
    axFaces.add(tag);
    out.push(mv + ['', "'", '2'][Math.floor(Math.random() * 3)]);
  }
  return out;
}

const COL_PL = { W: 'biały', Y: 'żółty', G: 'zielony', B: 'niebieski', R: 'czerwony', O: 'pomarańczowy' };
const COL_PL2 = { W: 'biało', Y: 'żółto', G: 'zielono', B: 'niebiesko', R: 'czerwono', O: 'pomarańczowo' };
const COL_PL_ADJ = { W: 'biała', Y: 'żółta', G: 'zielona', B: 'niebieska', R: 'czerwona', O: 'pomarańczowa' };
const COL_INS = { W: 'białym', Y: 'żółtym', G: 'zielonym', B: 'niebieskim', R: 'czerwonym', O: 'pomarańczowym' };
// ===== Solver LBL (3x3) =====
const ALL18 = []; for (const f of 'UDFBRL') for (const t of ['', "'", '2']) ALL18.push(f + t);
const SPEC3 = {}; for (const m of ALL18) SPEC3[m] = moveSpec(3, m);
function applyToPiece(pc, m) {
  const sp = SPEC3[m] || moveSpec(3, m);
  if (sp.layers && !sp.layers.includes(pc[0][sp.axis])) return pc;
  const times = sp.t === 2 ? 2 : 1, s = sp.t === -1 ? -sp.s : sp.s;
  let p = pc[0], n = pc[1];
  for (let i = 0; i < times; i++) { p = rot90(p, sp.axis, s); n = rot90(n, sp.axis, s); }
  return [p, n];
}
const keyOf = pcs => pcs.map(pc => pc[0].join(',') + '|' + pc[1].join(',')).join(';');
function bfsPieces(start, goal) {
  const gk = keyOf(goal), sk = keyOf(start);
  if (gk === sk) return [];
  const prev = new Map([[sk, null]]);
  let frontier = [start];
  while (frontier.length) {
    const next = [];
    for (const st of frontier) {
      const k0 = keyOf(st);
      for (const m of ALL18) {
        const ns = st.map(pc => applyToPiece(pc, m));
        const k = keyOf(ns);
        if (prev.has(k)) continue;
        prev.set(k, [k0, m]);
        if (k === gk) {
          const path = []; let cur = k;
          while (prev.get(cur)) { const [pk, mv] = prev.get(cur); path.push(mv); cur = pk; }
          return path.reverse();
        }
        next.push(ns);
      }
    }
    frontier = next;
  }
  return null;
}

const ALG = {
  sexy: "R U R' U'",
  midR: "U R U' R' U' F' U F",
  midL: "U' L' U L U F U' F'",
  cross: "F R U R' U' F'",
  sune: "R U R' U R U2 R'",
  corn: "U R U' L' U R' U' L",
  twist: "R' D' R D"
};

function solveLBL(cube0, to) {
  const cube = cube0.clone();
  const segs = [];
  function add(stage, label, moves, alg) {
    moves = simplify(Array.isArray(moves) ? moves : parseSeq(moves));
    if (!moves.length) return;
    cube.seq(moves);
    segs.push({ stage, label, moves, alg: alg || null });
  }
  const D = [0, -1, 0], U = [0, 1, 0];
  const sides = () => ['F', 'R', 'B', 'L'].map(k => cube.center(FACE_N[k]));

  // ===== 1. Biały krzyż =====
  {
    const solved = [];
    // kolejność: najpierw te, które wymagają najmniej ruchów (proste heurystycznie: kolejno)
    let remaining = sides();
    while (remaining.length) {
      let best = null;
      for (const col of remaining) {
        const tracked = [...solved, col];
        const start = tracked.map(c => { const q = cube.find(['W', c]); return [q.p, q.st.find(s => s.col === 'W').n]; });
        const goal = tracked.map(c => [vadd(D, cube.centerDir(c)), D]);
        const path = bfsPieces(start, goal);
        if (!best || path.length < best.path.length) best = { col, path };
      }
      add(1, `Krawędź ${COL_PL2[best.col]}-biała na miejsce`, best.path);
      solved.push(best.col);
      remaining = remaining.filter(c => c !== best.col);
    }
  }

  // ===== 2. Białe narożniki =====
  for (let iter = 0; iter < 4; iter++) {
    // wybierz narożnik: preferuj te w górnej warstwie
    const cands = [];
    const sc = sides();
    for (let i = 0; i < 4; i++) {
      const a = sc[i], b = sc[(i + 1) % 4];
      const q = cube.find(['W', a, b]);
      if (cube.pieceOk(q)) continue;
      cands.push({ a, b, q });
    }
    if (!cands.length) break;
    cands.sort((x, y) => (y.q.p[1] - x.q.p[1]));
    const { a, b } = cands[0];
    const name = `narożnik biało-${COL_PL2[a]}-${COL_PL[b]}`;
    let q = cube.find(['W', a, b]);
    if (q.p[1] === -1) {
      // wyjmij z dolnej warstwy
      let k = 0; while (!eq(rotK(q.p, k), [1, -1, 1])) k++;
      add(2, `Obróć kostkę: ${name} jest w złym miejscu na dole`, Y_NAMES[k]);
      add(2, `Wyjmij ${name} do góry`, ALG.sexy, 'R U R\' U\'');
    }
    const target = add3(cube.centerDir(a), cube.centerDir(b), D);
    let k = 0; while (!eq(rotK(target, k), [1, -1, 1])) k++;
    add(2, `Obróć kostkę: miejsce na ${name} z przodu po prawej`, Y_NAMES[k]);
    q = cube.find(['W', a, b]);
    let u = 0; let p = q.p; while (!eq(p, [1, 1, 1])) { p = rot90(p, 1, -1); u++; }
    add(2, `Ustaw ${name} nad jego miejscem (prawy-przedni róg)`, U_NAMES[u]);
    let reps = 0; const t = cube.clone();
    while (!t.pieceOk(t.find(['W', a, b]))) { t.seq(ALG.sexy); reps++; if (reps > 6) throw 'corner'; }
    const mv = []; for (let i = 0; i < reps; i++) mv.push(...parseSeq(ALG.sexy));
    segs.push({ stage: 2, label: `Wstaw ${name}: R U R' U' ×${reps}`, moves: mv, alg: "R U R' U'", reps });
    cube.seq(mv);
  }

  // ===== 3. Druga warstwa =====
  for (let iter = 0; iter < 12; iter++) {
    const sc = sides();
    const cands = [];
    for (let i = 0; i < 4; i++) {
      const a = sc[i], b = sc[(i + 1) % 4];
      const q = cube.find([a, b]);
      if (!cube.pieceOk(q)) cands.push({ a, b, q });
    }
    if (!cands.length) break;
    let pick = cands.find(c => c.q.p[1] === 1);
    if (!pick) {
      // wszystkie w środkowej warstwie, ale źle — wyjmij jedną
      const c = cands[0];
      let k = 0; while (!eq(rotK(c.q.p, k), [1, 0, 1])) k++;
      const nm = `krawędź ${COL_PL2[c.a]}-${COL_PL_ADJ[c.b]}`;
      add(3, `Obróć kostkę: ${nm} jest źle włożona (z przodu po prawej)`, Y_NAMES[k]);
      add(3, `Wyjmij ${nm} do góry algorytmem „w prawo”`, ALG.midR, ALG.midR);
      continue;
    }
    const q = pick.q;
    const T = cube.colorAt(q, U);
    const S = q.st.find(s => s.col !== T).col;
    const nm = `krawędź ${COL_PL2[S]}-${COL_PL_ADJ[T]}`;
    let k = 0; while (!eq(rotK(cube.centerDir(S), k), [0, 0, 1])) k++;
    add(3, `Obróć kostkę: ${COL_PL_ADJ[S]} ściana z przodu`, Y_NAMES[k]);
    let p = cube.find([S, T]).p, u = 0;
    while (!eq(p, [0, 1, 1])) { p = rot90(p, 1, -1); u++; }
    add(3, `Ustaw ${nm} nad ${COL_INS[S]} środkiem (tworzy „odwrócone T”)`, U_NAMES[u]);
    if (T === cube.center([1, 0, 0])) add(3, `Wstaw ${nm} w prawo`, ALG.midR, ALG.midR);
    else add(3, `Wstaw ${nm} w lewo`, ALG.midL, ALG.midL);
  }

  if (to && to <= 3) return segs;
  // ===== Ostatnia warstwa: wyszukiwanie po makrach =====
  function search(stage, goal, macros, maxDepth, finalU, labels) {
    for (let d = 0; d <= maxDepth; d++) {
      const res = dfs(cube.clone(), d, []);
      if (res) {
        for (const step of res) add(stage, step.label, step.moves, step.alg);
        return true;
      }
    }
    throw 'search fail stage ' + stage;
    function dfs(c, d, acc) {
      if (d === 0) {
        for (let u = 0; u < (finalU ? 4 : 1); u++) {
          const t = c.clone(); if (u) t.move(U_NAMES[u]);
          if (goal(t)) return u ? [...acc, { label: labels.final, moves: U_NAMES[u] }] : acc;
        }
        return null;
      }
      for (const mac of macros) {
        const t = c.clone(); t.seq(mac.pre); t.seq(mac.alg);
        const r = dfs(t, d - 1, [...acc, { label: mac.preLabel, moves: mac.pre }, { label: mac.algLabel, moves: mac.alg, alg: mac.alg }]);
        if (r) return r;
      }
      return null;
    }
  }
  const f2lOk = c => c.c.every(q => q.p[1] === 1 || c.pieceOk(q));
  const uEdges = c => [[0, 1, 1], [1, 1, 0], [0, 1, -1], [-1, 1, 0]].map(p => c.at(p));
  const uCorners = c => [[1, 1, 1], [1, 1, -1], [-1, 1, -1], [-1, 1, 1]].map(p => c.at(p));
  const yCross = c => f2lOk(c) && uEdges(c).every(q => c.colorAt(q, U) === 'Y');
  const yEdges = c => yCross(c) && uEdges(c).every(q => c.pieceOk(q));
  const cornPos = c => yEdges(c) && uCorners(c).every(q => q.st.every(s => {
    const cols = q.st.map(s => s.col).sort().join('');
    const want = [c.center(U), c.center([q.p[0], 0, 0]), c.center([0, 0, q.p[2]])].sort().join('');
    return cols === want;
  }));

  // 4. Żółty krzyż
  search(4, yCross, [0, 1, 2, 3].map(u => ({ pre: U_NAMES[u], alg: ALG.cross, preLabel: 'Ustaw wzór (kreska poziomo / „L” z tyłu po lewej)', algLabel: 'Algorytm żółtego krzyża' })), 3, false, {});
  if (to && to <= 4) return segs;
  // 5. Krawędzie żółte
  search(5, yEdges, [0, 1, 2, 3].map(u => ({ pre: U_NAMES[u], alg: ALG.sune, preLabel: 'Obróć górę, by dopasować krawędzie', algLabel: 'Zamiana krawędzi (Sune)' })), 3, true, { final: 'Obróć górę – krawędzie pasują do środków' });
  // 6. Pozycja narożników
  search(6, cornPos, [0, 1, 2, 3].map(k => ({ pre: Y_NAMES[k], alg: ALG.corn, preLabel: 'Obróć kostkę: dobrze stojący róg z przodu po prawej', algLabel: 'Cykl trzech narożników' })), 3, false, {});
  // 7. Orientacja narożników
  {
    let uCount = 0;
    for (let i = 0; i < 4; i++) {
      // znajdź narożnik do obrócenia
      let u = 0, found = false;
      for (; u < 4; u++) {
        const t = cube.clone(); if (u) t.move(U_NAMES[u]);
        const q = t.at([1, 1, 1]);
        if (t.colorAt(q, U) !== 'Y') { found = true; break; }
      }
      if (!found) break;
      add(7, 'Obróć górę: nieobrócony narożnik do prawego-przedniego rogu', U_NAMES[u]);
      uCount += u;
      let reps = 0;
      while (cube.colorAt(cube.at([1, 1, 1]), U) !== 'Y') { cube.seq(ALG.twist); reps++; }
      // cofnij (już nałożone) i zapisz segment
      const mv = []; for (let r = 0; r < reps; r++) mv.push(...parseSeq(ALG.twist));
      segs.push({ stage: 7, label: `Obracaj róg: R' D' R D ×${reps} (aż żółty będzie na górze)`, moves: mv, alg: ALG.twist, reps });
    }
    // końcowe wyrównanie górnej warstwy
    for (let u = 0; u < 4; u++) {
      const t = cube.clone(); if (u) t.move(U_NAMES[u]);
      if (t.solved()) { add(7, 'Ostatni ruch górą – kostka ułożona!', U_NAMES[u]); break; }
    }
  }
  if (!cube.solved()) throw 'not solved';
  return segs;
}
function add3(a, b, c) { return vadd(vadd(a, b), c); }
// ===== Algorytmy OLL (57) i PLL (21) =====
const OLL_ALGS = {
  1: "R U2 R2 F R F' U2 R' F R F'",
  2: "F R U R' U' F' f R U R' U' f'",
  3: "f R U R' U' f' U' F R U R' U' F'",
  4: "f R U R' U' f' U F R U R' U' F'",
  5: "r' U2 R U R' U r",
  6: "r U2 R' U' R U' r'",
  7: "r U R' U R U2 r'",
  8: "l' U' L U' L' U2 l",
  9: "R U R' U' R' F R2 U R' U' F'",
  10: "R U R' U R' F R F' R U2 R'",
  11: "r U R' U R' F R F' R U2 r'",
  12: "M' R' U' R U' R' U2 R U' R r'",
  13: "F U R U' R2 F' R U R U' R'",
  14: "R' F R U R' F' R F U' F'",
  15: "r' U' r R' U' R U r' U r",
  16: "r U r' R U R' U' r U' r'",
  17: "F R' F' R2 r' U R U' R' U' M'",
  18: "r U R' U R U2 r2 U' R U' R' U2 r",
  19: "r' R U R U R' U' M' R' F R F'",
  20: "r U R' U' M2 U R U' R' U' M'",
  21: "R U2 R' U' R U R' U' R U' R'",
  22: "R U2 R2 U' R2 U' R2 U2 R",
  23: "R2 D' R U2 R' D R U2 R",
  24: "r U R' U' r' F R F'",
  25: "F' r U R' U' r' F R",
  26: "R U2 R' U' R U' R'",
  27: "R U R' U R U2 R'",
  28: "r U R' U' r' R U R U' R'",
  29: "R U R' U' R U' R' F' U' F R U R'",
  30: "F R' F R2 U' R' U' R U R' F2",
  31: "R' U' F U R U' R' F' R",
  32: "L U F' U' L' U L F L'",
  33: "R U R' U' R' F R F'",
  34: "R U R2 U' R' F R U R U' F'",
  35: "R U2 R2 F R F' R U2 R'",
  36: "L' U' L U' L' U L U L F' L' F",
  37: "F R' F' R U R U' R'",
  38: "R U R' U R U' R' U' R' F R F'",
  39: "L F' L' U' L U F U' L'",
  40: "R' F R U R' U' F' U R",
  41: "R U R' U R U2 R' F R U R' U' F'",
  42: "R' U' R U' R' U2 R F R U R' U' F'",
  43: "F' U' L' U L F",
  44: "F U R U' R' F'",
  45: "F R U R' U' F'",
  46: "R' U' R' F R F' U R",
  47: "R' U' R' F R F' R' F R F' U R",
  48: "F R U R' U' R U R' U' F'",
  49: "r U' r2 U r2 U r2 U' r",
  50: "r' U r2 U' r2 U' r2 U r'",
  51: "F U R U' R' U R U' R' F'",
  52: "R U R' U R U' B U' B' R'",
  53: "l' U2 L U L' U' L U L' U l",
  54: "r U2 R' U' R U R' U' R U' r'",
  55: "R' F R U R U' R2 F' R2 U' R' U R U R'",
  56: "r' U' r U' R' U R U' R' U R r' U r",
  57: "R U R' U' M' U R U' r'"
};
const PLL_ALGS = {
  'Ua': "R U' R U R U R U' R' U' R2",
  'Ub': "R2 U R U R' U' R' U' R' U R'",
  'H': "M2 U M2 U2 M2 U M2",
  'Z': "M' U M2 U M2 U M' U2 M2",
  'Aa': "x R' U R' D2 R U' R' D2 R2 x'",
  'Ab': "x R2 D2 R U R' D2 R U' R x'",
  'E': "x' R U' R' D R U R' D' R U R' D R U' R' D' x",
  'T': "R U R' U' R' F R2 U' R' U' R U R' F'",
  'F': "R' U' F' R U R' U' R' F R2 U' R' U' R U R' U R",
  'Ja': "R' U L' U2 R U' R' U2 R L",
  'Jb': "R U R' F' R U R' U' R' F R2 U' R'",
  'Ra': "R U' R' U' R U R D R' U' R D' R' U2 R'",
  'Rb': "R2 F R U R U' R' F' R U2 R' U2 R",
  'V': "R' U R' U' y R' F' R2 U' R' U R' F R F",
  'Y': "F R U' R' U' R U R' F' R U R' U' R' F R F'",
  'Na': "R U R' U R U R' F' R U R' U' R' F R2 U' R' U2 R U' R'",
  'Nb': "R' U R U' R' F' U' F R U R' F R' F' R U' R",
  'Ga': "R2 U R' U R' U' R U' R2 U' D R' U R D'",
  'Gb': "R' U' R U D' R2 U R' U R U' R U' R2 D",
  'Gc': "R2 U' R U' R U R' U R2 U D' R U' R' D",
  'Gd': "R U R' U' D R2 U' R U' R' U R' U R2 D'"
};
// ===== Rozpoznawanie ostatniej warstwy (względem środków) =====
function frameOf(c) { const u = c.centerDir('Y'), f = c.centerDir('G'); return { u, f, r: cross3(u, f) }; }
function toWorld(F, v) { return [F.r[0]*v[0]+F.u[0]*v[1]+F.f[0]*v[2], F.r[1]*v[0]+F.u[1]*v[1]+F.f[1]*v[2], F.r[2]*v[0]+F.u[2]*v[1]+F.f[2]*v[2]]; }
function toLocal(F, v) { return [dot(v, F.r), dot(v, F.u), dot(v, F.f)]; }
const LL_E = [[0,1,1],[1,1,0],[0,1,-1],[-1,1,0]];
const LL_C = [[1,1,1],[1,1,-1],[-1,1,-1],[-1,1,1]];
function f2lOk(c) { const F = frameOf(c); return c.c.every(q => dot(q.p, F.u) === 1 || c.pieceOk(q)); }
function ollPattern(c) {
  const F = frameOf(c);
  const e = LL_E.map(l => { const q = c.at(toWorld(F, l)); return eq(q.st.find(s => s.col === 'Y').n, F.u) ? 0 : 1; });
  const k = LL_C.map(l => { const p = toWorld(F, l); const q = c.at(p); const n = q.st.find(s => s.col === 'Y').n;
    if (eq(n, F.u)) return 0; return dot(cross3(n, F.u), p) > 0 ? 1 : 2; });
  return [e, k];
}
function ollCanon(c) {
  const [e, k] = ollPattern(c); let best = null;
  for (let r = 0; r < 4; r++) { const s = e.map((_, i) => e[(i + r) % 4]).join('') + k.map((_, i) => k[(i + r) % 4]).join(''); if (best === null || s < best) best = s; }
  return best;
}
function ollDone(c) { return f2lOk(c) && ollPattern(c).every(a => a.every(x => x === 0)); }
function pllPerm(c) { // dla każdej pozycji: indeks pozycji domowej elementu
  const F = frameOf(c);
  const home = q => { const loc = toLocal(F, q.st.map(s => FACE_N[Object.keys(FACE_COL).find(k => FACE_COL[k] === s.col)]).reduce(vadd, [0,0,0])); return loc; };
  const e = LL_E.map(l => { const h = home(c.at(toWorld(F, l))); return LL_E.findIndex(x => eq(x, h)); });
  const k = LL_C.map(l => { const h = home(c.at(toWorld(F, l))); return LL_C.findIndex(x => eq(x, h)); });
  return [e, k];
}
function pllCanon(c) {
  let best = null;
  for (let a = 0; a < 4; a++) {
    const t = c.clone(); if (a) t.move(U_NAMES[a]);
    const [e, k] = pllPerm(t);
    for (let r = 0; r < 4; r++) {
      const s = e.map((_, i) => (e[(i + r) % 4] - r + 4) % 4).join('') + k.map((_, i) => (k[(i + r) % 4] - r + 4) % 4).join('');
      if (best === null || s < best) best = s;
    }
  }
  return best;
}
const F2L_TABLE = {"1,1,1/1,0,0|0,1,1/0,1,0":"R' U2 R2 U R2 U R","1,1,1/1,0,0|0,1,1/0,0,1":"F R' F' R","1,1,1/1,0,0|1,1,0/1,0,0":"R U' R' U2 F' U' F","1,1,1/1,0,0|1,1,0/0,1,0":"U' R U' R' U R U R'","1,1,1/1,0,0|0,1,-1/0,1,0":"R U R'","1,1,1/1,0,0|0,1,-1/0,0,-1":"R2 U2 F R2 F' U2 R2","1,1,1/1,0,0|-1,1,0/-1,0,0":"R' U' R F R' F' U R","1,1,1/1,0,0|-1,1,0/0,1,0":"U' R U R' U R U R'","1,1,1/1,0,0|1,0,1/1,0,0":"U F' U' F U' R U R'","1,1,1/1,0,0|1,0,1/0,0,1":"U R U R' U2 R U R'","1,1,1/0,1,0|0,1,1/0,1,0":"U2 R2 U2 R' U' R U' R2","1,1,1/0,1,0|0,1,1/0,0,1":"F' U2 F U F' U' F","1,1,1/0,1,0|1,1,0/1,0,0":"U2 F2 U2 F U F' U F2","1,1,1/0,1,0|1,1,0/0,1,0":"R U2 R' U' R U R'","1,1,1/0,1,0|0,1,-1/0,1,0":"U R U2 R2 F R F'","1,1,1/0,1,0|0,1,-1/0,0,-1":"U2 R U R' F' U' F","1,1,1/0,1,0|-1,1,0/-1,0,0":"U' F' U2 F2 R' F' R","1,1,1/0,1,0|-1,1,0/0,1,0":"R U' R' U2 R U R'","1,1,1/0,1,0|1,0,1/1,0,0":"F' U F R U2 R'","1,1,1/0,1,0|1,0,1/0,0,1":"R2 U R2 U R2 U2 R2","1,1,1/0,0,1|0,1,1/0,1,0":"F' U F U2 R U R'","1,1,1/0,0,1|0,1,1/0,0,1":"R U R2 F R F2 U' F","1,1,1/0,0,1|1,1,0/1,0,0":"F U2 F2 U' F2 U' F'","1,1,1/0,0,1|1,1,0/0,1,0":"U R U' R'","1,1,1/0,0,1|0,1,-1/0,1,0":"U' R U R' U2 R U' R'","1,1,1/0,0,1|0,1,-1/0,0,-1":"U' R U' R' U F' U' F","1,1,1/0,0,1|-1,1,0/-1,0,0":"F' U' F","1,1,1/0,0,1|-1,1,0/0,1,0":"F2 U2 R' F2 R U2 F2","1,1,1/0,0,1|1,0,1/1,0,0":"U' R U R' U F' U' F","1,1,1/0,0,1|1,0,1/0,0,1":"U' R U' R' U2 R U' R'","1,1,-1/1,0,0|0,1,1/0,1,0":"R U2 R' U2 R U' R'","1,1,-1/1,0,0|0,1,1/0,0,1":"U F' U' F","1,1,-1/1,0,0|1,1,0/1,0,0":"U' F2 U' F U' F' U2 F2","1,1,-1/1,0,0|1,1,0/0,1,0":"U F' U F U2 R U R'","1,1,-1/1,0,0|0,1,-1/0,1,0":"U2 R U' R'","1,1,-1/1,0,0|0,1,-1/0,0,-1":"R U2 R' U F' U' F","1,1,-1/1,0,0|-1,1,0/-1,0,0":"R U' R' U F' U' F","1,1,-1/1,0,0|-1,1,0/0,1,0":"R U R' U2 R U' R'","1,1,-1/1,0,0|1,0,1/1,0,0":"R U R' U F' U' F","1,1,-1/1,0,0|1,0,1/0,0,1":"R U' R' U2 R U' R'","1,1,-1/0,1,0|0,1,1/0,1,0":"U' F' U' F R U R'","1,1,-1/0,1,0|0,1,1/0,0,1":"F' U2 F2 R' F' R","1,1,-1/0,1,0|1,1,0/1,0,0":"U' F2 U2 R' F' R U2 F2","1,1,-1/0,1,0|1,1,0/0,1,0":"U' R2 U2 R' U' R U' R2","1,1,-1/0,1,0|0,1,-1/0,1,0":"U R U2 R' U' R U R'","1,1,-1/0,1,0|0,1,-1/0,0,-1":"R' F R F' U' F' U' F","1,1,-1/0,1,0|-1,1,0/-1,0,0":"U' R U R' F' U' F","1,1,-1/0,1,0|-1,1,0/0,1,0":"U2 R U2 R2 F R F'","1,1,-1/0,1,0|1,0,1/1,0,0":"F' U2 F R U R'","1,1,-1/0,1,0|1,0,1/0,0,1":"U R2 U R2 U R2 U2 R2","1,1,-1/0,0,-1|0,1,1/0,1,0":"R U R' U R U R'","1,1,-1/0,0,-1|0,1,1/0,0,1":"F2 U2 R' F R U2 F2","1,1,-1/0,0,-1|1,1,0/1,0,0":"F' U F","1,1,-1/0,0,-1|1,1,0/0,1,0":"U R' U2 R2 U R2 U R","1,1,-1/0,0,-1|0,1,-1/0,1,0":"R U' R' U R U R'","1,1,-1/0,0,-1|0,1,-1/0,0,-1":"U R U' R' U2 F' U' F","1,1,-1/0,0,-1|-1,1,0/-1,0,0":"U R2 U2 F R2 F' U2 R2","1,1,-1/0,0,-1|-1,1,0/0,1,0":"U R U R'","1,1,-1/0,0,-1|1,0,1/1,0,0":"U' F' U' F U R U' R'","1,1,-1/0,0,-1|1,0,1/0,0,1":"R U2 R' U R U R'","-1,1,-1/-1,0,0|0,1,1/0,1,0":"U2 R U R'","-1,1,-1/-1,0,0|0,1,1/0,0,1":"U2 R2 U2 F R2 F' U2 R2","-1,1,-1/-1,0,0|1,1,0/1,0,0":"R' F' U' F U R2 U' R'","-1,1,-1/-1,0,0|1,1,0/0,1,0":"R U' R' U' R U R'","-1,1,-1/-1,0,0|0,1,-1/0,1,0":"U2 R' U2 R2 U R2 U R","-1,1,-1/-1,0,0|0,1,-1/0,0,-1":"F' U2 F","-1,1,-1/-1,0,0|-1,1,0/-1,0,0":"U2 R U' R' U2 F' U' F","-1,1,-1/-1,0,0|-1,1,0/0,1,0":"R2 U R' U R U2 R2","-1,1,-1/-1,0,0|1,0,1/1,0,0":"F' U' F U R U' R'","-1,1,-1/-1,0,0|1,0,1/0,0,1":"U R U2 R' U R U R'","-1,1,-1/0,1,0|0,1,1/0,1,0":"U' R U2 R2 F R F'","-1,1,-1/0,1,0|0,1,1/0,0,1":"R U R' F' U' F","-1,1,-1/0,1,0|1,1,0/1,0,0":"U F' U2 F2 R' F' R","-1,1,-1/0,1,0|1,1,0/0,1,0":"F' U' F R U R'","-1,1,-1/0,1,0|0,1,-1/0,1,0":"R2 U2 R' U' R U' R2","-1,1,-1/0,1,0|0,1,-1/0,0,-1":"F2 U2 R' F' R U2 F2","-1,1,-1/0,1,0|-1,1,0/-1,0,0":"F2 U2 F U F' U F2","-1,1,-1/0,1,0|-1,1,0/0,1,0":"R2 U2 F R F' U2 R2","-1,1,-1/0,1,0|1,0,1/1,0,0":"U F' U2 F R U R'","-1,1,-1/0,1,0|1,0,1/0,0,1":"R2 U2 R2 U' R2 U' R2","-1,1,-1/0,0,-1|0,1,1/0,1,0":"U R U R' U2 R U' R'","-1,1,-1/0,0,-1|0,1,1/0,0,1":"F' U F U F' U' F","-1,1,-1/0,0,-1|1,1,0/1,0,0":"U2 F' U' F","-1,1,-1/0,0,-1|1,1,0/0,1,0":"U R U2 R' U2 R U' R'","-1,1,-1/0,0,-1|0,1,-1/0,1,0":"U2 F' U F U2 R U R'","-1,1,-1/0,0,-1|0,1,-1/0,0,-1":"F2 U' F U' F' U2 F2","-1,1,-1/0,0,-1|-1,1,0/-1,0,0":"U R U2 R' U F' U' F","-1,1,-1/0,0,-1|-1,1,0/0,1,0":"R U2 R'","-1,1,-1/0,0,-1|1,0,1/1,0,0":"R U R' F R' F' R","-1,1,-1/0,0,-1|1,0,1/0,0,1":"U R U' R' U2 R U' R'","-1,1,1/-1,0,0|0,1,1/0,1,0":"R U' R'","-1,1,1/-1,0,0|0,1,1/0,0,1":"U2 R U2 R' U F' U' F","-1,1,1/-1,0,0|1,1,0/1,0,0":"R U R' U2 F' U' F","-1,1,1/-1,0,0|1,1,0/0,1,0":"R2 U2 F R' F' U2 R2","-1,1,1/-1,0,0|0,1,-1/0,1,0":"U2 R U2 R' U2 R U' R'","-1,1,1/-1,0,0|0,1,-1/0,0,-1":"U' F' U' F","-1,1,1/-1,0,0|-1,1,0/-1,0,0":"F' U F U' F' U' F","-1,1,1/-1,0,0|-1,1,0/0,1,0":"R' F R F' U R U R'","-1,1,1/-1,0,0|1,0,1/1,0,0":"U R U R' F R' F' R","-1,1,1/-1,0,0|1,0,1/0,0,1":"F' U2 F U' F' U' F","-1,1,1/0,1,0|0,1,1/0,1,0":"U' R U2 R' U' R U R'","-1,1,1/0,1,0|0,1,1/0,0,1":"U F2 U2 F U F' U F2","-1,1,1/0,1,0|1,1,0/1,0,0":"U R U R' F' U' F","-1,1,1/0,1,0|1,1,0/0,1,0":"R U2 R2 F R F'","-1,1,1/0,1,0|0,1,-1/0,1,0":"U F' U' F R U R'","-1,1,1/0,1,0|0,1,-1/0,0,-1":"U2 F' U2 F2 R' F' R","-1,1,1/0,1,0|-1,1,0/-1,0,0":"U F2 U2 R' F' R U2 F2","-1,1,1/0,1,0|-1,1,0/0,1,0":"U R2 U2 R' U' R U' R2","-1,1,1/0,1,0|1,0,1/1,0,0":"R U2 R' F' U' F","-1,1,1/0,1,0|1,0,1/0,0,1":"U R2 U2 R2 U' R2 U' R2","-1,1,1/0,0,1|0,1,1/0,1,0":"U R2 U R' U R U2 R2","-1,1,1/0,0,1|0,1,1/0,0,1":"R F R U R' U' F' R'","-1,1,1/0,0,1|1,1,0/1,0,0":"F' U2 F U2 F' U F","-1,1,1/0,0,1|1,1,0/0,1,0":"U' R U R'","-1,1,1/0,0,1|0,1,-1/0,1,0":"F' U F U' R U R'","-1,1,1/0,0,1|0,1,-1/0,0,-1":"F' U' F U2 F' U F","-1,1,1/0,0,1|-1,1,0/-1,0,0":"U2 F' U F","-1,1,1/0,0,1|-1,1,0/0,1,0":"F' U2 F U' R U R'","-1,1,1/0,0,1|1,0,1/1,0,0":"F' U' F U' R U R'","-1,1,1/0,0,1|1,0,1/0,0,1":"R U R' U2 R U R'","1,-1,1/1,0,0|0,1,1/0,1,0":"U F' U F R U R'","1,-1,1/1,0,0|0,1,1/0,0,1":"R U2 R' F' U2 F","1,-1,1/1,0,0|1,1,0/1,0,0":"U R U2 R' F' U2 F","1,-1,1/1,0,0|1,1,0/0,1,0":"R U R' U' R U R'","1,-1,1/1,0,0|0,1,-1/0,1,0":"F R' F' R2 U R'","1,-1,1/1,0,0|0,1,-1/0,0,-1":"U2 R U2 R' F' U2 F","1,-1,1/1,0,0|-1,1,0/-1,0,0":"U' R U2 R' F' U2 F","1,-1,1/1,0,0|-1,1,0/0,1,0":"F' U F R U R'","1,-1,1/1,0,0|1,0,1/1,0,0":"R U F R U R' U' F' R'","1,-1,1/1,0,0|1,0,1/0,0,1":"R U2 R U R' U R U2 R2","1,-1,1/0,-1,0|0,1,1/0,1,0":"F' U2 F U2 R U R'","1,-1,1/0,-1,0|0,1,1/0,0,1":"R' U' R F' R' U R F","1,-1,1/0,-1,0|1,1,0/1,0,0":"R U2 R' U2 F' U' F","1,-1,1/0,-1,0|1,1,0/0,1,0":"R F R' U R U' F' R'","1,-1,1/0,-1,0|0,1,-1/0,1,0":"F' U F U R U' R'","1,-1,1/0,-1,0|0,1,-1/0,0,-1":"U R U2 R' U2 F' U' F","1,-1,1/0,-1,0|-1,1,0/-1,0,0":"R U' R' F R' F' R","1,-1,1/0,-1,0|-1,1,0/0,1,0":"U F' U F U R U' R'","1,-1,1/0,-1,0|1,0,1/1,0,0":"R U' R U2 F R2 F' U2 R2","1,-1,1/0,0,1|0,1,1/0,1,0":"U' F' U2 F R U2 R'","1,-1,1/0,0,1|0,1,1/0,0,1":"U2 R U' R' F' U' F","1,-1,1/0,0,1|1,1,0/1,0,0":"U' R U' R' F' U' F","1,-1,1/0,0,1|1,1,0/0,1,0":"F' U2 F R U2 R'","1,-1,1/0,0,1|0,1,-1/0,1,0":"U F' U2 F R U2 R'","1,-1,1/0,0,1|0,1,-1/0,0,-1":"R U' R' F' U' F","1,-1,1/0,0,1|-1,1,0/-1,0,0":"R' F R F2 U' F","1,-1,1/0,0,1|-1,1,0/0,1,0":"U2 F' U2 F R U2 R'","1,-1,1/0,0,1|1,0,1/1,0,0":"R F U R U' R' F' U' R'","1,-1,1/0,0,1|1,0,1/0,0,1":"R2 U2 R' U' R U' R' U2 R'"};
// ===== Solver Fridrich (CFOP) =====
const E12 = []; for (const a of [-1,1]) for (const b of [-1,1]) { E12.push([a,b,0]); E12.push([a,0,b]); E12.push([0,a,b]); }
function edgeId(p, n) { const i = E12.findIndex(e => eq(e, p)); const first = p.findIndex(x => x !== 0); return i * 2 + (n[first] !== 0 ? 0 : 1); }
const EDGE_STATES = []; for (const p of E12) for (let a = 0; a < 3; a++) if (p[a]) { const n = [0,0,0]; n[a] = p[a]; EDGE_STATES[edgeId(p, n)] = [p, n]; }
const EMOVE = ALL18.map(m => EDGE_STATES.map(([p, n]) => { const r = applyToPiece([p, n], m); return edgeId(r[0], r[1]); }));
function crossBFS(cube) {
  const D = [0,-1,0];
  const cols = ['F','R','B','L'].map(k => cube.center(FACE_N[k]));
  const st = cols.map(c => { const q = cube.find(['W', c]); return edgeId(q.p, q.st.find(s => s.col === 'W').n); });
  const gl = cols.map(c => edgeId(vadd(D, cube.centerDir(c)), D));
  const enc = s => ((s[0] * 24 + s[1]) * 24 + s[2]) * 24 + s[3];
  const S = enc(st), G = enc(gl);
  if (S === G) return [];
  const prev = new Int32Array(331776).fill(-1), pm = new Int8Array(331776);
  prev[S] = S; let q = [S];
  while (q.length) {
    const nq = [];
    for (const x of q) {
      const s = [Math.floor(x / 13824), Math.floor(x / 576) % 24, Math.floor(x / 24) % 24, x % 24];
      for (let m = 0; m < 18; m++) {
        const y = enc([EMOVE[m][s[0]], EMOVE[m][s[1]], EMOVE[m][s[2]], EMOVE[m][s[3]]]);
        if (prev[y] !== -1) continue;
        prev[y] = x; pm[y] = m;
        if (y === G) { const path = []; let c = y; while (c !== S) { path.push(ALL18[pm[c]]); c = prev[c]; } return path.reverse(); }
        nq.push(y);
      }
    }
    q = nq;
  }
  return null;
}
function vkey(v) { return v.join(','); }
function solveFridrich(cube0, to) {
  const cube = cube0.clone();
  const segs = [];
  function add(stage, label, moves, alg, extra) {
    moves = simplify(moves);
    if (!moves.length) return;
    cube.seq(moves);
    segs.push(Object.assign({ stage, label, moves, alg: alg || null }, extra || {}));
  }
  // 1. Krzyż
  add(1, 'Cały biały krzyż naraz (optymalnie)', crossBFS(cube));
  // 2. F2L
  const sides = () => ['F','R','B','L'].map(k => cube.center(FACE_N[k]));
  for (let iter = 0; iter < 16; iter++) {
    const sc = sides(); const pairs = [];
    for (let i = 0; i < 4; i++) {
      const a = sc[i], b = sc[(i + 1) % 4];
      const qc = cube.find(['W', a, b]), qe = cube.find([a, b]);
      if (cube.pieceOk(qc) && cube.pieceOk(qe)) continue;
      const target = vadd(vadd(cube.centerDir(a), cube.centerDir(b)), [0,-1,0]);
      let k = 0; while (!eq(rotK(target, k), [1,-1,1])) k++;
      const t = cube.clone(); if (k) t.move(Y_NAMES[k]);
      const F = t.center([0,0,1]), R = t.center([1,0,0]);
      const c2 = t.find(['W', F, R]), e2 = t.find([F, R]);
      const key = vkey(c2.p) + '/' + vkey(c2.st.find(s => s.col === 'W').n) + '|' + vkey(e2.p) + '/' + vkey(e2.st.find(s => s.col === F).n);
      pairs.push({ a, b, k, alg: F2L_TABLE[key], qc, qe, F, R });
    }
    if (!pairs.length) break;
    const ok = pairs.filter(p => p.alg).sort((x, y) => x.alg.split(' ').length + (x.k ? 1 : 0) - y.alg.split(' ').length - (y.k ? 1 : 0));
    if (ok.length) {
      const p = ok[0];
      const nm = `para ${COL_PL2[p.a]}-${COL_PL[p.b]}`;
      add(2, `Obróć kostkę: slot na ${nm} z przodu po prawej`, Y_NAMES[p.k]);
      add(2, `F2L – wstaw ${nm}`, p.alg, p.alg);
    } else {
      // element tkwi w innym slocie – wyjmij go
      const p = pairs.find(p => (p.qc.p[1] === -1) || (p.qe.p[1] === 0));
      const pos = p.qc.p[1] === -1 && !cube.pieceOk(p.qc) ? [p.qc.p[0], 0, p.qc.p[2]] : p.qe.p;
      let k = 0; while (!eq(rotK(pos, k), [1, 0, 1])) k++;
      add(2, 'Obróć kostkę: zablokowany element z przodu po prawej', Y_NAMES[k]);
      add(2, 'Wyjmij element ze slotu do górnej warstwy', "R U R'", "R U R'");
    }
  }
  if (to && to <= 2) return segs;
  // 3. OLL
  if (!ollDone(cube)) {
    let best = null;
    for (let u = 0; u < 4; u++) for (const n in OLL_ALGS) {
      const t = cube.clone(); if (u) t.move(U_NAMES[u]); t.seq(OLL_ALGS[n]);
      if (ollDone(t)) { const L = parseSeq(OLL_ALGS[n]).length + (u ? 1 : 0); if (!best || L < best.L) best = { u, n, L }; }
    }
    if (!best) throw 'OLL not found';
    add(3, 'Ustaw górę (AUF) do przypadku OLL ' + best.n, U_NAMES[best.u]);
    add(3, 'OLL ' + best.n + ' – cała góra żółta', OLL_ALGS[best.n], OLL_ALGS[best.n], { caseName: 'OLL ' + best.n });
  }
  if (to && to <= 3) return segs;
  // 4. PLL
  const solvedAUF = c => { for (let a = 0; a < 4; a++) { const t = c.clone(); if (a) t.move(U_NAMES[a]); if (t.solved()) return a; } return -1; };
  if (solvedAUF(cube) === -1) {
    let best = null;
    for (let u = 0; u < 4; u++) for (const n in PLL_ALGS) {
      const t = cube.clone(); if (u) t.move(U_NAMES[u]); t.seq(PLL_ALGS[n]);
      const a = solvedAUF(t);
      if (a >= 0) { const L = parseSeq(PLL_ALGS[n]).length + (u ? 1 : 0) + (a ? 1 : 0); if (!best || L < best.L) best = { u, n, L }; }
    }
    if (!best) throw 'PLL not found';
    add(4, 'Ustaw górę (AUF) do przypadku PLL ' + best.n, U_NAMES[best.u]);
    add(4, 'PLL ' + best.n + ' – permutacja ostatniej warstwy', PLL_ALGS[best.n], PLL_ALGS[best.n], { caseName: 'PLL ' + best.n });
  }
  const a = solvedAUF(cube);
  add(4, 'Ostatni ruch górą (AUF) – kostka ułożona!', U_NAMES[a]);
  if (!cube.solved()) throw 'fridrich not solved';
  return segs;
}

// ===== Solver 2x2 (warstwowy) – liczony na modelu 3x3, tylko narożniki =====
function solve2x2(scramble) {
  const cube = new Cube(3); cube.seq(scramble);
  const segs = [];
  const D = [0,-1,0], U = [0,1,0];
  function add(stage, label, moves, alg, extra) {
    moves = simplify(moves); if (!moves.length) return;
    cube.seq(moves); segs.push(Object.assign({ stage, label, moves, alg: alg || null }, extra || {}));
  }
  const corners = c => c.c.filter(q => q.st.length === 3);
  const sides = () => ['F','R','B','L'].map(k => cube.center(FACE_N[k]));
  // 1. pierwsza warstwa
  for (let iter = 0; iter < 8; iter++) {
    const sc = sides(); const cands = [];
    for (let i = 0; i < 4; i++) { const a = sc[i], b = sc[(i + 1) % 4]; const q = cube.find(['W', a, b]); if (!cube.pieceOk(q)) cands.push({ a, b, q }); }
    if (!cands.length) break;
    cands.sort((x, y) => y.q.p[1] - x.q.p[1]);
    const { a, b } = cands[0]; const name = `narożnik biało-${COL_PL2[a]}-${COL_PL[b]}`;
    let q = cube.find(['W', a, b]);
    if (q.p[1] === -1) {
      let k = 0; while (!eq(rotK(q.p, k), [1,-1,1])) k++;
      add(1, `Obróć kostkę: ${name} jest w złym miejscu na dole`, Y_NAMES[k]);
      add(1, `Wyjmij ${name} do góry`, ALG.sexy, ALG.sexy);
    }
    const target = vadd(vadd(cube.centerDir(a), cube.centerDir(b)), D);
    let k = 0; while (!eq(rotK(target, k), [1,-1,1])) k++;
    add(1, `Obróć kostkę: miejsce na ${name} z przodu po prawej`, Y_NAMES[k]);
    q = cube.find(['W', a, b]); let u = 0, p = q.p; while (!eq(p, [1,1,1])) { p = rot90(p, 1, -1); u++; }
    add(1, `Ustaw ${name} nad jego miejscem`, U_NAMES[u]);
    let reps = 0; const t = cube.clone();
    while (!t.pieceOk(t.find(['W', a, b]))) { t.seq(ALG.sexy); reps++; }
    const mv = []; for (let i = 0; i < reps; i++) mv.push(...parseSeq(ALG.sexy));
    add(1, `Wstaw ${name}: R U R' U' ×${reps}`, mv, ALG.sexy, { reps });
  }
  // 2. pozycja narożników górnych (z dokładnością do AUF)
  const layerOk = c => corners(c).every(q => q.p[1] === 1 || c.pieceOk(q));
  const posOk = c => { if (!layerOk(c)) return false; for (let a = 0; a < 4; a++) { const t = c.clone(); if (a) t.move(U_NAMES[a]);
      if (corners(t).filter(q => q.p[1] === 1).every(q => { const want = [t.center(U), t.center([q.p[0],0,0]), t.center([0,0,q.p[2]])].sort().join(''); return q.st.map(s => s.col).sort().join('') === want; })) return true; } return false; };
  let found = null;
  for (let d = 0; d <= 3 && !found; d++) found = dfs(cube.clone(), d, []);
  function dfs(c, d, acc) { if (d === 0) return posOk(c) ? acc : null;
    for (let k = 0; k < 4; k++) for (let u = 0; u < 4; u++) { const t = c.clone(); t.seq([U_NAMES[u], Y_NAMES[k]].filter(Boolean)); t.seq(ALG.corn);
      const r = dfs(t, d - 1, [...acc, [U_NAMES[u], Y_NAMES[k]]]); if (r) return r; } return null; }
  for (const [u, y] of found) {
    add(2, 'Obróć górę, by jeden narożnik stał dobrze', u);
    add(2, 'Obróć kostkę: dobrze stojący narożnik z przodu po prawej', y);
    add(2, 'Cykl trzech narożników', ALG.corn, ALG.corn);
  }
  // wyrównaj górę tak, by narożniki stały na swoich miejscach
  for (let a = 0; a < 4; a++) { const t = cube.clone(); if (a) t.move(U_NAMES[a]);
    if (corners(t).every(q => { const want = q.p.map((x, i) => { const n = [0,0,0]; n[i] = x; return t.center(n); }).sort().join(''); return q.st.map(s => s.col).sort().join('') === want; })) { add(2, 'Obróć górę – narożniki na swoich miejscach', U_NAMES[a]); break; } }
  // 3. obrót narożników
  for (let i = 0; i < 4; i++) {
    let u = 0, f = false;
    for (; u < 4; u++) { const t = cube.clone(); if (u) t.move(U_NAMES[u]); if (t.colorAt(t.at([1,1,1]), U) !== 'Y') { f = true; break; } }
    if (!f) break;
    add(3, 'Obróć górę: nieobrócony narożnik do prawego-przedniego rogu', U_NAMES[u]);
    let reps = 0; const t = cube.clone(); while (t.colorAt(t.at([1,1,1]), U) !== 'Y') { t.seq(ALG.twist); reps++; }
    const mv = []; for (let r = 0; r < reps; r++) mv.push(...parseSeq(ALG.twist));
    add(3, `Obracaj róg: R' D' R D ×${reps}`, mv, ALG.twist, { reps });
  }
  for (let a = 0; a < 4; a++) { const t = cube.clone(); if (a) t.move(U_NAMES[a]); if (corners(t).every(q => t.pieceOk(q))) { add(3, 'Ostatni ruch górą – kostka ułożona!', U_NAMES[a]); break; } }
  if (!corners(cube).every(q => cube.pieceOk(q))) throw '2x2 not solved';
  return segs;
}
// ===== Duże kostki (4x4, 5x5): metoda redukcji =====
const Big = (() => {
  const CTX = {}, SUF = ['', "'", '2'], COLS = 'WYGBRO';
  const AX = { R: 0, L: 0, U: 1, D: 1, F: 2, B: 2 };
  const axisOf = t => AX[t.replace(/^\d/, '')[0]];
  const mk = f => { const o = []; for (const c of 'URFDLB') for (const s of SUF) o.push(f(c) + s); return o; };
  const OUTER = mk(c => c), WIDE = mk(c => c + 'w'), INNER = mk(c => '2' + c);
  const MID = []; for (const c of 'RUF') for (const s of SUF) MID.push('3' + c + s);
  const PAR = "Rw2 B2 U2 Lw U2 Rw' U2 Rw U2 F2 Rw F2 Lw' B2 Rw2";
  const PLLP = "2R2 U2 2R2 Uw2 2R2 Uw2";
  let DIST = null;
  const faceOfN = n => Object.keys(FACE_N).find(k => eq(FACE_N[k], n));

  function ctx(N) {
    if (CTX[N]) return CTX[N];
    const h = (N - 1) / 2, fresh = new Cube(N);
    const key = (p, n) => p.map(v => v + 0).join(',') + '|' + n.map(v => v + 0).join(',');
    const map = new Map(), locs = [];
    for (const q of fresh.c) for (const s of q.st) {
      map.set(key(q.p, s.n), locs.length);
      locs.push({ p: q.p.slice(), n: s.n.slice(), np: q.st.length, face: faceOfN(s.n), abs: q.p.map(Math.abs).sort((a, b) => a - b).join(',') });
    }
    const L = locs.length, loc = (p, n) => map.get(key(p, n));
    const mate = new Int16Array(L).fill(-1);
    for (const q of fresh.c) if (q.st.length === 2) { const a = loc(q.p, q.st[0].n), b = loc(q.p, q.st[1].n); mate[a] = b; mate[b] = a; }
    const perms = {};
    const perm = tok => {
      let P = perms[tok]; if (P) return P;
      const c = new Cube(N); c.move(tok); P = new Int16Array(L);
      for (const q of c.c) q.st.forEach((s, i) => { P[loc(q.home, fresh.c[q.id].st[i].n)] = loc(q.p, s.n); });
      return perms[tok] = P;
    };
    const apply = (K, P) => { const T = new Uint8Array(L); for (let i = 0; i < L; i++) T[P[i]] = K[i]; return T; };
    const mul = (...ps) => { const r = new Int16Array(L); for (let i = 0; i < L; i++) { let v = i; for (const p of ps) v = p[v]; r[i] = v; } return r; };
    const inv = P => { const r = new Int16Array(L); for (let i = 0; i < L; i++) r[P[i]] = i; return r; };
    return CTX[N] = { N, h, fresh, locs, L, loc, mate, perm, apply, mul, inv };
  }

  // ---------- ŚRODKI ----------
  function cenData(X) {
    if (X.cen) return X.cen;
    const { N, locs, L } = X; const cl = [], cidx = new Int16Array(L).fill(-1);
    locs.forEach((l, i) => { if (l.np === 1) { cidx[i] = cl.length; cl.push(i); } });
    const C = cl.length, cp = {};
    const cperm = tok => cp[tok] || (cp[tok] = Uint8Array.from(cl, i => cidx[X.perm(tok)[i]]));
    const base = [...OUTER, ...WIDE, ...(N === 5 ? MID : [])], sl = [...WIDE, ...(N === 5 ? MID : [])];
    const mul = (...ps) => { const r = new Uint8Array(C); for (let i = 0; i < C; i++) { let v = i; for (const p of ps) v = p[v]; r[i] = v; } return r; };
    const macros = base.map(t => ({ seq: [t], perm: cperm(t), cost: 1 }));
    for (const a of sl) for (const b of base) if (axisOf(a) !== axisOf(b)) macros.push({ seq: [a, b, invMove(a)], perm: mul(cperm(a), cperm(b), cperm(invMove(a))), cost: 3 });
    const orbits = {}; cl.forEach((i, ci) => (orbits[locs[i].abs] || (orbits[locs[i].abs] = [])).push(ci));
    return X.cen = { cl, C, cperm, base, sl, mul, macros, orbits };
  }
  const ckey = (a, b, c) => a <= b && a <= c ? a + ',' + b + ',' + c : b <= c ? b + ',' + c + ',' + a : c + ',' + a + ',' + b;
  function cenCycles(X) {
    const cd = cenData(X); if (cd.cyc) return cd.cyc;
    const { C, cperm, base, sl, mul } = cd, tab = new Map();
    const reg = (P, seq) => {
      let cnt = 0, a = -1; for (let i = 0; i < C; i++) if (P[i] !== i) { if (++cnt > 3) return; if (a < 0) a = i; }
      if (cnt !== 3) return; const b = P[a], c = P[b], k = a + ',' + b + ',' + c;
      if (!tab.has(k)) tab.set(k, { t: [a, b, c], seq: simplify(seq) });
    };
    const As = [];
    for (const a of sl) for (const b of OUTER) if (axisOf(a) !== axisOf(b)) As.push([a, b, invMove(a)]);
    for (const a of OUTER) for (const b of sl) if (axisOf(a) !== axisOf(b)) As.push([a, b, invMove(a)]);
    for (const A of As) {
      const Ai = invSeq(A), pA = mul(...A.map(cperm)), pAi = mul(...Ai.map(cperm));
      for (const B of base) { const Bi = invMove(B), pB = cperm(B), pBi = cperm(Bi);
        reg(mul(pA, pB, pAi, pBi), [...A, B, ...Ai, Bi]); reg(mul(pB, pA, pBi, pAi), [B, ...A, Bi, ...Ai]); }
    }
    let fr = [...tab.values()];
    while (fr.length) { const nx = [];
      for (const e of fr) for (const m of base) { const Q = cperm(invMove(m)); const a = Q[e.t[0]], b = Q[e.t[1]], c = Q[e.t[2]]; const k = ckey(a, b, c);
        if (tab.has(k)) continue; const ne = { t: k.split(',').map(Number), seq: simplify([m, ...e.seq, invMove(m)]) }; tab.set(k, ne); nx.push(ne); }
      fr = nx; }
    return cd.cyc = tab;
  }
  function cenPath(X, K, orb, f, tc, prot) {
    const cd = X.cen, C = cd.C, n = orb.length; const pos = new Int8Array(C).fill(-1); orb.forEach((ci, k) => pos[ci] = k);
    let start = 0, goal = 0;
    orb.forEach((ci, k) => { if (K[cd.cl[ci]] === tc) start |= 1 << k; if (X.locs[cd.cl[ci]].face === f) goal |= 1 << k; });
    if (start === goal) return [];
    const seen = new Set(), ms = [];
    for (const m of cd.macros) {
      let ok = true; for (let i = 0; i < C; i++) if (prot[i] >= 0 && prot[m.perm[i]] !== prot[i]) { ok = false; break; }
      if (!ok) continue;
      const om = new Uint8Array(n); let id = true; for (let k = 0; k < n; k++) { om[k] = pos[m.perm[orb[k]]]; if (om[k] !== k) id = false; }
      if (id) continue; const key = om.join(','); if (seen.has(key)) continue; seen.add(key); ms.push({ om, cost: m.cost, seq: m.seq });
    }
    if (!DIST) DIST = new Uint8Array(1 << 24).fill(255);
    const touched = [start], prev = new Map(), buckets = [[start]]; DIST[start] = 0; let found = false;
    const pp = new Uint8Array(4);
    for (let d = 0; d < buckets.length && d < 40 && !found; d++) { const b = buckets[d]; if (!b) continue;
      for (let bi = 0; bi < b.length; bi++) { const m = b[bi]; if (DIST[m] !== d) continue; if (m === goal) { found = true; break; }
        let c = 0; for (let k = 0; k < n; k++) if (m >> k & 1) pp[c++] = k;
        for (let j = 0; j < ms.length; j++) { const om = ms[j].om; const nm = 1 << om[pp[0]] | 1 << om[pp[1]] | 1 << om[pp[2]] | 1 << om[pp[3]];
          if (nm === m) continue; const nd = d + ms[j].cost;
          if (nd < DIST[nm]) { if (DIST[nm] === 255) touched.push(nm); DIST[nm] = nd; prev.set(nm, [m, j]); (buckets[nd] || (buckets[nd] = [])).push(nm); } } } }
    for (const t of touched) DIST[t] = 255;
    if (!found) return null;
    const path = []; let cur = goal; while (cur !== start) { const [pm, j] = prev.get(cur); path.unshift(...ms[j].seq); cur = pm; }
    return path;
  }

  // ---------- KRAWĘDZIE ----------
  function edgeData(X) {
    if (X.ed) return X.ed;
    const { N, h, loc } = X, w = N === 4 ? 0.5 : 1;
    const slots = E12.map(P => { const a0 = P.findIndex(v => v === 0);
      const ns = [0, 1, 2].filter(a => a !== a0).map(a => { const n = [0, 0, 0]; n[a] = P[a]; return n; });
      const m = c => { const p = P.map(v => v * h); p[a0] = c; return [loc(p, ns[0]), loc(p, ns[1])]; };
      return { P, a0, wings: [m(w), m(-w)], mid: N === 5 ? m(0) : null }; });
    const wm = (K, s, i) => N === 4 ? (K[s.wings[0][0]] === K[s.wings[1][0]] && K[s.wings[0][1]] === K[s.wings[1][1]])
      : (K[s.wings[i][0]] === K[s.mid[0]] && K[s.wings[i][1]] === K[s.mid[1]]);
    const ms = (K, s) => N === 4 ? (wm(K, s, 0) ? 1 : 0) : (wm(K, s, 0) ? 1 : 0) + (wm(K, s, 1) ? 1 : 0);
    const M = K => { let t = 0; for (const s of slots) t += ms(K, s); return t; };
    const per = N === 4 ? 1 : 2;
    const incomplete = K => slots.filter(s => ms(K, s) < per).length;
    const tm = new Map();
    const tmpl = T => { if (tm.has(T)) return tm.get(T); const out = [];
      for (const f of Object.keys(FACE_N).filter(k => dot(FACE_N[k], T.P) === 1)) for (const d of ['', "'"]) { const A = f + d;
        const y = applyToPiece([T.P, [0, 1, 0]], A)[0][1]; const Lr = y === 1 ? 'U' : y === -1 ? 'D' : null; if (!Lr) continue;
        for (const i of ['', Lr, Lr + '2', Lr + "'"]) for (const k of SUF) out.push([i, A, Lr + k, invMove(A)].filter(Boolean)); }
      out.sort((a, b) => a.length - b.length); tm.set(T, out); return out; };
    return X.ed = { slots, wm, ms, M, incomplete, tmpl, full: 12 * per, per };
  }
  function sliceStep(X, K0) {
    const ed = X.ed, M0 = ed.M(K0), eS = ed.slots.filter(s => s.a0 === 1);
    let frontier = [{ K: K0, seq: [] }];
    for (let d = 0; d <= 3; d++) {
      for (const node of frontier) for (const S of ["Uw'", 'Uw', "Dw'", 'Dw']) {
        const K1 = X.apply(node.K, X.perm(S)), wi = S[0] === 'U' ? 0 : 1, Si = X.perm(invMove(S)); let best = null;
        for (const T of eS) { if (!ed.wm(K1, T, wi)) continue;
          for (const q of ed.tmpl(T)) { let K2 = K1; for (const m of q) K2 = X.apply(K2, X.perm(m)); K2 = X.apply(K2, Si);
            const g = ed.M(K2) - M0; if (g > 0 && (!best || g > best.g)) best = { g, q }; } }
        if (best) return { G: node.seq, core: [S, ...best.q, invMove(S)] };
      }
      if (d === 3) break;
      const next = [];
      for (const node of frontier) for (const m of OUTER) { const l = node.seq[node.seq.length - 1]; if (l && l[0] === m[0]) continue;
        next.push({ K: X.apply(node.K, X.perm(m)), seq: [...node.seq, m] }); }
      frontier = next;
    }
    return null;
  }
  function wingCycles(X) {
    if (X.wc) return X.wc;
    const { L, locs, mate, mul, inv, perm, N } = X, midAbs = N === 5 ? '0,2,2' : 'x';
    const isWing = i => locs[i].np === 2 && locs[i].abs !== midAbs, tab = new Map();
    const reg = (P, seq) => {
      let cnt = 0, a = -1; for (let i = 0; i < L; i++) if (P[i] !== i) { if (!isWing(i) || ++cnt > 6) return; if (a < 0) a = i; }
      if (cnt !== 6) return; const b = P[a], c = P[b]; if (P[c] !== a) return; const k = a + ',' + b + ',' + c; if (tab.has(k)) return;
      const a2 = mate[a]; tab.set(k, { f: [a, b, c, a2, P[a2], P[P[a2]]], seq: simplify(seq) });
    };
    const S = [...WIDE, ...INNER];
    for (const f of OUTER) for (const g of OUTER) { if (axisOf(f) === axisOf(g)) continue;
      const Xs = [f, g, invMove(f)], Xi = invSeq(Xs), pX = mul(...Xs.map(perm)), pXi = inv(pX);
      for (const s of S) { const si = invMove(s), ps = perm(s), psi = perm(si);
        reg(mul(ps, pX, psi, pXi), [s, ...Xs, si, ...Xi]); reg(mul(pX, ps, pXi, psi), [...Xs, s, ...Xi, si]); } }
    let fr = [...tab.values()]; const conj = [...OUTER, ...WIDE];
    while (fr.length) { const nx = [];
      for (const e of fr) for (const m of conj) { const Q = perm(invMove(m)), g = e.f.map(i => Q[i]);
        let mi = 0; for (let j = 1; j < 6; j++) if (g[j] < g[mi]) mi = j;
        const b0 = mi < 3 ? 0 : 3, o = mi - b0, b1 = b0 ? 0 : 3;
        const f = [g[b0 + o], g[b0 + (o + 1) % 3], g[b0 + (o + 2) % 3], g[b1 + o], g[b1 + (o + 1) % 3], g[b1 + (o + 2) % 3]];
        const k = f[0] + ',' + f[1] + ',' + f[2]; if (tab.has(k)) continue;
        const ne = { f, seq: simplify([m, ...e.seq, invMove(m)]) }; tab.set(k, ne); nx.push(ne); }
      fr = nx; }
    return X.wc = tab;
  }
  function cycleStep(X, K) {
    const tab = wingCycles(X), ed = X.ed, M0 = ed.M(K); let best = null;
    for (const e of tab.values()) { const f = e.f, v = [K[f[0]], K[f[1]], K[f[2]], K[f[3]], K[f[4]], K[f[5]]];
      K[f[1]] = v[0]; K[f[2]] = v[1]; K[f[0]] = v[2]; K[f[4]] = v[3]; K[f[5]] = v[4]; K[f[3]] = v[5];
      const g = ed.M(K) - M0; for (let j = 0; j < 6; j++) K[f[j]] = v[j];
      if (g > 0 && (!best || g > best.g || (g === best.g && e.seq.length < best.seq.length))) best = { g, seq: e.seq }; }
    return best && best.seq;
  }
  function setupTo(P, target) {
    let fr = [{ p: P, seq: [] }]; const seen = new Set([P.join()]);
    for (let d = 0; d < 4; d++) { const nx = [];
      for (const nd of fr) { if (eq(nd.p, target)) return nd.seq;
        for (const m of OUTER) { const p = applyToPiece([nd.p, [0, 1, 0]], m)[0]; if (seen.has(p.join())) continue; seen.add(p.join()); nx.push({ p, seq: [...nd.seq, m] }); } }
      fr = nx; }
    return [];
  }

  // ---------- 3x3 ----------
  function c3From(X, K) {
    const { N, h, loc } = X, c = new Cube(3), by = {};
    for (const q of c.c) by[q.st.map(s => s.col).sort().join('')] = q;
    for (const q0 of new Cube(3).c) { const P = q0.home, st = [];
      for (let a = 0; a < 3; a++) if (P[a]) { const n = [0, 0, 0]; n[a] = P[a]; const p = P.map(v => v ? v * h : (N % 2 ? 0 : 0.5)); st.push({ n, col: COLS[K[loc(p, n)]] }); }
      const q = by[st.map(s => s.col).sort().join('')]; if (!q) throw new Error('c3'); q.p = P.slice(); q.st = st; }
    return c;
  }
  function permOdd(c) {
    const sl = c.c.filter(q => q.st.length > 1), idx = new Map(sl.map((q, i) => [q.p.join(), i]));
    const to = sl.map(q => idx.get(q.st.map(s => c.centerDir(s.col)).reduce(vadd, [0, 0, 0]).join()));
    const seen = new Array(sl.length).fill(false); let cyc = 0;
    for (let i = 0; i < sl.length; i++) if (!seen[i]) { cyc++; let j = i; while (!seen[j]) { seen[j] = true; j = to[j]; } }
    return (sl.length - cyc) % 2 === 1;
  }
  function tr3(m, N) { const r = /^([rludfb])(.*)$/.exec(m); return r ? (N - 1) + r[1].toUpperCase() + 'w' + r[2] : m; }

  function solve(N, scramble, method) {
    const X = ctx(N), { L, loc, h, locs } = X;
    const cube = new Cube(N); cube.seq(scramble);
    let K = new Uint8Array(L);
    for (const q of cube.c) for (const s of q.st) K[loc(q.p, s.n)] = COLS.indexOf(s.col);
    const segs = [];
    const add = (stage, label, moves, alg, extra) => {
      moves = simplify(moves); if (!moves.length) return;
      for (const m of moves) K = X.apply(K, X.perm(m));
      segs.push(Object.assign({ stage, label, moves, alg: alg || null }, extra || {}));
    };
    // orientacja (5x5: stałe środki)
    if (N % 2) { const iu = loc([0, h, 0], [0, 1, 0]), jf = loc([0, 0, h], [0, 0, 1]);
      if (K[iu] !== 1 || K[jf] !== 2) outer: for (const a of ['', 'x', 'x2', "x'", 'z', "z'"]) for (const b of ['', 'y', 'y2', "y'"]) {
        const seq = [a, b].filter(Boolean); let T = K; for (const m of seq) T = X.apply(T, X.perm(m));
        if (T[iu] === 1 && T[jf] === 2) { add(1, 'Obróć całą kostkę: żółty środek do góry, zielony z przodu', seq); break outer; } } }
    // 1. środki
    const cd = cenData(X), prot = new Int8Array(cd.C).fill(-1);
    const cface = ci => locs[cd.cl[ci]].face, ccol = ci => K[cd.cl[ci]];
    if (N === 5) for (const ci of cd.orbits['0,0,2']) prot[ci] = ccol(ci);
    const orbKeys = N === 4 ? [['0.5,0.5,1.5', '']] : [['1,1,2', ' – pola narożne'], ['0,1,2', ' – pola boczne']];
    for (const f of ['D', 'U', 'F', 'R', 'B']) { const tc = COLS.indexOf(FACE_COL[f]), nm = 'Środek ' + COL_PL[FACE_COL[f]];
      for (const [ok, sub] of orbKeys) { const orb = cd.orbits[ok];
        const path = cenPath(X, K, orb, f, tc, prot);
        if (path) add(1, nm + sub + ': wnieś pola ruchami szerokimi', path);
        else for (let guard = 0; ; guard++) {
          const t = orb.find(ci => cface(ci) === f && ccol(ci) !== tc); if (t === undefined) break; if (guard > 8) throw new Error('centers');
          const tab = cenCycles(X); let best = null;
          for (const s of orb) { if (prot[s] >= 0 || ccol(s) !== tc || cface(s) === f) continue;
            for (const r of orb) { if (r === s || r === t || prot[r] >= 0 || (cface(r) === f && ccol(r) === tc)) continue;
              const e = tab.get(ckey(s, t, r)); if (e && (!best || e.seq.length < best.length)) best = e.seq; } }
          if (!best) throw new Error('no center cycle');
          add(1, nm + sub + ': komutator – zamiana trzech pól środków', best, best.join(' '));
        }
        for (const ci of orb) if (cface(ci) === f) prot[ci] = tc;
      } }
    // 2. krawędzie
    const ed = edgeData(X); let par = 0;
    for (let it = 0; it < 300 && ed.M(K) < ed.full; it++) {
      const st = ed.incomplete(K) >= 3 ? sliceStep(X, K) : null;
      if (st) { add(2, 'Ustaw pasujące części w sąsiednich pionowych krawędziach', st.G);
        add(2, 'Paruj: przesuń warstwę → podmień gotową krawędź → cofnij warstwę', st.core, st.core.join(' ')); continue; }
      const seq = cycleStep(X, K);
      if (seq) { add(2, 'Paruj komutatorem: zamiana trzech części krawędzi', seq, seq.join(' ')); continue; }
      if (N === 5 && par++ < 3) { const s = ed.slots.find(s => ed.ms(K, s) < 2);
        add(2, 'Ustaw niesparowaną krawędź z przodu u góry (UF)', setupTo(s.P, [0, 1, 1]));
        add(2, 'Parzystość krawędzi: zamień miejscami dwa skrzydełka', PAR, PAR, { parity: true }); continue; }
      throw new Error('edges');
    }
    if (ed.M(K) < ed.full) throw new Error('edges2');
    // 3. jak 3x3
    const cf = method === 'cfop', solve3 = cf ? solveFridrich : solveLBL, sF = cf ? 2 : 3, sO = cf ? 3 : 4;
    const run = to => { for (const s of solve3(c3From(X, K), to)) add(s.stage + 2, s.label, s.moves.map(m => tr3(m, N)), s.alg && s.alg.split(' ').map(m => tr3(m, N)).join(' '), { caseName: s.caseName, reps: s.reps }); };
    run(sF);
    if (N === 4) { const c = c3From(X, K);
      if (LL_E.filter(p => c.colorAt(c.at(p), [0, 1, 0]) === 'Y').length % 2) add(sO + 2, 'Parzystość OLL (tylko 4×4): jedna krawędź jest obrócona – napraw algorytmem', PAR, PAR, { parity: true }); }
    run(sO);
    if (N === 4 && permOdd(c3From(X, K))) add(sO + 3, 'Parzystość PLL (tylko 4×4): zamień dwie przeciwległe krawędzie', PLLP, PLLP, { parity: true });
    run(0);
    const byFace = {}; for (let i = 0; i < L; i++) { const f = locs[i].face; if (byFace[f] === undefined) byFace[f] = K[i]; else if (byFace[f] !== K[i]) throw new Error('big not solved'); }
    return segs;
  }
  return { solve, _ctx: ctx, _wing: wingCycles, _cen: cenCycles };
})();
const STAGES = {
  lbl: {
    1: { t: 'Biały krzyż', goal: 'Ułóż biały krzyż na <b>dolnej</b> ścianie. Boczne kolory białych krawędzi muszą pasować do środków.', tip: 'Etap intuicyjny. Ustaw białą krawędź nad środkiem jej drugiego koloru i sprowadź w dół, nie psując ułożonych. Środki się nie ruszają – wyznaczają kolor ściany.', alg: null },
    2: { t: 'Białe narożniki', goal: 'Dokończ dolną (białą) warstwę – wstaw 4 białe narożniki.', tip: 'Obróć kostkę (y), by miejsce narożnika było z przodu po prawej na dole. Ustaw narożnik nad nim (U) i powtarzaj algorytm, aż wskoczy (1, 3 lub 5 razy).', alg: "R U R' U'" },
    3: { t: 'Druga warstwa', goal: 'Wstaw 4 krawędzie środkowej warstwy (bez żółtego).', tip: 'Ustaw krawędź nad środkiem jej bocznego koloru („odwrócone T”). Górny kolor pasuje do prawej ściany → „w prawo”, do lewej → „w lewo”.', alg: "w prawo: U R U' R' U' F' U F<br>w lewo: &nbsp;U' L' U L U F U' F'" },
    4: { t: 'Żółty krzyż', goal: 'Ułóż żółty krzyż na górze (liczą się żółte naklejki na górnej ścianie).', tip: 'Kropka → „L” → kreska → krzyż. „L” trzymaj z tyłu po lewej, kreskę poziomo.', alg: "F R U R' U' F'" },
    5: { t: 'Żółte krawędzie', goal: 'Dopasuj boczne kolory krawędzi krzyża do środków.', tip: 'Obracaj górę, by jak najwięcej krawędzi pasowało, wykonaj algorytm, sprawdź znów (maks. 2 razy).', alg: "R U R' U R U2 R'" },
    6: { t: 'Pozycja narożników', goal: 'Ustaw żółte narożniki na właściwych miejscach (mogą być jeszcze obrócone).', tip: 'Dobrze stojący narożnik trzymaj z przodu po prawej u góry i wykonaj algorytm 1–2 razy.', alg: "U R U' L' U R' U' L" },
    7: { t: 'Obrót narożników', goal: 'Obróć narożniki – żółty na górze i kostka ułożona!', tip: '<b>Nie obracaj całej kostki!</b> Nieobrócony narożnik z przodu po prawej u góry, powtarzaj algorytm (2 lub 4 razy). Potem tylko U, by podstawić następny. Dół chwilowo się „rozsypie”.', alg: "R' D' R D" }
  },
  cfop: {
    1: { t: 'Krzyż', goal: 'Cały biały krzyż na dole <b>naraz</b> – zawodnicy planują go w czasie inspekcji (zwykle ≤ 8 ruchów).', tip: 'Tu pokazane jest rozwiązanie optymalne. Ćwicz planowanie krzyża w głowie, zanim zaczniesz układać.', alg: null },
    2: { t: 'F2L – pierwsze dwie warstwy', goal: 'Wstawiaj <b>parę</b> (biały narożnik + pasująca krawędź) jednocześnie – 4 pary kończą dwie warstwy.', tip: 'Obróć kostkę (y), by slot pary był z przodu po prawej, i wykonaj algorytm dla danego ułożenia pary. Gdy element utknie w innym slocie – wyjmij go (R U R’).', alg: null },
    3: { t: 'OLL – orientacja ostatniej warstwy', goal: 'Jednym algorytmem cała górna ściana żółta. Jest 57 przypadków.', tip: 'Rozpoznaj wzór żółtych naklejek na górze i bokach, ustaw górę (AUF) i wykonaj algorytm. Na początek wystarczy 2-look OLL (najpierw krzyż, potem narożniki).', alg: null },
    4: { t: 'PLL – permutacja ostatniej warstwy', goal: 'Przestaw elementy górnej warstwy na miejsca. 21 przypadków (np. T, U, J, Y…).', tip: 'Szukaj „świateł” (dwa narożniki tego samego koloru na boku) i pasków. Na końcu jeszcze ruch górą (AUF).', alg: null }
  },
  two: {
    1: { t: 'Pierwsza warstwa', goal: 'Ułóż 4 białe narożniki na dole.', tip: 'Jak na 3×3: miejsce narożnika z przodu po prawej, narożnik nad nim, powtarzaj R U R’ U’.', alg: "R U R' U'" },
    2: { t: 'Pozycja narożników', goal: 'Ustaw żółte narożniki na swoich miejscach (mogą być obrócone).', tip: 'Dobrze stojący narożnik z przodu po prawej u góry i algorytm 1–2 razy.', alg: "U R U' L' U R' U' L" },
    3: { t: 'Obrót narożników', goal: 'Żółty na górze – kostka 2×2 ułożona!', tip: 'Nie obracaj kostki. Nieobrócony narożnik z przodu po prawej, R’ D’ R D aż żółty na górze, potem U.', alg: "R' D' R D" }
  }
};
(() => {
  const pre = 'Kostka zachowuje się już jak 3×3 – obracasz tylko zewnętrzne ściany. ';
  const c = { t: 'Środki', goal: 'Metoda redukcji, krok 1: ułóż 6 środków – wszystkie pola środkowe każdej ściany w jednym kolorze (biały, żółty, potem boczne).', tip: 'Ruch szeroki (Rw = dwie warstwy naraz) przenosi pola środka między ścianami. Wzór „szeroki → obrót ściany → szeroki z powrotem” wnosi pola bez psucia gotowych środków. Gdy brakuje miejsca, używa się komutatora (8 ruchów), który zamienia tylko trzy pola.', alg: null };
  const e = { t: 'Parowanie krawędzi', goal: 'Krok 2: połącz części każdej krawędzi w jeden blok (4×4: dwie części, 5×5: środek + dwa skrzydełka).', tip: 'Ustaw pasujące części w sąsiednich pionowych krawędziach na tej samej wysokości i przesuń warstwę (Uw lub Dw) – części się łączą. Zanim cofniesz warstwę, podmień gotową krawędź na niesparowaną (np. R U R’), inaczej cofnięcie ją rozerwie. Końcówkę robi komutator, a na 5×5 czasem algorytm parzystości.', alg: null };
  const par = { 4: ' <b>Parzystość OLL (4×4):</b> jeśli żółtych krawędzi na górze jest nieparzyście wiele, wykonaj długi algorytm parzystości.', 5: ' <b>Parzystość PLL (4×4):</b> jeśli zostają do zamiany tylko dwie krawędzie, wykonaj 2R2 U2 2R2 Uw2 2R2 Uw2.' };
  const parC = { 3: par[4], 4: par[5] };
  for (const [k, src, p] of [['big-lbl', STAGES.lbl, par], ['big-cfop', STAGES.cfop, parC]]) {
    STAGES[k] = { 1: c, 2: e };
    for (const i in src) STAGES[k][+i + 2] = Object.assign({}, src[i], { tip: pre + src[i].tip + (p[i] || '') });
  }
})();
const FACE_PL = { R: 'prawa', L: 'lewa', U: 'górna', D: 'dolna', F: 'przednia', B: 'tylna' };
function describe(m) {
  const sp = /^(\d*)([URFDLBurfdlbMESxyz])(w?)(2'|2|'|)$/.exec(m); if (!sp) return '';
  const f = sp[2], suf = sp[4], dir = suf === "'" ? 'przeciwnie do zegara' : suf ? 'o 180°' : 'zgodnie z zegarem';
  if ('xyz'.includes(f)) return 'obrót całej kostki jak ' + { x: 'R', y: 'U', z: 'F' }[f] + ' – ' + dir;
  if ('MES'.includes(f)) return { M: 'środkowa warstwa (jak L)', E: 'środkowa pozioma (jak D)', S: 'środkowa przednia (jak F)' }[f] + ' – ' + dir;
  const F = f.toUpperCase(), wide = sp[3] || f !== F;
  const k = wide ? (sp[1] || 2) + ' warstwy: ' : sp[1] ? sp[1] + '. warstwa: ' : '';
  const simple = { R: ['przód do góry', 'przód w dół'], L: ['przód w dół', 'przód do góry'], U: ['przód ucieka w lewo', 'przód ucieka w prawo'], D: ['przód jedzie w prawo', 'przód jedzie w lewo'] }[F];
  return k + FACE_PL[F] + ' – ' + (simple && suf !== '2' && suf !== "2'" ? simple[suf === "'" ? 1 : 0] : dir);
}
// ===== API dla natywnej aplikacji (JavaScriptCore) =====
const API = (() => {
  const mdx = s => s == null ? null : String(s).replace(/<\/?b>/g, '**').replace(/<br>/g, '\n').replace(/&nbsp;/g, ' ');
  const kindOf = (N, method) => N === 2 ? 'two' : N === 3 ? method : 'big-' + method;
  function solve(N, method, scr) {
    try {
      const s = parseSeq(scr); let segs;
      if (N === 2) segs = solve2x2(s);
      else if (N === 3) { const c = new Cube(3); c.seq(s); segs = method === 'cfop' ? solveFridrich(c) : solveLBL(c); }
      else segs = Big.solve(N, s, method);
      const S = STAGES[kindOf(N, method)], stages = Object.keys(S).map(Number).sort((a, b) => a - b).map(i => ({ title: S[i].t, goal: mdx(S[i].goal), tip: mdx(S[i].tip), alg: mdx(S[i].alg) }));
      return JSON.stringify({ ok: true, stages, segs: segs.map(x => ({ stage: x.stage, label: x.label, moves: x.moves, alg: x.alg || null, caseName: x.caseName || null, reps: x.reps || 0, parity: !!x.parity })) });
    } catch (e) { return JSON.stringify({ ok: false, err: String(e && e.message || e), stages: [], segs: [] }); }
  }
  function algs() {
    const pic = (alg, oll) => { const c = new Cube(); c.seq(invSeq(alg)); const g = (p, n) => { const k = c.colorAt(c.at(p), n); return oll ? (k === 'Y' ? 'Y' : '-') : k; }; let s = '';
      for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) s += g([i, 1, j], [0, 1, 0]);
      for (let i = -1; i <= 1; i++) s += g([i, 1, -1], [0, 0, -1]); for (let i = -1; i <= 1; i++) s += g([i, 1, 1], [0, 0, 1]);
      for (let j = -1; j <= 1; j++) s += g([-1, 1, j], [-1, 0, 0]); for (let j = -1; j <= 1; j++) s += g([1, 1, j], [1, 0, 0]); return s; };
    const mk = (name, alg, p, desc) => ({ name, alg, setup: invSeq(alg).join(' '), pic: p || '', desc: desc || '' });
    const f2l = Object.entries(F2L_TABLE).filter(([k]) => { const [c, e] = k.split('|'); return c.startsWith('1,1,1/') || (c.startsWith('1,-1,1/') && (e.startsWith('0,1,1/') || e.startsWith('1,0,1/'))); })
      .map(([k, alg]) => { const [c, e] = k.split('|'), cn = c.split('/')[1];
        return { alg, desc: (c.startsWith('1,-1,1') ? 'narożnik w slocie' : 'narożnik na górze') + (cn === '0,1,0' ? ', biały do góry' : cn === '0,-1,0' ? ', biały w dół' : ', biały z boku') + '; ' + (e.startsWith('1,0,1') ? 'krawędź w slocie' : 'krawędź na górze') }; })
      .sort((x, y) => x.alg.split(' ').length - y.alg.split(' ').length).map((it, i) => mk('F2L ' + (i + 1), it.alg, '', it.desc));
    return JSON.stringify({ f2l, oll: Object.entries(OLL_ALGS).map(([n, a]) => mk('OLL ' + n, a, pic(a, true))), pll: Object.entries(PLL_ALGS).map(([n, a]) => mk('PLL ' + n, a, pic(a, false))) });
  }
  // ---- zadania ----
  const U = [0, 1, 0], rnd = n => Math.floor(Math.random() * n), pick = a => a[rnd(a.length)];
  const uEdges = c => { const F = frameOf(c); return LL_E.map(l => c.at(toWorld(F, l))); };
  const uCorners = c => { const F = frameOf(c); return LL_C.map(l => c.at(toWorld(F, l))); };
  const yUp = (c, q) => eq(q.st.find(s => s.col === 'Y').n, frameOf(c).u);
  const G = {
    f2l: c => f2lOk(c),
    yCross: c => f2lOk(c) && uEdges(c).every(q => yUp(c, q)),
    yEdges: c => G.yCross(c) && uEdges(c).every(q => c.pieceOk(q)),
    cornPos: c => G.yEdges(c) && uCorners(c).every(q => { const want = q.p.map((x, i) => { const n = [0, 0, 0]; n[i] = x; return c.center(n); }).sort().join(''); return q.st.map(s => s.col).sort().join('') === want; }),
    solved: c => c.solved(), oll: c => ollDone(c),
    cross: c => ['G', 'O', 'B', 'R'].every(x => c.pieceOk(c.find(['W', x])))
  };
  const tw = ALG.twist, Tn = s => Array(s).fill(parseSeq(tw)).flat();
  const CATS = [
    { id: 'mid', name: 'LBL: druga warstwa', goal: 'Wstaw krawędź do środkowej warstwy (pierwsze dwie warstwy ułożone).', g: 'f2l', gen() { return { title: 'Krawędź do środkowej warstwy', ref: [U_NAMES[rnd(4)], ...parseSeq(rnd(2) ? ALG.midR : ALG.midL)] }; } },
    { id: 'ycross', name: 'LBL: żółty krzyż', goal: 'Ułóż żółty krzyż na górze (dwie dolne warstwy muszą zostać).', g: 'yCross', gen() { const n = 1 + rnd(2), ref = []; for (let i = 0; i < n; i++) ref.push(U_NAMES[rnd(4)], ...parseSeq(ALG.cross)); return { title: n === 1 ? 'Kreska lub „L”' : 'Kropka', ref }; } },
    { id: 'yedges', name: 'LBL: żółte krawędzie (Sune)', goal: 'Dopasuj krawędzie żółtego krzyża do środków.', g: 'yEdges', gen() { const ref = [U_NAMES[rnd(4)], ...parseSeq(ALG.sune)]; if (rnd(2)) ref.push(U_NAMES[rnd(4)], ...parseSeq(ALG.sune)); ref.push(U_NAMES[rnd(4)]); return { title: 'Zamiana krawędzi', ref }; } },
    { id: 'cpos', name: 'LBL: pozycja narożników', goal: 'Ustaw żółte narożniki na swoich miejscach (orientacja dowolna).', g: 'cornPos', gen() { const a = rnd(4), ref = [U_NAMES[a], ...parseSeq(ALG.corn)]; if (rnd(2)) ref.push(...parseSeq(ALG.corn)); ref.push(U_NAMES[(4 - a) % 4]); return { title: 'Cykl narożników', ref }; } },
    { id: 'twist', name: 'LBL: obrót narożników', goal: 'Obróć narożniki, aż cała kostka będzie ułożona.', g: 'solved', gen() { const v = rnd(2); let ref;
        if (v) { const a = U_NAMES[1 + rnd(3)]; ref = [...Tn(2), a, ...Tn(4), invMove(a)]; } else ref = [...Tn(2), 'U', ...Tn(2), 'U', ...Tn(2), 'U2'];
        return { title: v ? 'Dwa obrócone narożniki' : 'Trzy obrócone narożniki', ref }; } },
    { id: 'cross', name: 'Fridrich: biały krzyż', goal: 'Ułóż biały krzyż na dole – spróbuj w jak najmniejszej liczbie ruchów.', g: 'cross', gen() { const scr = randomScramble(3), c = new Cube(); c.seq(scr); const r = crossBFS(c); return { title: 'Krzyż (optymalnie ' + r.length + ' ruchów)', setupRaw: scr, ref: r }; } },
    { id: 'f2l', name: 'Fridrich: F2L', goal: 'Wstaw parę narożnik + krawędź w slot z przodu po prawej.', g: 'f2l', gen() { const k = pick(Object.keys(F2L_TABLE)), [c, e] = k.split('|');
        return { title: 'Para F2L: ' + (c.startsWith('1,-1,1') ? 'narożnik w slocie' : 'narożnik na górze') + ', ' + (e.startsWith('1,0,1') ? 'krawędź w slocie' : 'krawędź na górze'), ref: [U_NAMES[rnd(4)], ...parseSeq(F2L_TABLE[k])] }; } },
    { id: 'oll', name: 'Fridrich: OLL', goal: 'Jednym algorytmem cała góra żółta (F2L musi zostać).', g: 'oll', gen() { const n = pick(Object.keys(OLL_ALGS)); return { title: 'OLL ' + n, ref: [U_NAMES[rnd(4)], ...parseSeq(OLL_ALGS[n])] }; } },
    { id: 'pll', name: 'Fridrich: PLL', goal: 'Ułóż całą kostkę (z ostatnim ruchem górą).', g: 'solved', gen() { const n = pick(Object.keys(PLL_ALGS)); return { title: 'PLL ' + n, ref: [U_NAMES[rnd(4)], ...parseSeq(PLL_ALGS[n]), U_NAMES[rnd(4)]] }; } }
  ];
  let T = null, cube, user = [], refMap, idx = 0, solvedFlag = false, usedHint = false, showing = false;
  const J = JSON.stringify;
  function taskCats() { return J(CATS.map(c => ({ id: c.id, name: c.name }))); }
  function buildRef() { refMap = new Map(); const c = new Cube(); c.seq(T.setup); refMap.set(c.key(), 0);
    T.ref.forEach((m, i) => { if (turnsOf(m) === 2) { const b = baseOf(m); for (const half of [b, b + "'"]) { const t = c.clone(); t.move(half); if (!refMap.has(t.key())) refMap.set(t.key(), i + 0.5); } } c.move(m); refMap.set(c.key(), i + 1); }); }
  function taskReset(show) { cube = new Cube(); cube.seq(T.setup); user = []; idx = 0; solvedFlag = false; showing = !!show; if (show) usedHint = true; else usedHint = false; buildRef(); return J({ ok: true }); }
  function taskNew(id) { const cat = CATS.find(c => c.id === id) || CATS[0]; let t;
    for (let i = 0; i < 20; i++) { t = cat.gen(); t.ref = simplify(t.ref.filter(Boolean)); t.setup = t.setupRaw ? t.setupRaw : simplify(invSeq(t.ref)); const c = new Cube(); c.seq(t.setup); if (!G[cat.g](c)) break; }
    T = Object.assign(t, { cat }); taskReset(false);
    return J({ kind: cat.name, title: t.title, goal: cat.goal, setup: t.setup, ref: t.ref }); }
  function taskMove(m) {
    if (!T || !moveSpec(3, m)) return J({ ok: false });
    const before = cube.key(); cube.move(m); const k = cube.key(); let c, msg, cls = '', solvedNow = false, clean = false;
    if (k === before) { c = 'rot'; msg = m + ' – obrót całej kostki (nie zmienia ułożenia).'; }
    else if (refMap.has(k) && refMap.get(k) > idx) { idx = refMap.get(k); c = 'ok'; msg = '✓ ' + m + ' – dobrze! Zgodnie z algorytmem (' + Math.floor(idx) + '/' + T.ref.length + ').'; cls = 'good'; }
    else if (refMap.has(k)) { idx = refMap.get(k); c = 'off'; msg = '↩ ' + m + ' – wróciłeś do wcześniejszego stanu.'; cls = 'warn'; }
    else { c = 'off'; msg = '✗ ' + m + ' – ten ruch nie prowadzi drogą wzorcowego algorytmu. Cofnij albo kontynuuj własną drogą.'; cls = 'bad'; }
    if (showing) c = 'shown';
    const offPath = c === 'off' || user.some(u => u.c === 'off');
    user.push({ m, c });
    if (G[T.cat.g](cube) && !solvedFlag) { solvedFlag = true; cls = 'good';
      msg = '🎉 Zadanie rozwiązane w ' + user.length + ' ruchach (wzorzec: ' + T.ref.length + ').' + (offPath ? ' Inną drogą niż wzorzec – ale poprawnie!' : '');
      if (!showing) { solvedNow = true; clean = !usedHint && !offPath; } }
    return J({ ok: true, c, msg, cls, solvedNow, clean, progress: Math.min(1, idx / T.ref.length) });
  }
  function taskUndo() { if (!T || !user.length) return J({ ok: false }); const u = user.pop(), inv = invMove(u.m); cube.move(inv); const k = cube.key(); if (refMap.has(k)) idx = refMap.get(k); solvedFlag = G[T.cat.g](cube);
    return J({ ok: true, move: inv, msg: 'Cofnięto ' + u.m, progress: Math.min(1, idx / T.ref.length) }); }
  function taskHint() { if (!T) return ''; if (solvedFlag) return 'Zadanie już rozwiązane – weź nowe!'; usedHint = true; const k = cube.key();
    if (refMap.has(k)) { const v = refMap.get(k), i = Math.ceil(v); return '💡 Następny ruch: ' + (v % 1 ? baseOf(T.ref[i - 1]) + ' (dokończ obrót o 180°)' : T.ref[i]) + '. Cały algorytm: ' + T.ref.join(' '); }
    let back = 0; for (let i = user.length - 1; i >= 0; i--) { back++; if (user[i].c === 'ok' || i === 0) break; } return '💡 Jesteś poza wzorcem – cofnij ' + back + ' ruch(y) albo zacznij od nowa.'; }
  // ---- skaner: 54 pola w kolejności F, R, B, L, U, D (wierszami, tak jak widzi je aparat) ----
  const SCAN_FACES = 'FRBLUD', SCAN_COL = { F: 'G', R: 'O', B: 'B', L: 'R', U: 'Y', D: 'W' };
  const SCAN_NAME = { F: 'przedniej', R: 'prawej', B: 'tylnej', L: 'lewej', U: 'górnej', D: 'dolnej' };
  function scanCell(f, r, c) {
    switch (f) {
      case 'F': return [[c - 1, 1 - r, 1], [0, 0, 1]];
      case 'R': return [[1, 1 - r, 1 - c], [1, 0, 0]];
      case 'B': return [[1 - c, 1 - r, -1], [0, 0, -1]];
      case 'L': return [[-1, 1 - r, c - 1], [-1, 0, 0]];
      case 'U': return [[c - 1, 1, r - 1], [0, 1, 0]];
      default: return [[c - 1, -1, 1 - r], [0, -1, 0]];
    }
  }
  const sig = c => c.c.map(q => q.p.join() + ':' + q.st.map(s => s.n.join() + s.col).sort().join('/')).sort().join('|');
  function scanFromScramble(scr) { const c = new Cube(3); c.seq(parseSeq(scr)); const back = {}; for (const f in SCAN_COL) back[SCAN_COL[f]] = f; let s = '';
    for (const f of SCAN_FACES) for (let r = 0; r < 3; r++) for (let k = 0; k < 3; k++) { const [p, n] = scanCell(f, r, k); s += back[c.colorAt(c.at(p), n)]; } return s; }
  function scanSolve(str) {
    const bad = msg => J({ ok: false, err: msg });
    if (!str || str.length !== 54) return bad('Brakuje pól – zeskanuj wszystkie 6 ścianek.');
    const cnt = {}; for (const ch of str) cnt[ch] = (cnt[ch] || 0) + 1;
    for (const f of SCAN_FACES) if (cnt[f] !== 9) return bad('Kolor ' + SCAN_NAME[f] + ' ścianki występuje ' + (cnt[f] || 0) + ' razy zamiast 9. Popraw błędnie odczytane pola.');
    const at = {};
    SCAN_FACES.split('').forEach((f, fi) => { for (let r = 0; r < 3; r++) for (let k = 0; k < 3; k++) { const [p, n] = scanCell(f, r, k); at[p.join() + '|' + n.join()] = SCAN_COL[str[fi * 9 + r * 3 + k]]; } });
    const c = new Cube(3), by = {}, used = new Set(); for (const q of c.c) by[q.st.map(s => s.col).sort().join('')] = q;
    for (const q0 of new Cube(3).c) { const P = q0.home, st = [];
      for (let a = 0; a < 3; a++) if (P[a]) { const n = [0, 0, 0]; n[a] = P[a]; st.push({ n, col: at[P.join() + '|' + n.join()] }); }
      const key = st.map(s => s.col).sort().join(''), q = by[key];
      if (!q || used.has(key)) return bad('Te kolory nie tworzą prawdziwej kostki (element o kolorach ' + st.map(s => COL_PL[s.col]).join('/') + ' nie istnieje albo się powtarza). Sprawdź odczytane pola.');
      used.add(key); q.p = P.slice(); q.st = st; }
    let moves;
    try { moves = [].concat(...solveLBL(c).map(s => s.moves)); const v = c.clone(); v.seq(moves); if (!v.solved()) throw 0; }
    catch (e) { return bad('Takiego ułożenia nie da się uzyskać na prawdziwej kostce (obrócony narożnik lub krawędź, albo zamienione dwa elementy). Sprawdź odczytane pola – najczęściej mylą się czerwony z pomarańczowym i biały z żółtym.'); }
    const inv = invSeq(moves), target = sig(c);
    for (const a of ['', 'x', 'x2', "x'", 'z', "z'"]) for (const b of ['', 'y', 'y2', "y'"]) { const rot = [a, b].filter(Boolean), t = new Cube(3); t.seq(rot); t.seq(inv);
      if (sig(t) === target) return J({ ok: true, scramble: simplify([...rot, ...inv]).join(' ') }); }
    return bad('Nie udało się odtworzyć stanu kostki.');
  }
  return { scanSolve, scanFromScramble, solve, algs, scramble: N => randomScramble(N).join(' '), describe: m => describe(m), taskCats, taskNew, taskReset, taskMove, taskUndo, taskHint };
})();
globalThis.API = API;
