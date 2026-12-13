"""Rebuild the move clips, build the app, and copy it to the watch (if plugged in). No tokens needed.

python tools/build_install.py [--no-media] [--no-copy]
"""
import os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOME = os.path.expanduser("~")
DIRS = [os.path.join(HOME, "Videos", "Fitness for Life"), os.path.join(HOME, "Videos", "Yoga")]
SDK = os.path.join(HOME, "AppData", "Roaming", "Garmin", "ConnectIQ", "Sdks")
JDK = r"C:\Program Files\Microsoft\jdk-17.0.21.21-hotspot\bin"
PRG = os.path.join(ROOT, "bin", "LiftCoach-instinct3amoled45mm.prg")


def main():
    args = sys.argv[1:]
    if "--no-media" not in args:
        cmd = [sys.executable, os.path.join(ROOT, "tools", "make_media.py")]
        for d in DIRS:
            cmd += ["--dir", d]
        subprocess.run(cmd, check=True, cwd=ROOT)
    sdk = sorted(d for d in os.listdir(SDK) if "9.3.0" in d)[-1]
    env = dict(os.environ, PATH=JDK + os.pathsep + os.path.join(SDK, sdk, "bin") + os.pathsep + os.environ["PATH"],
               _JAVA_OPTIONS="-Xmx3g")
    subprocess.run(["monkeyc.bat", "-f", "monkey.jungle", "-d", "instinct3amoled45mm", "-o", PRG,
                    "-y", "developer_key.der"], check=True, cwd=ROOT, env=env, shell=True)
    print("built:", PRG, f"{os.path.getsize(PRG) / 1e6:.1f} MB")
    if "--no-copy" in args:
        return
    tmp = os.path.join(os.environ.get("TEMP", ROOT), "LiftCoach.prg")
    shutil.copy(PRG, tmp)
    ps = (r"$sh=New-Object -ComObject Shell.Application; $w=$sh.Namespace(17).Items()|?{$_.Name -like 'Instinct*'};"
          r"if(-not $w){'watch not connected - plug it in and run again'; exit 0};"
          r"$g=($w.GetFolder.Items()|select -First 1).GetFolder.Items()|?{$_.Name -eq 'GARMIN'};"
          r"$a=$g.GetFolder.Items()|?{$_.Name -eq 'Apps'}; $a.GetFolder.CopyHere('" + tmp + r"', 0x14); Start-Sleep 25;"
          r"'copied to the watch: unplug it to install'")
    print(subprocess.run(["powershell", "-NoProfile", "-Command", ps], capture_output=True, text=True).stdout.strip())


if __name__ == "__main__":
    main()
