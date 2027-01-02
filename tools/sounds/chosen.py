"""Final first-bank routing. No audition prefixes in the app."""
from pathlib import Path
import csv
ROOT = Path(__file__).resolve().parents[1]


def plain(stem):
    if stem[:2] not in ('A-','B-','C-'):
        return stem
    wanted = 'A' if stem[2:].startswith(('pip-hello-', 'grass-')) else 'B'
    return stem[2:] if stem[0]==wanted else None


if __name__ == '__main__':
    with (ROOT/'tools'/'cast.csv').open(encoding='utf8') as f:
        cast = [r['stem'] for r in csv.DictReader(f)]
    expected = {plain(name) for name in cast} - {None}
    assert len(expected)==67
    for stem in cast:
        final = plain(stem)
        path = ROOT/'app'/(stem+'.caf')
        if final == stem or not path.exists():
            continue
        if final:
            path.rename(ROOT/'app'/(final+'.caf'))
        else:
            path.unlink()
    assert expected <= {p.stem for p in (ROOT/'app').glob('*.caf')}
    print('Final bank:',len(expected),'plain stems')
