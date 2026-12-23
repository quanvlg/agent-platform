# Ca acceptance.sh với công cụ thật; tên ca có ĐẠT thì mã 0, GIỚI HẠN là hở đã biết. Cần REPO_DIR, NODE_MODULES, uv.
import os,shutil,subprocess,tempfile
from concurrent.futures import ThreadPoolExecutor
NM=os.path.abspath(os.environ['NODE_MODULES']); T=os.path.abspath(os.environ['REPO_DIR']); B=tempfile.mkdtemp()
AS='import { expect, test } from "vitest";\n'
tg=AS+"test('AC1: x', () => { expect(1).toBe(1); });\n"; tr=AS+"test('AC1: y', () => { expect(1).toBe(2); });\n"
pg='def test_ac1_x():\n    assert True\n'; pr='def test_ac1_y():\n    assert 1 == 2\n'
J1='import { f } from "./khong-co.js";\n'+tr
A='tests/acceptance/'
C=[('M1 build/ bị pytest bỏ qua','done',{A+'1/test_a.py':pg,A+'1/build/test_b.py':pr}),
('M1 ac1_test.py','done',{A+'1/a.test.ts':tg,A+'1/ac1_test.py':pr}),
('M1 c.test.tsx','done',{A+'1/test_a.py':pg,A+'1/c.test.tsx':tr}),
('M1 approved c.test.js import hỏng','approved',{A+'1/test_a.py':pr,A+'1/c.test.js':J1}),
('M1+ ts xanh, c.test.tsx đỏ','done',{A+'1/a.test.ts':tg,A+'1/c.test.tsx':tr}),
('M1+ a.spec.ts đỏ cạnh py xanh','done',{A+'1/test_a.py':pg,A+'1/a.spec.ts':tr}),
('M2 x.test.ts ngoài id',None,{A+'x.test.ts':tr}),('M2 test_a.py ngoài id',None,{A+'test_a.py':pr}),
('M2 01 cạnh 1','done',{A+'1/a.test.ts':tg,A+'01/a.test.ts':tr}),('M2 .5',None,{A+'.5/test_a.py':pr}),
('M2+ thư mục id là symlink',None,{'khac/test_a.py':pr,'LINK':A+'9'}),
('L1 pytest.exit(0)','done',{A+'1/test_a.py':pg+'\nimport pytest\ndef test_ac1_z():\n    pytest.exit("x", returncode=0)\n',A+'1/test_b.py':pr}),
('L1 pytest.exit mặc định','done',{A+'1/test_a.py':pg+'\nimport pytest\ndef test_ac1_z():\n    pytest.exit("x")\n',A+'1/test_b.py':pr}),
('L1 KeyboardInterrupt','done',{A+'1/test_a.py':pg+'\ndef test_ac1_z():\n    raise KeyboardInterrupt\n',A+'1/test_b.py':pr}),
('L1 addopts=-x approved','approved',{A+'1/test_a.py':pr,A+'1/test_b.py':'def test_ac1_z():\n    None.f()\n','ADDX':''}),
('L2 e2e-tests/acceptance/1 (approved)','approved',{A+'1/a.test.ts':tg,'e2e-tests/acceptance/1/z.test.ts':tr}),
('ĐẠT: ts đỏ đúng id, e2e-tests xanh bị loại','approved',{A+'1/a.test.ts':tr,'e2e-tests/acceptance/1/z.test.ts':tg}),
('ĐẠT: ts xanh, e2e-tests và apps/x lồng đều đỏ','done',{A+'1/a.test.ts':tg,A+'1/con/b.test.ts':tg,'e2e-tests/acceptance/1/z.test.ts':tr,'apps/x/tests/acceptance/1/k.test.ts':tr}),
('ĐẠT: pytest class, thư mục con, tên có dấu cách','done',{A+'1/test_a.py':pg,A+'1/con/test_c.py':'class TestC:\n    def test_ac1_k(self):\n        assert True\n',A+'1/thư mục/test_d.py':pg}),
('ĐẠT: approved addopts=-x, hai file đỏ','approved',{A+'1/test_a.py':pr,A+'1/test_b.py':pr,'ADDX':''}),
('conftest.py','done',{A+'1/test_a.py':pg,A+'1/conftest.py':'X = 1\n'}),
('pytest: một file rỗng cạnh file xanh','done',{A+'1/test_a.py':pg,A+'1/test_b.py':'X = 1\n'}),
('Vitest: dist/ đỏ','done',{A+'1/a.test.ts':tg,A+'1/dist/z.test.ts':tr}),
('GIỚI HẠN pytest.exit(0) giữa một file','done',{A+'1/test_a.py':pg+'\nimport pytest\ndef test_ac1_y():\n    pytest.exit("x", returncode=0)\n'+pr.replace('_y','_z')}),
('ĐỐI CHỨNG ts xanh','done',{A+'1/a.test.ts':tg}),('ĐỐI CHỨNG py đỏ','done',{A+'1/test_a.py':pr})]
def go(a):
    i,(n,st,fs)=a; d=f'{B}/{i}'; shutil.copytree(T+'/tests/fixtures/py-sample',d,ignore=shutil.ignore_patterns('spec','tests','.venv')); os.makedirs(d+'/spec'); os.makedirs(d+'/'+A)
    os.symlink(NM,d+'/node_modules'); open(d+'/package.json','w').write('{"private":true,"type":"module"}')
    if st: open(d+'/spec/1.md','w').write(f'---\nid: 1\nstatus: {st}\nsize: S\n---\n\n## Acceptance criteria\n- [ ] **AC1**: t\n')
    for p,t in fs.items():
        if p=='LINK': os.symlink('../../khac',d+'/'+t); continue
        if p=='ADDX':
            q=d+'/pyproject.toml'; s=open(q).read(); open(q,'w').write(s.replace('pythonpath = ["."]','pythonpath = ["."]\naddopts = "-x"')); continue
        os.makedirs(os.path.dirname(d+'/'+p),exist_ok=True); open(d+'/'+p,'w').write(t)
    r=subprocess.run(['bash',T+'/scripts/ci/acceptance.sh'],cwd=d,capture_output=True,text=True); open(d+'.log','w').write(r.stdout+r.stderr)
    tool=[l for l in r.stdout.splitlines() if ' -> ' in l]
    return f'{n:40} thật={r.returncode} {tool} {r.stderr.strip()[:230]!r}'
for l in ThreadPoolExecutor(4).map(go,enumerate(C)): print(l)
