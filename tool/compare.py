"""Report every metric and check all captured pixels, including MP4 frames."""
import re
import numpy as np
from PIL import Image
import json
from pathlib import Path
from statistics import median
import subprocess
import sys


def runs(label):
    result = []
    for path in sorted(Path('dist/perf', label).glob('[0-9]*/metrics.json')):
        metrics = json.loads(path.read_text())
        if '/phone/' not in str(path):
            metrics['launch.us'] = metrics['firstRaster.epochUs'] - int(
                (path.parent / 'start').read_text())
        result.append((path.parent, metrics))
    if not result:
        raise ValueError(f'No runs for {label}')
    return result


def summarize(group):
    for key in group[0][1]:
        if key.startswith(('cycle', 'firstRaster')):
            continue
        values = [m[key] for _, m in group]
        if isinstance(values[0], list):
            for name, samples in zip(('p50', 'p95', 'max'), zip(*values)):
                yield f'{key}.{name}', max(samples) if name == 'max' else median(samples)
        else:
            yield key, median(values)


def differences(a, b):
    if a.suffix == '.png':
        x, y = [np.asarray(Image.open(p).convert('RGBA')) for p in (a, b)]
        delta = np.abs(x.astype(np.int16) - y)
        return [np.any(delta, axis=2).sum(), delta.max(), delta.mean()]
    def probe(path):
        return subprocess.check_output([
            'ffprobe', '-v', 'error', '-select_streams', 'v', '-show_entries',
            'stream=codec_name,width,height,r_frame_rate,nb_frames,duration',
            '-of', 'json', str(path)])
    if probe(a) != probe(b):
        raise ValueError(f'Video metadata differs for {b}')
    log = subprocess.check_output([
        'ffmpeg', '-nostdin', '-i', str(a), '-i', str(b), '-lavfi',
        'psnr', '-f', 'null', '-'], stderr=subprocess.STDOUT, text=True)
    return list(map(float, re.search(r'average:(\S+) min:(\S+)', log).groups()))


def compare(before, after):
    reference, candidate = runs(before), runs(after)
    first, last = dict(summarize(reference)), dict(summarize(candidate))
    for key, old in first.items():
        new = last[key]
        speed = new / old if key.endswith('.frames') else old / new if new else float('nan')
        print(f'{key:32} {old:12g} {new:12g} {speed:7.3f}x')
    print('PNG changed pixels / max channel delta / mean absolute delta')
    print('Video average / worst frame PSNR (dB). Compare to baseline variation.')
    for pattern in ('*.png', '*.mp4'):
        files = sorted(reference[0][0].glob(pattern))
        if len(files) != (28 if pattern == '*.png' else 3):
            raise ValueError(f'Incomplete references for {pattern}')
        worst = np.max if pattern == '*.png' else np.min
        for file in files:
            def report(group):
                data = [differences(file, path / file.name) for path, _ in group]
                return ' '.join(f'{x:.5g}' for x in worst(data, axis=0))
            print(f'{file.name:30} {report(reference[1:] or reference):26} {report(candidate)}')


if __name__ == '__main__':
    compare(*sys.argv[1:])
