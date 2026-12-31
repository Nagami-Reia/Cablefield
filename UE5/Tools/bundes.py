"""Check out the repository's development-only kernel without changing its ZIP."""
import hashlib,sys,subprocess,zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
folder='BUNDES-v0.6-alpha.1'
dest=root/'Saved'/'BUNDES'/folder
with zipfile.ZipFile(root.parent/(folder+'.zip')) as z:
    manifest=z.read(folder+'/MANIFEST-SHA256.txt').decode().splitlines()
    for line in manifest:
        sha,rel=line.split('  ',1)
        p=Path(rel)
        if p.is_absolute() or '..' in p.parts: raise ValueError(rel)
        data=z.read(folder+'/'+p.as_posix())
        if hashlib.sha256(data).hexdigest()!=sha: raise ValueError(rel)
        # Win32 merges RUNTIME and runtime. Create lower-case Python packages first.
        out=dest/p
        if sys.platform=='win32' and p.parts[0] in ('RUNTIME','EXPERIMENTS'):
            out=dest/p.parts[0].lower()/Path(*p.parts[1:])
        out.parent.mkdir(exist_ok=True,parents=True)
        if out.exists() and out.read_bytes()!=data: raise FileExistsError(out)
        out.write_bytes(data)
print('Verified',len(manifest))
subprocess.run([sys.executable,'-m','unittest','discover','-s','tests'],cwd=dest,check=True)
subprocess.run([sys.executable,'experiments/compare.py'],cwd=dest,check=True,stdout=subprocess.DEVNULL)
sys.path.insert(0,str(dest))
from runtime import Kernel,Budget,Task
parts={'core':'Simulation.cpp','systems':'Systems.cpp','presentation':'Classroom.cpp','qa':'Tests'}
k=Kernel(Budget({'tasks':len(parts)}),list(parts.values()))
for name,path in parts.items():
    k.add(Task(name,name,'Validate '+path,[path],['Cablefield automation'],'tests passed',{'tasks':1},
        deps=['core','systems','presentation'] if name=='qa' else []))
print('Eligible work packages:',k.ready())
k.checkpoint(dest.parent/'bootstrap.json')
