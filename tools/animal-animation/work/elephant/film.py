from pathlib import Path
import imageio_ffmpeg as ff,subprocess
dest='outputs/Elephant_Motion.mp4'
src=Path('work/elephant/motion')
assert all((src/f'{i:04}.png').stat().st_size>5000 for i in range(1,1304))
exe=ff.get_ffmpeg_exe()
subprocess.run([exe,'-loglevel','error','-y','-framerate','24','-start_number','1','-i',str(src/'%04d.png'),'-pix_fmt','yuv420p','-vcodec','libx264','-threads','4','-crf','15','-movflags','+faststart',dest],check=True)
n,t=ff.count_frames_and_secs(dest)
print(n,t,Path(dest).stat().st_size)
assert n==1303
