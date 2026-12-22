"""Calcule les minutages par verset d'une récitation Warsh qui n'en publie pas.

La même sourate est alignée (DTW sur le spectre) avec plusieurs récitations
Warsh de MP3Quran.net dont les minutages sont connus. Chaque référence donne
un début pour chaque verset ; on retient la fin de silence qui les accorde le
mieux, dans l'ordre des versets. Aucun texte coranique n'est lu ni écrit :
seulement des numéros de versets et des temps.

Usage :
  pip install numpy scipy numba      (+ ffmpeg)
  python -I build.py <dossier des sourates (URL)> <cache> <sortie.json>
  python -I build.py --check <id MP3Quran> <cache> [sourates…]
--check : recalcule une récitation déjà minutée avec les autres références et
compte les écarts. Le cache garde les spectres (environ 100 Mo par récitation).
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

os.environ.setdefault('OMP_NUM_THREADS', '1')
import numpy as np
from numba import njit
from scipy.fft import dct

# Récitations Warsh complètes, numérotées comme notre texte (6214 versets).
REFS = {
    80: 'omar-kazabri/r1', 16: 'laayoun-kouchi/r1', 27: 'rachid-belalia/r1',
    10926: 'mustapha-gharbi/r1', 134: 'muhammad-saayed/r1',
    14: 'yassen-jazairi/r1', 178: 'ibrahim-dosari/r1',
    301: 'ahmad-deeban/r7', 120: 'mahmoud-husary/r3',
}
SR, HOP, WIN = 8000, 400, 512  # 20 trames par seconde
FPS = SR / HOP
SILENCE = -28  # dB sous le niveau fort de la récitation


def download(url, path):
    if path.exists():
        return
    tmp = path.with_suffix('.part')
    subprocess.run(['curl', '-sfL', '-m', '900', '--retry', '4',
                    '--retry-all-errors', url, '-o', str(tmp)], check=True)
    tmp.rename(path)


def mel_filters(k=26):
    f = np.linspace(0, SR / 2, WIN // 2 + 1)
    h = lambda x: 2595 * np.log10(1 + x / 700)
    e = 700 * (10 ** (np.linspace(h(100), h(3900), k + 2) / 2595) - 1)
    return np.array([
        np.maximum(0, np.minimum((f - e[i]) / (e[i + 1] - e[i]),
                                 (e[i + 2] - f) / (e[i + 2] - e[i + 1])))
        for i in range(k)], np.float32)


def spectrum(url, cache, key):
    """Spectre mel (log) et énergie (dB, 0 = niveau fort) d'une sourate."""
    out = cache / f'{key}.npz'
    if not out.exists():
        mp3 = cache / f'{key}.mp3'
        download(url, mp3)
        raw = subprocess.run(
            ['ffmpeg', '-v', 'error', '-i', str(mp3), '-ac', '1', '-ar',
             str(SR), '-f', 's16le', '-'], stdout=subprocess.PIPE, check=True)
        x = np.frombuffer(raw.stdout, np.int16)
        n = len(x) // HOP
        x = np.pad(x, ((WIN - HOP) // 2, WIN))
        w, mel = np.hanning(WIN).astype(np.float32), mel_filters().T
        logs, energy = [], []
        for a in range(0, n, 20000):
            idx = np.arange(a, min(n, a + 20000))[:, None] * HOP + np.arange(WIN)
            s = np.abs(np.fft.rfft(x[idx] * w, axis=1)).astype(np.float32) ** 2
            logs.append(np.log(s @ mel + 1e3).astype(np.float16))
            energy.append((10 * np.log10(s.mean(1) + 1)).astype(np.float32))
        np.savez(out, L=np.concatenate(logs), E=np.concatenate(energy))
        mp3.unlink()
    z = np.load(out)
    return z['L'].astype(np.float32), z['E'] - np.percentile(z['E'], 90)


def features(L, E):
    """Traits des trames de voix seulement, et leur numéro d'origine."""
    voice = E > SILENCE
    c = dct(L, axis=1, norm='ortho')[:, 1:10]
    c = (c - c[voice].mean(0)) / (c[voice].std(0) + 1e-3)

    def delta(w, gain):
        d = np.zeros_like(c)
        d[w:-w] = (c[2 * w:] - c[:-2 * w]) * gain
        return d

    k = np.where(voice)[0]
    f = np.concatenate([c, delta(2, 1.25), delta(4, 1.0)], 1)[k]
    f = f / (np.linalg.norm(f, axis=1, keepdims=True) + 1e-3) * 4
    return f.astype(np.float32), k


@njit(cache=False, fastmath=True)
def dtw(A, B, lo, hi):
    n, m, dim = len(A), len(B), A.shape[1]
    off = np.zeros(n + 1, np.int64)
    for i in range(n):
        off[i + 1] = off[i] + hi[i] - lo[i]
    back = np.zeros(off[n], np.uint8)
    inf = 1e18
    prev, cur = np.full(m + 1, inf), np.full(m + 1, inf)
    for i in range(n):
        for j in range(lo[i], hi[i]):
            c = 0.0
            for k in range(dim):
                q = A[i, k] - B[j, k]
                c += q * q
            c = c ** 0.5
            if i == 0 and j == 0:
                cur[j] = c
                continue
            best, t, slope = inf, 0, c * 1.1 + 0.2
            if i > 0 and j > 0 and lo[i - 1] <= j - 1 < hi[i - 1]:
                best = prev[j - 1] + 2 * c
            if i > 0 and lo[i - 1] <= j < hi[i - 1] and prev[j] + slope < best:
                best, t = prev[j] + slope, 1
            if j > lo[i] and cur[j - 1] + slope < best:
                best, t = cur[j - 1] + slope, 2
            cur[j] = best
            back[off[i] + j - lo[i]] = t
        prev, cur = cur, prev
    i, j = n - 1, m - 1
    path = [(i, j)]
    while i > 0 or j > 0:
        t = back[off[i] + j - lo[i]]
        if i == 0:
            t = 2
        elif j == 0:
            t = 1
        if t != 2:
            i -= 1
        if t != 1:
            j -= 1
        path.append((i, j))
    return path


def align(A, B, radius=60):
    """Chemin DTW, du plus grossier au plus fin (sourates de 2 h)."""
    levels = [1]
    while max(len(A), len(B)) / levels[-1] > 6000 and levels[-1] < 16:
        levels.append(levels[-1] * 2)
    pool = lambda f, k: f[:len(f) // k * k].reshape(-1, k, f.shape[1]).mean(1)
    path = None
    for k in reversed(levels):
        a, b = pool(A, k), pool(B, k)
        n, m = len(a), len(b)
        lo, hi = np.zeros(n, np.int64), np.full(n, m, np.int64)
        if path is not None:
            lo[:], hi[:] = m, 0
            for i, j in path:
                for u in (2 * i, 2 * i + 1):
                    if u < n:
                        lo[u] = min(lo[u], 2 * j - radius)
                        hi[u] = max(hi[u], 2 * j + 2 + radius)
            lo = np.minimum.accumulate(np.maximum(lo, 0)[::-1])[::-1]
            hi = np.maximum.accumulate(np.minimum(hi, m))
            lo[0], hi[-1] = 0, m
        path = np.array(dtw(a, b, lo, hi))[::-1]
    return path


def pauses(E, shortest=4):
    """Silences d'au moins 0,2 s : [[début, fin]…] en secondes."""
    d = np.diff(np.concatenate([[0], (E < SILENCE).astype(int), [0]]))
    return np.array([(a / FPS, b / FPS) for a, b in
                     zip(np.where(d == 1)[0], np.where(d == -1)[0])
                     if b - a >= shortest]).reshape(-1, 2)


def onset(P, t, reach=2.5):
    """Reprise de la voix après le silence où tombe t (ou le plus proche)."""
    if not len(P):
        return t
    inside = (P[:, 0] - .3 <= t) & (t <= P[:, 1] + .3)
    dist = np.where(inside, 0, np.minimum(abs(P[:, 0] - t), abs(P[:, 1] - t)))
    k = np.lexsort((P[:, 0] - P[:, 1], dist))[0]
    return P[k, 1] if dist[k] < reach else t


def transfer(ref, target, times):
    (a, ka), (b, kb) = ref, target
    p = align(a, b)
    u, count = np.unique(p[:, 0], return_counts=True)
    mean = np.bincount(p[:, 0], p[:, 1])[u] / count
    i = np.clip(np.searchsorted(ka, np.array(times) * FPS), 0, len(ka) - 1)
    j = np.round(np.interp(i, u, mean)).astype(int)
    return kb[np.clip(j, 0, len(kb) - 1)] / FPS


def choose(P, X, cap=3.0, far=8.0):
    """Débuts strictement croissants : fins de silence proches des
    estimations X (références × versets), sinon une des estimations.
    -> débuts, références d'accord à 0,6 s près, durée du silence."""
    states = []
    for x in X.T:
        m = float(np.median(x))
        near = np.where(np.min(abs(P[:, 1][:, None] - x), 1) < far)[0]
        o = [(P[i, 1], np.minimum(abs(P[i, 1] - x), cap).mean()
              - .5 * min(P[i, 1] - P[i, 0], 1.2), P[i, 1] - P[i, 0])
             for i in near]
        # Verset enchaîné sans silence : une des estimations elles-mêmes.
        o += [(t, np.minimum(abs(t - x), cap).mean() + .6, 0.)
              for t in {m, *map(float, x)}]
        states.append(sorted(o))
    # Durée attendue de chaque verset : un verset deux fois plus court est
    # pénalisé (deux débuts posés sur le même silence).
    expected = np.median(np.diff(X, axis=1), 0)
    cost, back = np.array([o[1] for o in states[0]]), []
    for a, b, d in zip(states, states[1:], expected):
        ta, tb = np.array([o[0] for o in a]), np.array([o[0] for o in b])
        gap = tb[:, None] - ta
        step = cost + np.where(gap < .3, 1e6, np.where(gap < d / 2, 2., 0.))
        prev = np.argmin(step, 1)
        cost = step[np.arange(len(b)), prev] + np.array([o[1] for o in b])
        back.append(prev)
    j = int(np.argmin(cost))
    sel = [j]
    for prev in reversed(back):
        j = prev[j]
        sel.append(j)
    best = [s[k] for s, k in zip(states, sel[::-1])]
    T = np.array([b[0] for b in best])
    return T, (abs(X - T) < .6).sum(0), np.array([b[2] for b in best])


def known(cache, read, sura):
    f = cache / f't{read}_{sura}.json'
    download(f'https://mp3quran.net/api/v3/ayat_timing?surah={sura}&read={read}', f)
    t = sorted(json.loads(f.read_text()), key=lambda e: e['ayah'])
    return [e['start_time'] / 1000 for e in t if e['ayah'] > 0]


def ref_spectrum(cache, r, sura):
    return spectrum(f'https://cdn.mp3quran.net/audio/{REFS[r]}/{sura:03d}.mp3',
                    cache, f'{r}_{sura}')


def estimate(cache, L, E, sura, skip=None):
    P, target, X = pauses(E), features(L, E), []
    for r in REFS:
        if r == skip:
            continue
        La, Ea = ref_spectrum(cache, r, sura)
        Pa = pauses(Ea)
        X.append(transfer(features(La, Ea), target,
                          [onset(Pa, t) for t in known(cache, r, sura)]))
    return P, choose(P, np.array(X)), len(X)


def build(args):
    server, cache, sura = args
    L, E = spectrum(f'{server}/{sura:03d}.mp3', cache, f'cible_{sura}')
    P, (T, agree, gap), refs = estimate(cache, L, E, sura)
    # Le verset commence 0,15 s avant la voix, sans sortir du silence, et
    # finit où commence le suivant.
    start = [int(round((t - min(.15, g / 2)) * 1000)) for t, g in zip(T, gap)]
    end = start[1:] + [int(len(E) / FPS * 1000)]
    rows = [[0, 0, start[0]]] + [[i + 1, a, b] for i, (a, b) in enumerate(zip(start, end))]
    weak = [i + 1 for i in range(len(T)) if agree[i] * 2 < refs]
    return sura, rows, weak


def check(args):
    read, cache, sura = args
    L, E = ref_spectrum(cache, read, sura)
    P, (T, agree, gap), refs = estimate(cache, L, E, sura, skip=read)
    y = np.array([onset(P, t) for t in known(cache, read, sura)])
    e = abs(T - y)
    sure = agree * 2 >= refs
    return (sura, len(e), int((e > .6).sum()), int((e > 2).sum()),
            int(sure.sum()), int((e[sure] > .6).sum()),
            [(i + 1, round(float(T[i] - y[i]), 1), int(agree[i])) for i in np.where(e > .6)[0]])


def run(fn, jobs):
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        yield from pool.map(fn, jobs)


if __name__ == '__main__':
    if sys.argv[1] == '--check':
        cache = Path(sys.argv[3])
        suras = [int(a) for a in sys.argv[4:]] or range(1, 115)
        total = np.zeros(5, int)
        for r in run(check, [(int(sys.argv[2]), cache, s) for s in suras]):
            print(*r, flush=True)
            total += r[1:6]
        print('versets %d ; > 0,6 s : %d ; > 2 s : %d ; sûrs : %d, dont faux : %d' % tuple(total))
    else:
        cache = Path(sys.argv[2])
        cache.mkdir(parents=True, exist_ok=True)
        out, weak = {}, 0
        for s, rows, w in run(build, [(sys.argv[1].rstrip('/'), cache, s) for s in range(1, 115)]):
            out[str(s)] = rows
            weak += len(w)
            print(s, len(rows) - 1, 'à écouter :', w, flush=True)
        Path(sys.argv[3]).write_text(json.dumps(out, separators=(',', ':')) + '\n')
        print(sum(len(r) - 1 for r in out.values()), 'versets,', weak, 'à écouter')
