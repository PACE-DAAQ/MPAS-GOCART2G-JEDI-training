"""Build templateFields.40962.nc: same variable list as r6's 60 km template,
on the 120 km mesh. Values come from the 120 km init file where it has the
variable (static/land fields matter most), zeros otherwise (aerosols etc.)."""
import netCDF4 as nc, numpy as np, sys
t60 = '/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/templateFields.163842.2024-07-22_18.00.00.nc'
i120 = '/glade/campaign/ncar/nmmm0081/Data/MPAS-Workflow/pandac/120kmMeshGFS/MPAS_IC_NEW/x1.40962.init.2018-04-29_06.00.00.nc'
out = sys.argv[1] if len(sys.argv) > 1 else 'templateFields.40962.nc'
a, b = nc.Dataset(t60), nc.Dataset(i120)
o = nc.Dataset(out, 'w', format='NETCDF3_64BIT_DATA')   # CDF5, as the streams use io_type pnetcdf,cdf5
for d, v in a.dimensions.items():
    n = None if v.isunlimited() else len(b.dimensions[d]) if d in b.dimensions else len(v)
    o.createDimension(d, n)
for k in a.ncattrs():
    o.setncattr(k, a.getncattr(k))
for k in ('mesh_spec', 'config_dt'):
    if k in b.ncattrs(): o.setncattr(k, b.getncattr(k))
src = {'copy': [], 'zero': []}
for name, v in a.variables.items():
    w = o.createVariable(name, v.dtype, v.dimensions)
    w.setncatts({k: v.getncattr(k) for k in v.ncattrs()})
    shape = tuple(len(o.dimensions[d]) if not o.dimensions[d].isunlimited() else 1 for d in v.dimensions)
    if name == 'xtime':
        w[:] = a.variables['xtime'][:]; src['copy'].append(name)
    elif name in b.variables and b.variables[name].dimensions == v.dimensions:
        w[:] = b.variables[name][:]; src['copy'].append(name)
    elif name == 'xtime':
        w[:] = a.variables['xtime'][:]; src['copy'].append(name)
    else:
        w[:] = np.zeros(shape, v.dtype); src['zero'].append(name)
o.close()
print('copied from 120 km init:', len(src['copy'])); print('zero-filled:', src['zero'])
