"""Read-only comparisons. Nothing here feeds the new designs."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bench import *
import soundfile as sf

OLD = ROOT.parent / "small-strange-beasts-sounds"


def original_tap():
    # Fingers.swift, first full-force grass strike after an idle render, no bed/brush.
    state = 0x9e3779b97f4a7c15
    mask = 2**64 - 1

    def random():
        nonlocal state
        state ^= (state << 13) & mask
        state ^= state >> 7
        state ^= (state << 17) & mask
        return (state >> 11) / 2**53

    x = np.zeros((frames(.6), 2))
    h = TAU * 3100 / S
    lo = [0., 0.]
    b = [0., 0.]
    phi = 0.
    for i in range(len(x)):
        if not i % int(S*.011):
            random()
        a = i / S
        hiss = .34 * min(1, a / .002) * np.exp(-a/.07)
        tone = np.sin(phi)*.05*min(1, a/.0015)*np.exp(-a/.05) if a < .3 else 0
        phi += TAU / S * 420 * (260/420)**min(1, a/.05)
        for ch, f in enumerate((h, h*.97)):
            lo[ch] += f*b[ch]
            b[ch] += f*(2*random()-1-lo[ch]-1.1*b[ch])
            v = b[ch]*hiss + tone
            x[i, ch] = v/(1+abs(v))
    return x.astype('float32').astype('float64')


def repeat(x):
    # Strongest *waveform* repeat, not a detector of similar-sounding events.
    y = signal.resample_poly(x.mean(axis=1), 1, 6)
    n = len(y)
    z = signal.correlate(y, y, mode='full', method='fft')[n-1:n-1+n//2]
    p = np.r_[0., np.cumsum(y*y)]
    i = np.arange(4000, len(z))
    rho = z[i] / np.sqrt(p[n-i] * (p[n]-p[i]))
    j = np.argmax(abs(rho))
    return abs(rho[j]), i[j] / 8000


def row(name, x, hit=False):
    hz, high = spectrum(x)
    rise = f'{attack(x):.2f}' if hit else '—'
    return f'| {name} | {len(x)/S:.3f} | {loud(x):.1f} | {true_peak(x):.1f} | {rise} | {hz:.0f} | {high:.1f} |'


header = '| File | s | LUFS | dBTP | rise ms | Hz | ≥2 kHz dB |\n|---|---:|---:|---:|---:|---:|---:|'


if __name__ == "__main__":
    rows = [header.replace('dB |\n', 'dB | max r | lag s |\n') + '---:|---:|']
    for path in sorted(OLD.glob("*.wav")):
        x, rate = sf.read(path)
        assert rate == S
        rho, lag = repeat(x)
        rows.append(row(path.stem, x) + f' {rho:.3f} | {lag:.3f} |')
    print(row('old grass', original_tap(), True))
    print('\n'.join(rows).encode('ascii', 'replace').decode())
    (ROOT/'tools'/'baseline.md').write_text('\n'.join(rows), encoding='utf8')
