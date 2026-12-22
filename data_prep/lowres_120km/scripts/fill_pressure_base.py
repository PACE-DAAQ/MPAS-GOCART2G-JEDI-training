"""Fill pressure_base in the 120 km template by nearest-neighbour from the
r6 60 km background (the 120 km init file has no pressure_base). JEDI
interpolates pressure_p horizontally on model levels, so doing the same
for pressure_base keeps total pressure = horizontally interpolated pressure."""
import netCDF4 as nc, numpy as np
from scipy.spatial import cKDTree
bg  = '/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/bg/bg.2024-07-22_18.00.00.nc'
inv60 = '/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/invariant.163842.nc'
inv120 = '/glade/campaign/ncar/nmmm0081/Data/MPASJEDI_TUTORIAL_202509_NCAR/MPAS_namelist_stream_physics_files/x1.40962.invariant.nc'
def xyz(f):
    with nc.Dataset(f) as d:
        lat, lon = d['latCell'][:], d['lonCell'][:]
    return np.c_[np.cos(lat)*np.cos(lon), np.cos(lat)*np.sin(lon), np.sin(lat)]
_, idx = cKDTree(xyz(inv60)).query(xyz(inv120))
with nc.Dataset(bg) as d:
    pb = d['pressure_base'][0]          # (nCells, nVertLevels)
with nc.Dataset('templateFields.40962.nc', 'a') as t:
    t['pressure_base'][0] = pb[idx]
print('pressure_base filled: min/max', pb[idx].min(), pb[idx].max())
