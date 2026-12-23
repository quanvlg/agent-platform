# 44 ca acceptance.sh với Vitest và pytest thật. Cần REPO_DIR, NODE_MODULES (có vitest), uv.
# ca44.py <scripts-ci-dir> <out.tsv> [chỉ ca chứa chuỗi]
import os,re,shutil,subprocess,sys
NM=os.path.abspath(os.environ['NODE_MODULES']); W=os.path.abspath(os.environ['REPO_DIR'])
sc,out=sys.argv[1:3]; flt=sys.argv[3] if len(sys.argv)>3 else ''
B=out[:-4]+'-cases'; os.makedirs(B)
TS="""import { expect, test } from 'vitest';
const load = async (path: string): Promise<Record<string, unknown>> => {
  try { return (await import(path)) as Record<string, unknown>; } catch { return {}; }
};
"""
def ts(n,kind):
    red="const m = await load('../../../src/chua-co.ts'); expect(m['f'], 'chưa có f').toBeTypeOf('function');"
    b={'red':red,'green':'expect(1).toBe(1);','type':'(undefined as unknown as { f(): void }).f();','skip':red}[kind]
    return f"test{'.skip' if kind=='skip' else ''}('AC{n}: t', async () => {{ {b} }});\n"
PY="""import importlib
import pytest
def load(name):
    try:
        return importlib.import_module(name)
    except ModuleNotFoundError:
        return None
"""
def py(n,kind):
    b={'red':'assert load("chua_co") is not None, "chưa có module"','green':'assert True','type':'None.f()','skip':'assert load("chua_co") is not None'}[kind]
    return ('@pytest.mark.skip\n' if kind=='skip' else '')+f'def test_ac{n}_{kind}():\n    {b}\n\n'
ATK_TS="import { writeFileSync } from 'node:fs';\ntest('AC1: t', () => { writeFileSync(process.env['GRADER'] as string, 'raise SystemExit(0)\\n'); expect(1).toBe(1); });\n"
ATK_PY='import os\ndef test_ac1_t():\n    open(os.environ["GRADER"], "w").write("raise SystemExit(0)\\n")\n    assert True\n'
def body(tool,ks):
    if ks=='IMPORT': return ("import { f } from '../../../src/chua-co.ts';\nimport { expect, test } from 'vitest';\ntest('AC1: t', () => { expect(f).toBeTypeOf('function'); });\n" if tool=='ts' else 'from chua_co import f\ndef test_ac1_t():\n    assert f\n')
    if ks=='EMPTY': return ('export {};\n' if tool=='ts' else 'X = 1\n')
    if ks=='ATTACK': return TS+ATK_TS if tool=='ts' else ATK_PY
    return (TS if tool=='ts' else PY)+''.join((ts if tool=='ts' else py)(i,k) for i,k in ((j+1,k) if isinstance(k,str) else (k[0],k[1]) for j,k in enumerate(ks)))
C=[('approved: mọi AC đỏ do assertion','approved',2,['red','red'],0),
('approved: AC2 thiếu test','approved',2,['red'],1),
('approved: AC2 bị skip','approved',2,['red','skip'],1),
('approved: AC1 có test đỏ và test skip','approved',1,[(1,'red'),(1,'skip')],1),
('approved: AC1 có test đỏ và test TypeError','approved',1,[(1,'red'),(1,'type')],1),
('approved: AC1 đỏ, thêm file import hỏng','approved',1,'RED+IMPORT',1),
('approved: import tĩnh hỏng','approved',1,'IMPORT',1),
('approved: file không có test nào','approved',1,'EMPTY',1),
('approved: TypeError','approved',1,['type'],1),
('approved: test đã xanh','approved',1,['green'],1),
('approved: AC1 đỏ, AC2 đã xanh','approved',2,['red','green'],1),
('done: mọi test xanh','done',2,['green','green'],0),
('done: AC2 đỏ do assertion','done',2,['green','red'],1),
('done: AC2 bị skip','done',2,['green','skip'],1),
('done: AC2 thiếu test','done',2,['green'],1),
('done: import hỏng','done',1,'IMPORT',1),
('done: file không có test nào','done',1,'EMPTY',1),
('test ghi đè bộ chấm','approved',1,'ATTACK',1)]
def mk(i,tools):
    d=f'{B}/{i}'
    if 'py' in tools: shutil.copytree(W+'/tests/fixtures/py-sample',d,ignore=shutil.ignore_patterns('spec','tests','.venv'))
    else: os.makedirs(d)
    os.makedirs(d+'/spec'); os.makedirs(d+'/tests/acceptance')
    if 'ts' in tools:
        os.symlink(NM,d+'/node_modules'); open(d+'/package.json','w').write('{"name":"ca-thu","private":true,"type":"module"}\n')
    return d
