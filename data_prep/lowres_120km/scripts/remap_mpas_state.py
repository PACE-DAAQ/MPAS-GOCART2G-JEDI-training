#!/usr/bin/env python
"""Remap an MPAS state file (e.g. mpasout/bg) from one mesh to another using
ESMF weights made from MPAS-Tools mpas2esmf meshes.

  remap_mpas_state.py <weights.nc> <src_state.nc> <dst_grid_or_invariant.nc> <out.nc>

* Every (.., nCells, ..) real field goes through the sparse weights
  (first-order conservative weights keep aerosol mass when coarsening).
* Flag fields (xland, seaice, xice, snowc) are rounded back to 0/1 (xland 1/2).
* 'ter' is taken from the destination mesh file when present.
* Edge normal wind u is rebuilt at destination edges from the remapped
  cell-centre winds (uReconstructZonal/Meridional): average of the two cells
  sharing the edge, projected onto the edge normal (angleEdge).
* Remapping is horizontal on model levels; no vertical adjustment for the
  different terrain of the two meshes.
"""
import sys
import numpy as np
import netCDF4 as nc
from scipy.sparse import csr_matrix

wfile, src, dstmesh, out = sys.argv[1:5]

with nc.Dataset(wfile) as m:
    W = csr_matrix((m['S'][:], (m['row'][:] - 1, m['col'][:] - 1)),
                   shape=(len(m.dimensions['n_b']), len(m.dimensions['n_a'])))

with nc.Dataset(dstmesh) as g:
    nCells, nEdges = len(g.dimensions['nCells']), len(g.dimensions['nEdges'])
    coe = g['cellsOnEdge'][:] - 1          # (nEdges, 2)
    ang = g['angleEdge'][:]
    ter_dst = g['ter'][:] if 'ter' in g.variables else None

FLAGS01 = {'seaice', 'xice', 'snowc'}
FLAG12 = {'xland'}

s = nc.Dataset(src)
o = nc.Dataset(out, 'w', format='NETCDF3_64BIT_DATA')
for d, v in s.dimensions.items():
    n = {'nCells': nCells, 'nEdges': nEdges}.get(d, len(v))
    o.createDimension(d, None if v.isunlimited() else n)
o.setncatts({k: s.getncattr(k) for k in s.ncattrs()})

def remap_cells(a, cax):
    """apply W along the nCells axis of array a"""
    a = np.moveaxis(np.asarray(a, dtype=np.float64), cax, 0)
    sh = a.shape
    r = W @ a.reshape(sh[0], -1)
    return np.moveaxis(r.reshape((W.shape[0],) + sh[1:]), 0, cax)

uz = um = None
for name, v in s.variables.items():
    w = o.createVariable(name, v.dtype, v.dimensions)
    w.setncatts({k: v.getncattr(k) for k in v.ncattrs()})
    dims = v.dimensions
    if 'nCells' in dims and v.dtype.kind == 'f':
        if name == 'ter' and ter_dst is not None:
            w[:] = ter_dst
            continue
        r = remap_cells(v[:], dims.index('nCells'))
        if name in FLAGS01:
            r = (r >= 0.5).astype(r.dtype)
        elif name in FLAG12:
            r = np.where(r >= 1.5, 2.0, 1.0)
        w[:] = r.astype(v.dtype)
        if name == 'uReconstructZonal':
            uz = r
        if name == 'uReconstructMeridional':
            um = r
    elif 'nEdges' in dims:
        pass                                 # filled after the loop
    else:
        w[:] = v[:]

if 'u' in s.variables:
    assert uz is not None and um is not None, 'need uReconstruct* to rebuild u'
    ue = 0.5 * (uz[:, coe[:, 0], :] + uz[:, coe[:, 1], :])
    ve = 0.5 * (um[:, coe[:, 0], :] + um[:, coe[:, 1], :])
    o['u'][:] = (ue * np.cos(ang)[None, :, None] + ve * np.sin(ang)[None, :, None]).astype('f4')

o.close()
s.close()
print('wrote', out)
