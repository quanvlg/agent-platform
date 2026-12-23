# lich.py <kịch bản 0-5> <số lịch lấy mẫu, 0 là tất cả> <số luồng> <số vị trí chen>
# Chen bước của tác nhân khác vào trước lời gọi API thứ k của janitor, rồi so nhãn cuối.
# 0 finalize chạy dở | 1 run mới, không khoá | 2 run mới, khoá mồ côi | 3, 4 như 2, 1 nhưng gate bốn bước | 5 finalize chạy lại
# Cần: REPO_DIR=<bản checkout>. Ca sai được in ra và ghi vào res<k>.json ở thư mục hiện tại.
import subprocess,os,sys,itertools,tempfile,collections,json
from concurrent.futures import ThreadPoolExecutor
H=os.path.dirname(os.path.abspath(__file__)); R=tempfile.mkdtemp()
VER={'moi':os.path.abspath(os.environ['REPO_DIR'])}
def run(a):
    ver,scen,sched=a
    T=tempfile.mkdtemp(dir=R+'/tmp')
    for d in 'refs commits perms labels comments runs files pulls'.split(): os.makedirs(f'{T}/{d}',exist_ok=True)
    w=lambda p,s: open(f'{T}/{p}','w').write(s)
    w('open_issues','7\n'); w('labels/7','ai:running\n'); w('runs/222','in_progress\n')
    kind,lock,status=scen
    if lock:
        w('commits/clock',json.dumps(dict(sha='clock',tree=dict(sha='t'),message=json.dumps(dict(run_id='111',issue=7,mode='plan',started_at=9000,ttl=3000)))))
        w('refs/locks_ai','clock\n'); w('runs/111',status+'\n')
    e=dict(os.environ,RACE=H,FIX=VER['moi']+'/tests/ai/fixtures',FAKE_GH_STATE=T,REPO='o/r',NOW='10000',KIND=kind,SCHED=' '.join(map(str,sched)),GH_TOKEN='x')
    e['PATH']=H+'/bin:'+e['PATH']
    p=subprocess.run(['bash',f'{VER[ver]}/scripts/ai/janitor.sh'],env=e,capture_output=True,text=True)
    n=int(open(T+'/n').read())
    subprocess.run(['bash',H+'/step.sh','999'],env=e)
    lab=','.join(sorted(open(T+'/labels/7').read().split()))
    c=os.path.exists(T+'/comments/7'); busy=os.path.exists(T+'/busy')
    lk=open(T+'/refs/locks_ai').read().strip() if os.path.exists(T+'/refs/locks_ai') else '-'
    if kind=='X': ok= lab in('ai:done','ai:failed')
    elif kind=='F': ok= lab=='ai:done' and not c
    else: ok = (busy and lab in('ai:failed','ai:failed,ai:failed') and c) or (set(lab.split(','))=={'ai:running'} and lk=='moi')
    calls=open(T+'/calls').read().split('\n')
    import shutil; shutil.rmtree(T)
    return ver,scen,sched,n,ok,lab,c,busy,p.returncode,calls
os.makedirs(R+'/tmp',exist_ok=True)
sc=[('F',1,'in_progress'),('R',0,''),('R',1,'completed'),('G',1,'completed'),('G',0,''),('X',1,'completed')]
import random,time,shutil
K,N=int(sys.argv[1]),int(sys.argv[2]); sc=[sc[K]]; W=int(sys.argv[3])
al=list(itertools.combinations_with_replacement(range(0,int(sys.argv[4])),4 if sc[0][0]=='G' else 3))
random.seed(1); pick=al if N==0 else random.sample(al,min(N,len(al)))
jobs=[('moi',sc[0],x) for x in pick]; t0=time.time()
with ThreadPoolExecutor(W) as ex: res=list(ex.map(run,jobs))
print('giây',round(time.time()-t0),'trong',len(al),'lịch')
json.dump(res,open(f'res{K}.json','w'))
for v in('moi',):
  for s in sc:
    r=[x for x in res if x[0]==v and x[1]==s]; bad=[x for x in r if not x[4]]
    print(v,s,'tổng',len(r),'sai',len(bad),'gọi max',max(x[3] for x in r),dict(collections.Counter((x[5],'cmt' if x[6] else '',x[8]) for x in bad)))
    if s[0] in'GX' and bad: print('   vd',[(x[2],x[5]) for x in bad[:6]])
