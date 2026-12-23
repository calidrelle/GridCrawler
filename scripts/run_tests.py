"""Lance les tests automatisés de GridCrawler dans LÖVE (session de test).

Usage :
    python scripts/run_tests.py                       # tous les tests
    python scripts/run_tests.py --filter=pathfinder   # seulement les tests dont le nom contient ce texte
    python scripts/run_tests.py --update-snapshots    # réécrit les références de tests/snapshots/

Code de sortie : 0 si tout passe, 1 si un test échoue, 3 si une erreur Lua
arrête le lancement, 2 si LÖVE ne répond plus (délai dépassé).
Voir CLAUDE.md, section « Tests automatisés ».
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOVEC = os.environ.get("LOVEC", r"C:\Program Files\LOVE\lovec.exe")
TIMEOUT = 300


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    env = dict(os.environ, GRIDCRAWLER_TEST="1")
    # sans fenêtre console : sinon c'est elle qui prend le premier plan
    flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
    proc = subprocess.Popen([LOVEC, ".", "--test"] + sys.argv[1:], cwd=ROOT, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, creationflags=flags)
    try:
        out, _ = proc.communicate(timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        proc.kill()
        out, _ = proc.communicate()
        sys.stdout.write(out.decode("utf-8", "replace"))
        print(f"[test] LÖVE ne répond plus après {TIMEOUT} s : processus arrêté")
        return 2
    sys.stdout.write(out.decode("utf-8", "replace"))
    return proc.returncode


if __name__ == "__main__":
    sys.exit(main())
