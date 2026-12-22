"""Pack regular Elephant weights in original FBX vertex order for the preview.

Run after a repaint to refresh z_Coat.txt. If the bind order or auxiliary
joints changed, use --metadata to update only their declarations in Skin.luau.
"""
import argparse
import base64
import ctypes as ct
import json
from pathlib import Path
import struct

import numpy as np

D = Path(__file__).resolve().parent
ORIGIN = 587.1463623
MESH_ID = '91255604072168'
N, FACES = 7614, 15182
ROW = struct.Struct('<hhh8B')
RESOLUTION = 20
BEGIN = '-- Begin generated Elephant bind\n'
END = '-- End generated Elephant bind'


def read_json(name):
    return json.loads((D / name).read_text(encoding='utf-8-sig'))


def tags_for(x):
    return np.floor(x * RESOLUTION + .5).astype('int64')


def keys_for(tags):
    x, y, z = tags.T
    return (x * 65536 + y) * 65536 + z


def verify_geometry():
    with np.load(D / 'orig.npz') as src:
        p, faces = src['x'], src['a']
    assert p.shape == (N, 3) and faces.shape == (FACES, 3)
    assert np.array_equal(np.unique(faces), np.arange(N))
    assert len(np.unique(np.sort(faces, axis=1), axis=0)) == FACES
    xyz = p[:, [0, 2, 1]] * [-100., 100., 100.] - [0, ORIGIN, 0]
    size = [1594.8580322, 1174.2927246, 1999.9996338]
    assert np.allclose(np.ptp(xyz, axis=0), size, rtol=0, atol=.0005)
    tags = tags_for(xyz)
    assert np.abs(tags).max() + 2 < 32768
    lookup = {k: i for i, k in enumerate(keys_for(tags))}
    assert len(lookup) == N
    # Verify both direct and one-cell fallback paths, including float32
    # conversion near quantisation boundaries and import rounding in each axis.
    source_xyz = xyz.astype('f').astype('d')
    for shifted in (source_xyz, source_xyz - .0005, source_xyz + .0005):
        rounded = tags_for(shifted)
        direct = np.array([lookup.get(k, -1) for k in keys_for(rounded)])
        for i in np.flatnonzero(direct < 0):
            targets = np.flatnonzero((np.abs(tags - rounded[i]) <= 1).all(axis=1))
            err = tags[targets] - shifted[i] * RESOLUTION
            direct[i] = targets[np.argmin(np.sum(err ** 2, axis=1))]
        assert np.array_equal(direct, np.arange(N))
    return tags


def meta(guide):
    src = read_json('orig.json')
    order = [n for n, *_ in guide['bind']]
    assert len(src) == 28 and set(order[:28]) == set(src)
    assert len(order) == len(set(order)) <= 255
    cuffs = {'Cuff_' + s for s in ('fl', 'fr', 'bl', 'br')}
    assert cuffs <= set(order)
    extra = {n: np.array(p)*100 - [0, ORIGIN, 0] for n, *p in guide['bind']
             if n not in src and n not in cuffs}
    parents = guide['parents']
    done, declarations, sequence = set(src), [], []
    while extra:
        ready = [n for n in extra if parents[n] in done]
        assert ready, 'Unresolved parents: ' + ', '.join(extra)
        for n in ready:
            pos = ','.join('%.7f' % val for val in extra.pop(n))
            declarations.append(f' {n}={{"{parents[n]}",{pos}}},')
            done.add(n)
            sequence.append(n)
    def literal(names):
        return '{' + ','.join(json.dumps(n) for n in names) + '}'
    return ('local spec={\n' + '\n'.join(declarations) + '\n}\n'
            'local createOrder=' + literal(sequence) + '\nlocal order=' + literal(order) + '\n')


def verify_skin(guide, update):
    path = D / 'Skin.luau'
    src = path.read_text(encoding='utf-8-sig')
    assert src.count(BEGIN) == src.count(END) == 1
    prefix, rest = src.split(BEGIN)
    block, suffix = rest.split(END)
    desired = meta(guide)
    assert 'rbxassetid://' + MESH_ID in src
    assert f'local vertexCount={N}' in src
    assert f'local precision={RESOLUTION}' in src
    if block != desired:
        assert update, 'Stale bind declarations. Run with --metadata.'
        path.write_text(prefix + BEGIN + desired + END + suffix, encoding='utf-8', newline='\n')


def pack(W, tags, bones):
    assert W.shape == (N, bones) and np.isfinite(W).all()
    assert W.min() >= 0 and (W > 0).sum(axis=1).max() <= 4
    assert np.max(np.abs(W.sum(axis=1)-1)) < 1e-6
    cols = np.argsort(-W, axis=1, kind='stable')[:, :4]
    q = np.rint(np.take_along_axis(W, cols, axis=1)*255).astype(int)
    q[:, 0] += 255 - q.sum(axis=1)
    assert q.min() >= 0 and q.max() <= 255 and (q.sum(axis=1) == 255).all()
    raw = b''.join(ROW.pack(*tag, *[v for j, byte in zip(indices, weights) for v in (j+1, byte)])
                   for tag, indices, weights in zip(tags, cols, q))
    assert len(raw) == N * 14
    decoded = np.array(list(ROW.iter_unpack(raw)))
    assert np.array_equal(decoded[:, :3], tags)
    assert np.array_equal(decoded[:, 3::2], cols+1)
    assert np.array_equal(decoded[:, 4::2], q)
    reconstructed = np.zeros_like(W, dtype=float)
    np.put_along_axis(reconstructed, decoded[:, 3::2]-1, decoded[:, 4::2]/255., axis=1)
    err = np.max(np.abs(reconstructed-W))
    assert err < .004
    print(f'{N} rows, {bones} joints, all byte sums 255, largest weight change {err:.8g}')
    return raw


def compress(raw):
    lib = ct.CDLL(r'C:\Program Files\Git\ucrt64\bin\libzstd.dll')
    dest = ct.create_string_buffer(len(raw)*2)
    size = lib.ZSTD_compress(dest, len(dest), raw, len(raw), 12)
    assert 0 < size < len(dest)
    encoded = base64.b64encode(dest.raw[:size])
    packed = base64.b64decode(encoded, validate=True)
    check = ct.create_string_buffer(len(raw))
    assert lib.ZSTD_decompress(check, len(check), packed, len(packed)) == len(raw)
    assert check.raw == raw
    return encoded


def build():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--metadata', action='store_true')
    options = cli.parse_args()
    tags = verify_geometry()
    print(f'{N} distinct position tags and {FACES} original faces verified')
    guide = read_json('guide.json')
    verify_skin(guide, options.metadata)
    raw = pack(np.load(D / 'weights.npy'), tags, len(guide['bind']))
    encoded = compress(raw)
    (D / 'z_Coat.txt').write_bytes(encoded)
    print(f'{len(raw)} decoded bytes, {len(encoded)} Base64 characters')


if __name__ == '__main__':
    build()
