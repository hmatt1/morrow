"""48 kHz workbench. No audio inputs. Run build.py with python -I."""
from pathlib import Path
import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
S = 48000
TAU = 2 * np.pi


def frames(s):
    return round(S * s)


def time(s):
    return np.arange(frames(s)) / S


def db(x):
    return 20 * np.log10(np.maximum(x, 1e-12))


def amp(x):
    return 10 ** (x / 20)


def rms(x):
    return np.sqrt(np.mean(x * x))


def unit(x):
    return x / max(rms(x), 1e-10)


def step(x):
    k = np.clip(x, 0., 1.)
    return k * k * (3 - 2 * k)


def env(t, attack, decay):
    return step(t / attack) * np.exp(-t / decay)


def fade(x, a, b):
    x = x.copy()
    for v, d in ((x, a), (x[::-1], b)):
        n = min(len(v), frames(d))
        if n:
            v[:n] *= step(np.linspace(0, 1, n)).reshape((n,) + (1,) * (x.ndim - 1))
    return x


def add(out, when, y):
    i = frames(when)
    a, b = max(0, -i), min(len(y), len(out) - i)
    if a < b:
        out[i+a:i+b] += y[a:b]


def band(x, lo, hi, order=3):
    return signal.sosfilt(signal.butter(order, (lo, hi), btype="bandpass", fs=S, output="sos"), x, axis=0)


def pan(x, p):
    p = np.clip(p, -1, 1)
    return np.column_stack((x * np.sqrt((1 - p) / 2), x * np.sqrt((1 + p) / 2)))


def mode(t, f, attack, decay, bend=0, phase=0):
    # Short excess tension at impact, relaxing towards the free frequency.
    return np.sin(TAU * f * (t + bend * .012 * (1 - np.exp(-t / .012))) + phase) * env(t, attack, decay)


def grains(r, t, count, f, length, spread=.38, sweep=.18):
    """Irregular stick/slip contacts with a bent, damped flexural response each.
    Chunk by contact count so a field of 10,000 stalks costs little memory."""
    x = np.zeros(len(t))
    n = frames(length * 4)
    u = np.arange(n)[None, :] / S
    for start in range(0, count, 256):
        shape = (min(count - start, 256), 1)
        loc = r.integers(0, len(x) + n, shape) - n
        freq = np.clip(r.lognormal(np.log(f), spread, shape), 100, 6500)
        tau = length * r.uniform(.52, 1.45, shape)
        v = u / tau
        angle = TAU * freq * u * (1 + r.uniform(-sweep, sweep, shape) / (1 + v))
        pressure = r.uniform(-1., 1., shape) ** 3
        wave = pressure * v * np.exp(-v) * (np.sin(angle) + .19 * np.sin(1.87 * angle))
        wave *= step((n / S - u) / length)
        i = loc + np.arange(n)
        inside = (i >= 0) & (i < len(x))
        x += np.bincount(i[inside], wave[inside], minlength=len(x))
    return unit(x)


# ITU-R BS.1770 K weighting, published 48 kHz coefficients.
K = np.array([[1.53512485958697, -2.69169618940638, 1.19839281085285, 1., -1.69065929318241, .73248077421585],
              [1., -2., 1., 1., -1.99004745483398, .99007225036621]])


def loud(x):
    y = signal.sosfilt(K, x.reshape(len(x), -1), axis=0)
    hop = S // 10
    if len(y) < 4 * hop:
        y = np.pad(y, ((0, 4 * hop - len(y)), (0, 0)))
    energy = np.sum(y*y, axis=1)
    z = np.convolve(energy[:len(y)//hop*hop].reshape(-1, hop).mean(axis=1), [.25]*4, 'valid')
    z = z[z > 10 ** ((-70 + .691) / 10)]
    if not len(z):
        return -np.inf
    return -.691 + 10 * np.log10(np.mean(z[z > z.mean() * .1]))


def level(x, target):
    x = unit(x) * .02
    for _ in range(2):
        x *= amp(target - loud(x))
    return x


def true_peak(x):
    # 4x interpolation; chunk long files with a margin.
    peak = 0.
    for i in range(0, len(x), 2*S):
        a = max(0, i-64)
        b = min(len(x), i+2*S)
        y = signal.resample_poly(x[a:b+64], 4, 1, axis=0, window=('kaiser', 9.))
        peak = max(peak, abs(y[4*(i-a):4*(b-a)]).max())
    return db(peak)


def attack(x):
    # Time between 10 and 90% of the initial 30 ms maximum of a 1 ms RMS trace.
    y = x[:frames(.030)].reshape(-1, 1 if x.ndim == 1 else x.shape[1])
    e = np.sqrt(np.convolve(np.mean(y*y, axis=1), np.ones(48)/48)[:len(y)])
    return (np.argmax(e >= e.max()*.9) - np.argmax(e >= e.max()*.1)) / 48


def spectrum(x):
    f, p = signal.welch(x.reshape(len(x), -1), S, nperseg=2048, axis=0)
    p = p.sum(axis=1)
    p /= p.sum()
    return f @ p, 10*np.log10(max(1e-14, p[f >= 2000].sum()))
