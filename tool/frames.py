# python tool/frames.py <log> [<log> ...]
# Reads the frame logs the app writes when PLAYMAKER_FRAMES=<file> is set
# (lib/bench.dart) and prints the frame rate and where the time went.
# The first two seconds are skipped, while the scene settles, unless <log>.win
# gives the measured stretch.
import statistics as st
import sys


def report(path):
    frames, parts, off = [], [], ''
    for line in open(path, encoding='utf-8'):
        f = line.strip().split(',')
        if f[0].startswith('# off='):
            off = f[0][6:]
        elif f[0].startswith('# Cinema gave up'):
            print(f'  NOTE: {f[0][2:]}')
        elif f[0] == 'f' and len(f) == 5:
            frames.append([int(x) for x in f[1:]])
        elif f[0] == 'p' and len(f) in (8, 9):
            x = [int(v) for v in f[1:]]
            parts.append(x if len(f) == 9 else x[:2] + [-1] + x[2:])
    if len(frames) < 30:
        return print(f'{path}: too few frames ({len(frames)})')
    try:  # the measured stretch, when the runner wrote one
        lo, hi = (int(x) for x in open(path + '.win').read().split())
    except OSError:
        lo, hi = frames[0][3] + 2_000_000, frames[-1][3]
    frames = [x for x in frames if lo <= x[3] <= hi]
    parts = [x[1:] for x in parts if lo <= x[0] <= hi]
    if len(frames) < 10:
        return print(f'{path}: almost nothing was drawn in the measured stretch ({len(frames)} frames)')
    done = [x[3] for x in frames]
    gaps = [(b - a) / 1000 for a, b in zip(done, done[1:])]
    span = (done[-1] - done[0]) / 1e6
    g = sorted(gaps)
    med = st.median(g)
    build = st.mean(x[1] for x in frames) / 1000
    raster = st.mean(x[2] for x in frames) / 1000
    painted = sum(p[0] for p in parts) or 1
    drawn = sum(p[1] for p in parts)
    shown = len(frames) or 1
    each = [sum(p[i] for p in parts) / shown / 1000 for i in range(2, 7)]
    pose, fans, scene, guides, view = each
    print(f'{path.split("/")[-1].split(chr(92))[-1]}  (off: {off or "nothing"})')
    print(f'  {len(gaps) / span:.0f} fps; frame interval ms: average {st.mean(g):.1f}, '
          f'median {med:.1f}, 99th {g[int(len(g) * .99) - 1]:.1f}, slowest {g[-1]:.1f}; '
          f'stutters (over twice the median) {sum(1 for x in gaps if x > 2 * med)}')
    print(f'  per shown frame: ' + (f'{drawn / shown:.1f} UI frames, ' if drawn >= 0 else '')
          + f'{painted / shown:.1f} 3D paints')
    print(f'  UI thread build {build:.2f} ms (3D view {view:.2f}: bodies {pose:.2f}, '
          f'fans {fans:.2f}, scene to GPU {scene:.2f}, guides {guides:.2f}, '
          f'other {max(0, view - pose - fans - scene - guides):.2f}); '
          f'raster thread {raster:.2f} ms')


for p in sys.argv[1:]:
    report(p)
