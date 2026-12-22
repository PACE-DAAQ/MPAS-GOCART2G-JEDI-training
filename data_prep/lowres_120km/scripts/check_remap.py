import netCDF4 as nc, numpy as np, sys
from scipy.spatial import cKDTree
src='/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/bg/bg.2024-07-22_18.00.00.nc'
inv60='/glade/derecho/scratch/syha/pandac/syha_r6_oci/CyclingDA/2024072218/invariant.163842.nc'
inv120='/glade/campaign/ncar/nmmm0081/Data/MPASJEDI_TUTORIAL_202509_NCAR/MPAS_namelist_stream_physics_files/x1.40962.invariant.nc'
dst='out/mpasout.2024-07-22_18.00.00.nc'
a,b=nc.Dataset(src),nc.Dataset(dst); ga,gb=nc.Dataset(inv60),nc.Dataset(inv120)
Aa,Ab=ga['areaCell'][:].astype('f8'),gb['areaCell'][:].astype('f8')
print(f"{'var':20s} {'mean60':>12s} {'mean120':>12s} {'rel.diff':>9s} {'max60':>10s} {'max120':>10s}")
for v in ['theta','qv','rho','pressure_p','surface_pressure','skintemp','t2m','qdust1','qdust3','qocphilic','qbcphilic','qso4','qseas1','qni1','totPM25']:
    x,y=a[v][0].astype('f8'),b[v][0].astype('f8')
    mx=(Aa[:,None]*x if x.ndim==2 else Aa*x).sum(0)/Aa.sum(); my=(Ab[:,None]*y if y.ndim==2 else Ab*y).sum(0)/Ab.sum()
    mx,my=np.mean(mx),np.mean(my)
    print(f"{v:20s} {mx:12.5g} {my:12.5g} {(my-mx)/mx:9.2e} {x.max():10.4g} {y.max():10.4g}")
# smoke plume, western Canada 50-65N, 130-100W, lowest 15 levels OC philic
def box(g):
    la,lo=np.degrees(g['latCell'][:]),np.degrees(g['lonCell'][:]); lo=np.where(lo>180,lo-360,lo)
    return (la>50)&(la<65)&(lo>-130)&(lo<-100)
for nm,f,g in [('60km',a,ga),('120km',b,gb)]:
    m=box(g); oc=f['qocphilic'][0][m,:15]
    print(nm,'W-Canada OCphilic lowest-15-lev max %.3g mean %.3g (kg/kg), ncells %d'%(oc.max(),oc.mean(),m.sum()))
# u: compare rebuilt 120 km u with 60 km u at nearest edge, same normal direction
def exyz(g):
    la,lo=g['latEdge'][:],g['lonEdge'][:]; return np.c_[np.cos(la)*np.cos(lo),np.cos(la)*np.sin(lo),np.sin(la)]
d,i=cKDTree(exyz(ga)).query(exyz(gb))
cosang=np.cos(gb['angleEdge'][:]-ga['angleEdge'][:][i])
ua=a['u'][0][i]*np.sign(cosang)[:,None]; ub=b['u'][0]
ok=np.abs(cosang)>0.95
r=np.corrcoef(ua[ok].ravel(),ub[ok].ravel())[0,1]
print('u: edges with near-parallel normal %d/%d, corr %.3f, rms diff %.2f m/s, rms u60 %.2f, rms u120 %.2f'%(ok.sum(),ok.size,r,np.sqrt(((ua[ok]-ub[ok])**2).mean()),np.sqrt((ua[ok]**2).mean()),np.sqrt((ub[ok]**2).mean())))
for v in ['xland','seaice','snowc']: print(v, np.unique(b[v][0]))
print('xtime', b''.join(b['xtime'][0]).decode().strip(), '| ter == invariant:', np.allclose(b['ter'][:],gb['ter'][:]))
