import os,sys,subprocess,json,time
from pathlib import Path
D=Path("work/atelier")
args=sys.argv[1:]
log=args[0];targets=args[1:]
for off in range(0,len(targets),3):
 chunk=targets[off:off+3]
 code=[r'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe','-b','-t','3','--factory-startup','--disable-autoexec','--python-exit-code','12','-P','work/atelier/bake.py','--']
 subprocess.run(code+chunk)
