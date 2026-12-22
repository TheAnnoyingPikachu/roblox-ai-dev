import sys,subprocess,os
from pathlib import Path
def go(keys):
 for i in range(0,len(keys),4):
  group=keys[i:i+4]
  subprocess.run([sys.executable,"work/atlas/prep.py","--smooth"]+group,check=True)
  subprocess.run([r'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe','-b','-t','5','--factory-startup','--disable-autoexec','--python-exit-code','12','-P','work/atlas/produce.py','--','--reuse']+group,check=True)
go(sys.argv[1:])
