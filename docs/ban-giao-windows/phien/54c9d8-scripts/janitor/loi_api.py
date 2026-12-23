# loi_api.py <0|1>: hai nửa, chạy cả hai. Cần REPO_DIR=<bản checkout>.
# mỗi lời gọi thứ k của janitor lần 1 lỗi (500, hoặc làm xong mới 502); rồi chạy janitor hai lần nữa, không lỗi
import subprocess,os,json,tempfile
from concurrent.futures import ThreadPoolExecutor
R=tempfile.mkdtemp(); os.makedirs(R+'/ebin',exist_ok=True); os.makedirs(R+'/tmp',exist_ok=True)
open(R+'/ebin/gh','w').write('''#!/usr/bin/env bash
T="$FAKE_GH_STATE"; n=$(cat "$T/n" 2>/dev/null || echo 0); echo $((n+1)) >"$T/n"
if [[ "$n" == "${K:-x}" ]]; then echo "$*" >"$T/failed_call"; [[ $LOST == 0 ]] || "$FIX/gh" "$@" >/dev/null 2>&1; echo "gh: Bad (HTTP 502)" >&2; exit 1; fi
exec "$FIX/gh" "$@"
'''); os.chmod(R+'/ebin/gh',0o755)
VER={'moi':os.path.abspath(os.environ['REPO_DIR'])}
START=['ai:running','ai:plan','','ai:plan ai:done','ai:plan ai:failed','ai:done','ai:done ai:running']
def go(a):
    v,lock,st,k,lost=a; T=tempfile.mkdtemp(dir=R+'/tmp')
    for d in 'refs commits perms labels comments runs files pulls'.split(): os.makedirs(f'{T}/{d}',exist_ok=True)
    w=lambda p,s: open(f'{T}/{p}','w').write(s); w('open_issues','7\n'); w('labels/7',''.join(x+'\n' for x in st.split()))
    if lock:
        w('commits/clock',json.dumps(dict(sha='clock',tree=dict(sha='t'),message=json.dumps(dict(run_id='111',issue=7,mode='plan',started_at=9000,ttl=3000))))); w('refs/locks_ai','clock\n'); w('runs/111','completed\n')
    e=dict(os.environ,FIX=VER['moi']+'/tests/ai/fixtures',FAKE_GH_STATE=T,REPO='o/r',NOW='10000',GH_TOKEN='x',LOST=str(lost),K=str(k),JANITOR_RECHECK_SECONDS='0'); e['PATH']=R+'/ebin:'+e['PATH']
    rc=[]
    for i in range(3):
        if i: e['K']='x'
        rc.append(subprocess.run(['bash',VER[v]+'/scripts/ai/janitor.sh'],env=e,capture_output=True).returncode)
    lab=sorted(set(open(T+'/labels/7').read().split())); c=('\n'+open(T+'/comments/7').read()).count('\njanitor:') if os.path.exists(T+'/comments/7') else 0
    f=open(T+'/failed_call').read().strip()[:70] if os.path.exists(T+'/failed_call') else None
    import shutil; lk=os.path.exists(T+'/refs/locks_ai'); shutil.rmtree(T)
    want=['ai:done'] if st in('ai:done','ai:done ai:running') else ['ai:failed']
    bad=[]
    if lab!=want: bad.append('nhãn '+(','.join(lab) or '(trống)'))
    if c>1: bad.append(f'comment {c} lần')
    if c==0 and want==['ai:failed']: bad.append('không comment')
    if lk: bad.append('còn khoá')
    return a,f,rc,bad
J=[(v,l,s,k,o) for v in VER for l in(1,0) for s in(START if l else ['ai:running','ai:done ai:running']) for k in range(24) for o in(0,1)]
import sys; J=J[int(sys.argv[1])::2]
res=[r for r in ThreadPoolExecutor(5).map(go,J) if r[1]]
for v in VER:
  for l in(1,0):
    x=[r for r in res if r[0][0]==v and r[0][1]==l]; b=[r for r in x if r[3]]
    print('==',v,'khoá mồ côi' if l else 'không khoá',len(x),'ca lỗi; sai',len(b))
    for r in b: 
        if v=='moi': print('  ',r[0][2] or '(trống)','|','đã làm, 502' if r[0][4] else 'chưa làm',r[1],r[2],r[3])
