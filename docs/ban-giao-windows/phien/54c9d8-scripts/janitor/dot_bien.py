# dot_bien.py <từ> <đến>, đủ bộ là 0 35. Số 0 là bản gốc, phải XANH. Cần REPO_DIR=<bản checkout>.
# mỗi đột biến: bản chép riêng, chạy janitor.bats + gate.bats; phải đỏ
import subprocess,shutil,os,sys,time,tempfile
from concurrent.futures import ThreadPoolExecutor
W=os.path.abspath(os.environ['REPO_DIR']); D=tempfile.mkdtemp()

M=[
('gốc','',''),
('finished: luôn sai','sort -u | wc -l)" -eq 1 ]]; }','sort -u | wc -l)" -eq 9 ]]; }'),
('finished: >=1','sort -u | wc -l)" -eq 1','sort -u | wc -l)" -ge 1'),
('404/410 -> lỗi','404|410) return 4','404) return 4'),
('drop: 4 là lỗi','(( rc == 0 || rc == 4 )) && return 0\n  echo "::error::Không gỡ','(( rc == 0 )) && return 0\n  echo "::error::Không gỡ'),
('mark_stuck bỏ finished','if finished "$2"; then','if false; then'),
('mark_stuck bỏ gỡ done','      drop "$1" ai:done || errors=$((errors + 1))\n',''),
('run_state: mọi lỗi là gone','[[ "$(api_status)" == 404 ]] || return 1\n  echo gone','echo gone'),
('run_state: bỏ attempt','\\(.status) \\(.run_attempt)','\\(.status) 1'),
('still: bỏ so sha','[[ "$(jq -r .sha <<<"$now_info")" == "$sha" ]] || return 4\n','true\n'),
('still: bỏ so state','[[ "$now_state" == "$state" ]] || return 4','true'),
('still: lỗi run bỏ qua','now_state="$(run_state "$run_id")" || return 1','now_state="$(run_state "$run_id")" || return 0'),
('still lần 1 bỏ','  still_orphan || return $?\n  if [[ -n "$only_running"','  if [[ -n "$only_running"'),
('still lần 2 bỏ','  still_orphan || return $?\n  if has','  if has'),
('marker: bỏ lọc bot',' | select(.user.type == "Bot")',''),
('marker: không tìm','if grep -qF "$marker" <<<"$bodies"; then return 0; fi',''),
('orphan bỏ finished','if finished "$labels"; then\n    if has','if false; then\n    if has'),
('orphan bỏ only_running','      only_running=1\n','      :\n'),
('orphan bỏ xét trigger','elif ! has "$labels" "$trigger"; then','else'),
('comment lỗi vẫn đi tiếp','  (( rc == 0 )) || overdue || return 1\n',''),
('comment lỗi quá TTL thì dừng','(( rc == 0 )) || overdue || return 1','(( rc == 0 )) || return 1'),
('add lỗi bỏ qua','  label_add "$issue" ai:failed || return 1','  label_add "$issue" ai:failed || true'),
('bỏ gỡ trigger','  if has "$labels" "$trigger"; then drop "$issue" "$trigger" || return 1; fi\n',''),
('bỏ gỡ done','  if has "$labels" ai:done; then drop "$issue" ai:done || return 1; fi\n',''),
('trigger gỡ trước add','  label_add "$issue" ai:failed || return 1\n  if has "$labels" "$trigger"; then drop "$issue" "$trigger" || return 1; fi\n','  if has "$labels" "$trigger"; then drop "$issue" "$trigger" || return 1; fi\n  label_add "$issue" ai:failed || return 1\n'),
('rc cuối luôn 0','  return "$rc"\n}\n\noverdue','  return 0\n}\n\noverdue'),
('clean: 4 vẫn nhả','    echo "Khoá hoặc run vừa đổi, để lần sau"\n    return\n','    echo "Khoá hoặc run vừa đổi, để lần sau"\n'),
('clean: lỗi mà không giữ khoá','    if ! overdue; then','    if false; then'),
('clean: giữ khoá mãi','    if ! overdue; then','    if true; then'),
('clean: không tính lỗi nhãn','elif (( rc != 0 )); then\n    errors=$((errors + 1))','elif (( rc != 0 )); then\n    :'),
('clean: bỏ skip_issue','  skip_issue="$issue"\n  rc=0','  rc=0'),
('clean: xoá lỗi không báo','để lần sau" >&2\n    errors=$((errors + 1))\n  fi\n}','để lần sau" >&2\n  fi\n}'),
('vòng: không xét issue của khoá','[[ "$(jq -r .issue <<<"$info")" != "$n" ]] || continue','true'),
('vòng: lỗi khoá đi tiếp','để lần sau" >&2\n    errors=$((errors + 1))\n    break','để lần sau" >&2\n    errors=$((errors + 1))'),
('vòng: bỏ đọc lại nhãn','  has "$labels" ai:running || continue\n',''),
]
src=open(W+'/scripts/ai/janitor.sh').read()
def go(a):
    i,(n,x,y)=a; d=f'{D}/{i}'
    os.makedirs(d+'/tests'); shutil.copytree(W+'/scripts',d+'/scripts'); shutil.copytree(W+'/tests/ai',d+'/tests/ai')
    if x:
        c=src.count(x)
        if c!=1: return n,f'MẪU KHỚP {c}',''
        p=d+'/scripts/ai/janitor.sh'; open(p,'w').write(src.replace(x,y))
    p=subprocess.run(['npx','--yes','bats@1.13.0','--abort','tests/ai/janitor.bats','tests/ai/gate.bats'],cwd=d,env=dict(os.environ,LC_ALL='C'),capture_output=True,text=True)
    f=[l[7:90] for l in p.stdout.split('\n') if l.startswith('not ok')]
    return n,'XANH' if p.returncode==0 else f'đỏ {len(f)}',f[0] if f else p.stdout[-200:]+p.stderr[-200:]
a,b=map(int,sys.argv[1:3]); t=time.time()
with ThreadPoolExecutor(8) as ex:
    for r in ex.map(go,list(enumerate(M))[a:b]): print(*r,sep=' | ',flush=True)
print('giây',round(time.time()-t))
