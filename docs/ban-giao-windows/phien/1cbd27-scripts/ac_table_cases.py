"""Chạy đúng đoạn Python lập bảng trong publish.sh trên các SPEC mẫu."""
import subprocess, sys, os
repo, out = sys.argv[1:]
os.makedirs(out)
sh = open(repo + "/scripts/ai/publish.sh", encoding="utf-8").read()
code = sh.split("\ntable='\n")[1].split("\n'\n")[0]
H = b"---\nid: 1\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: a\n"
cases = {
 "tiêu đề H2 trống": b"## \nXOA HET\n",
 "H2 chỉ có chú thích HTML": b"## <!-- x -->\nXOA HET\n",
 "H2 trong code fence": b"```\n## x\n```\nXOA HET\n",
 "H2 sau CR lẻ": b"b\r## \rXOA HET\n",
 "H2 giả trong chú thích HTML": b"<!--\n## x\n-->\nXOA HET\n",
 "CR lẻ rồi dòng thường": b"x\ry\nz\n",
 "U+2028": "- [ ] **AC2**: a\u2028XOA HET\n".encode(),
 "gạch đầu dòng khác": b"* XOA HET\n",
 "20000 dòng": b"x\n" * 20000,
 "AC lặp mục hai lần": b"\n## Khac\nq\n\n## Acceptance criteria\n- [ ] **AC2**: b\n",
}
for i, (name, body) in enumerate(cases.items()):
    p = "%s/%d.md" % (out, i)
    open(p, "wb").write(H + body)
    r = subprocess.run(["python3", "-I", "-B", "-c", code, repo + "/scripts/ci/acceptance_report.py", p], capture_output=True, text=True)
    print("==", name, "rc", r.returncode, r.stderr[-200:])
    print("\n".join(l[:170] for l in r.stdout.splitlines() if l and "---" not in l and "Nội dung" not in l))
