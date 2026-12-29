"""Add the GOCART2G static invariant fields (Registry.xml invariant stream,
DO_GOCART2G block) to a destination-mesh invariant file by remapping them
from a source-mesh invariant with ESMF weights.
  add_gocart2g_invariant.py <weights.nc> <src_invariant.nc> <dst_invariant.nc> <out.nc>"""
import sys, shutil, numpy as np, netCDF4 as nc
from scipy.sparse import csr_matrix
wfile, src, dst, out = sys.argv[1:5]
VARS = ['erod', 'clayfrac', 'sandfrac', 'dms_gocart2G_clim', 'h2o2_gocart2G_clim', 'oh_gocart2G_clim',
        'no3_gocart2G_clim', 'pres_gocart2G_clim', 'dpres_gocart2G_clim', 'ptrop_gocart2G_clim']
with nc.Dataset(wfile) as m:
    W = csr_matrix((m['S'][:], (m['row'][:] - 1, m['col'][:] - 1)),
                   shape=(len(m.dimensions['n_b']), len(m.dimensions['n_a'])))
shutil.copyfile(dst, out)
s = nc.Dataset(src); o = nc.Dataset(out, 'a')
for v in VARS:
    for d in s[v].dimensions:
        if d not in o.dimensions:
            o.createDimension(d, len(s.dimensions[d]))
    a = np.asarray(s[v][:], dtype=np.float64)
    ax = s[v].dimensions.index('nCells'); a = np.moveaxis(a, ax, 0); sh = a.shape
    r = np.moveaxis((W @ a.reshape(sh[0], -1)).reshape((W.shape[0],) + sh[1:]), 0, ax)
    w = o.createVariable(v, s[v].dtype, s[v].dimensions)
    w.setncatts({k: s[v].getncattr(k) for k in s[v].ncattrs()})
    w[:] = r.astype(s[v].dtype)
    print(f'{v:22s} {str(s[v].dimensions):40s} 60km mean {a.mean():.4g}  120km mean {r.mean():.4g}')
o.close(); s.close()
