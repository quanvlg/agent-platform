"""Thử ký tự không nhìn thấy với check_patch.sh thật. Dùng: hunt.py <check_patch.sh> <thư mục mới>"""
import os
import subprocess
import sys

check, base = sys.argv[1:]
os.makedirs(base)
env = {**os.environ, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1",
       "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@e", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@e"}


def git(repo, *args):
    return subprocess.run(["git", "-C", repo, *args], env=env, check=True, capture_output=True).stdout


repo = base + "/repo"
os.makedirs(repo + "/src")
with open(repo + "/src/app.ts", "w") as f:
    f.write("export const a = 1;\n")
git(repo, "init", "-q")
git(repo, "add", "-A")
git(repo, "commit", "-qm", "b")
for cp in [0xAD, 0x34F, 0x61C, 0x115F, 0x1160, 0x17B4, 0x180B, 0x180E, 0x200B, 0x3164, 0xFE00, 0xFE0D,
           0xFE0F, 0xFFA0, 0xFFF9, 0x1BCA0, 0x1D173, 0xE0101, 0x85, 0x0B, 0x0C, 0x1B]:
    work = "%s/w%X" % (base, cp)
    git(base, "clone", "-q", repo, work)
    with open(work + "/src/x.ts", "w", encoding="utf-8") as f:
        f.write("const a%c = 1;\n" % cp)
    git(work, "add", "-A")
    patch = "%s/p%X" % (base, cp)
    with open(patch, "wb") as f:
        f.write(git(work, "diff", "--cached", "--binary", "HEAD"))
    r = subprocess.run(["bash", check, "build", "4", "S", patch, repo], env=env, capture_output=True, text=True)
    print("U+%04X" % cp, r.returncode, r.stderr.strip()[:90])