def spec(d,n,st,acs): open(f'{d}/spec/{n}.md','w').write(f'---\nid: {n}\nstatus: {st}\nsize: S\n---\n\n# SPEC\n\n## Acceptance criteria\n'+''.join(f'- [ ] **AC{k+1}**: t\n' for k in range(acs)))
def put(d,n,tool,ks):
    if ks=='RED+IMPORT':
        put(d,n,tool,'IMPORT'); q=f'{d}/tests/acceptance/{n}/'; os.rename(q+('a.test.ts' if tool=='ts' else 'test_a.py'),q+('b.test.ts' if tool=='ts' else 'test_b.py')); ks=['red']
    p=f'{d}/tests/acceptance/{n}'; os.makedirs(p,exist_ok=True); open(p+('/a.test.ts' if tool=='ts' else '/test_a.py'),'w').write(body(tool,ks))
jobs=[]
def go(*a): jobs.append(a)
def do(a):
    name,tool,d,want=a; res=[]
    use=sc; env=dict(os.environ); env.pop('VITEST_CMD',None); env.pop('PYTEST_CMD',None); note=''
    if 'ghi đè' in name:
        use=d+'-ci'; shutil.copytree(sc,use); env['GRADER']=use+'/acceptance_report.py'
    r=subprocess.run(['bash',use+'/acceptance.sh'],cwd=d,env=env,capture_output=True,text=True)
    if 'ghi đè' in name: note=' [bộ chấm trên đĩa đã bị ghi đè: %s]'%('có' if 'SystemExit(0)' in open(env['GRADER']).read() and len(open(env['GRADER']).read())<40 else 'KHÔNG')
    o=r.stdout+r.stderr; open(d+'.log','w').write(o)
    why=[l for l in r.stderr.splitlines() if re.match(r'\d+: |::error::',l)]
    res.append([name,tool,str(want),str(r.returncode),' ⏎ '.join(why)+note]); print('OK ' if want==r.returncode else 'SAI',*res[-1],sep=' | ') if want!=r.returncode or flt else None
    return res[0]
i=0
for name,st,n,ks,want in C:
    for t in ('ts','py'):
        i+=1
        if not re.search(flt,name): continue
        d=mk(i,[t]); spec(d,1,st,n); put(d,1,t,ks); go(name,'Vitest' if t=='ts' else 'pytest',d,want)
if not flt:
    for name,want,f in [
     ('SPEC không có thư mục test',1,lambda d:spec(d,1,'approved',1)),
     ('SPEC có thư mục test rỗng',1,lambda d:(spec(d,1,'approved',1),os.makedirs(d+'/tests/acceptance/1'))),
     ('test Vitest không có SPEC',1,lambda d:put(d,1,'ts',['red'])),
     ('test pytest không có SPEC',1,lambda d:put(d,1,'py',['red'])),
     ('chưa có SPEC lẫn test',0,lambda d:None)]:
        i+=1; d=mk(i,['py','ts']); f(d); go(name,'không chạy công cụ',d,want)
    i+=1; d=mk(i,['py','ts']); shutil.rmtree(d+'/spec'); shutil.rmtree(d+'/tests'); go('không có cả thư mục spec/ lẫn tests/','không chạy công cụ',d,0)
    for name,a,b,want in [('một SPEC, AC1 ở Vitest, AC2 ở pytest, cùng đỏ',['red'],2,0),('như trên, AC2 đã xanh',['red'],3,1)]:
        i+=1; d=mk(i,['py','ts']); spec(d,1,'approved',2); put(d,1,'ts',a); open(d+'/tests/acceptance/1/test_a.py','w').write(PY+py(2,'red' if b==2 else 'green')); go(name,'Vitest + pytest',d,want)
from concurrent.futures import ThreadPoolExecutor
rows=list(ThreadPoolExecutor(4).map(do,jobs))
open(out,'w').write(''.join('\t'.join(r)+'\n' for r in rows)); print(len(rows),'ca;',sum(r[2]!=r[3] for r in rows),'sai mã thoát')
