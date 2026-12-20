"""Sonde temporaire : format des fichiers MP3Quran (CBR/VBR, en-tête Xing)
pour comprendre les coupures de l'écoute en sourates entières."""
import json, sys, urllib.request
from pathlib import Path
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
UA = 'Mozilla/5.0 (Linux; Android 14) Imtidad'
KBPS1 = [0,32,40,48,56,64,80,96,112,128,160,192,224,256,320]
KBPS2 = [0,8,16,24,32,40,48,56,64,80,96,112,128,144,160]
RATES = {3:[44100,48000,32000],2:[22050,24000,16000],0:[11025,12000,8000]}
def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': UA})
    with urllib.request.urlopen(req, timeout=300) as r: return r.read()
def scan(b):
    i = 0
    if b[:3] == b'ID3':
        i = 10 + ((b[6]&127)<<21 | (b[7]&127)<<14 | (b[8]&127)<<7 | (b[9]&127))
    id3 = i
    frames = 0; rates = {}; samples = 0; first = None; tag = None; junk = 0
    while i + 4 <= len(b):
        h = b[i:i+4]
        if h[0] != 0xFF or (h[1] & 0xE0) != 0xE0:
            i += 1; junk += 1; continue
        ver = (h[1]>>3)&3; lay = (h[1]>>1)&3; bi = h[2]>>4; si = (h[2]>>2)&3; pad = (h[2]>>1)&1
        if ver == 1 or lay != 1 or bi in (0,15) or si == 3:
            i += 1; junk += 1; continue
        sr = RATES[ver][si]; kb = (KBPS1 if ver == 3 else KBPS2)[bi]
        ln = (144 if ver == 3 else 72) * kb * 1000 // sr + pad
        if first is None:
            first = dict(offset=i, version=ver, rate=sr, kbps=kb, mode=h[3]>>6)
            seg = b[i:i+200]
            for t in (b'Xing', b'Info', b'VBRI'):
                k = seg.find(t)
                if k >= 0:
                    flags = int.from_bytes(seg[k+4:k+8], 'big') if t != b'VBRI' else None
                    tag = dict(kind=t.decode(), flags=flags, toc=bool(flags and flags & 4))
        frames += 1; rates[kb] = rates.get(kb, 0) + 1
        samples += 1152 if ver == 3 else 576
        i += ln
    return dict(size=len(b), id3=id3, junk=junk, first=first, tag=tag, frames=frames,
                bitrates=rates, seconds=round(samples / first['rate'], 2) if first else None,
                cbr_estimate_s=round((len(b)-id3)*8/(first['kbps']*1000), 2) if first else None)
res = {}
for name, server, read, suras in [
    ('koushi', 'https://cdn.mp3quran.net/audio/laayoun-kouchi/r1', 16, [1, 2, 18]),
    ('dosari', 'https://cdn.mp3quran.net/audio/ibrahim-dosari/r1', 178, [1, 18]),
]:
    for s in suras:
        key = f'{name}-{s:03d}'
        try:
            b = get(f'{server}/{s:03d}.mp3')
            r = scan(b)
            t = json.loads(get(f'https://mp3quran.net/api/v3/ayat_timing?surah={s}&read={read}'))
            r['timing_first'] = t[:4]; r['timing_last'] = t[-2:]
            res[key] = r
        except Exception as e:
            res[key] = dict(error=str(e))
        print(key, json.dumps(res[key])[:400], flush=True)
(out / 'probe.json').write_text(json.dumps(res, indent=1))
