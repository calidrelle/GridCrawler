"""Capture d'écran d'une scène de GridCrawler, rendue par le vrai jeu (session de test).

Usage :
    python scripts/shot.py level:5:12                  # niveau 5, graine 12
    python scripts/shot.py torch level:3:7:nolight     # plusieurs scènes, une image chacune
    python scripts/shot.py boss --out=C:/chemin/dossier

Les scènes et leurs options sont décrites dans tests/shots.lua. Chaque image est
copiée dans le dossier --out (défaut : %TEMP%/gridcrawler-shots) ; son chemin est
affiché. Code de sortie : 0 si toutes les captures ont réussi.
"""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOVEC = os.environ.get("LOVEC", r"C:\Program Files\LOVE\lovec.exe")
TIMEOUT = 60


def shoot(scene, out_dir):
    env = dict(os.environ, GRIDCRAWLER_TEST="1")
    flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
    proc = subprocess.Popen([LOVEC, ".", "--shot=" + scene], cwd=ROOT, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, creationflags=flags)
    try:
        out, _ = proc.communicate(timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        proc.kill()
        out, _ = proc.communicate()
    text = out.decode("utf-8", "replace")
    m = re.search(r"^\[shot\] (.+?)\s*$", text, re.M)
    if proc.returncode != 0 or not m or not os.path.exists(m.group(1)):
        sys.stdout.write(text)
        print(f"[shot] échec de la capture « {scene} » (code {proc.returncode})")
        return False
    dest = os.path.join(out_dir, os.path.basename(m.group(1)))
    shutil.copyfile(m.group(1), dest)
    print(f"[shot] {scene} -> {os.path.abspath(dest)}")
    return True


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    out_dir = os.path.join(os.environ.get("TEMP", ROOT), "gridcrawler-shots")
    scenes = []
    for a in sys.argv[1:]:
        if a.startswith("--out="):
            out_dir = a[6:]
        else:
            scenes.append(a)
    if not scenes:
        print(__doc__)
        return 1
    os.makedirs(out_dir, exist_ok=True)
    ok = all([shoot(s, out_dir) for s in scenes])
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
