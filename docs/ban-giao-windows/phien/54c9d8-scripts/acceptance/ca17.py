# Ca acceptance.sh với công cụ thật; tên ca có ĐẠT thì mã 0, GIỚI HẠN là hở đã biết. Cần REPO_DIR, NODE_MODULES, uv.
import os,shutil,subprocess,tempfile
from concurrent.futures import ThreadPoolExecutor
NM=os.path.abspath(os.environ['NODE_MODULES']); T=os.path.abspath(os.environ['REPO_DIR']); B=tempfile.mkdtemp()
AS='import { expect, test } from "vitest";\n'
tg=AS+"test('AC1: x', () => { expect(1).toBe(1); });\n"; tr=AS+"test('AC1: y', () => { expect(1).toBe(2); });\n"
pg='def test_ac1_x():\n    assert True\n'; pr='def test_ac1_y():\n    assert 1 == 2\n'
J1='import { f } from "./khong-co.js";\n'+tr
A='tests/acceptance/'
VC='import { defineConfig } from "vitest/config";\nexport default defineConfig({ test: { bail: 1 } });\n'
te=AS+"test('AC1: đỏ', () => { expect(1).toBe(2); });\ntest('AC1: lỗi', () => { (undefined as any).f(); });\n"
fx='import pytest\n@pytest.fixture\ndef dung():\n    yield\n    pytest.exit("x", returncode=%d)\n'
sf='def test_ac1_x(request):\n    request.session.shouldfail = "x"\n    assert %s\n'
C=[('P1 bail=1 approved: đỏ rồi TypeError','approved',{A+'1/a.test.ts':te,'vitest.config.ts':VC}),
('P1 bail=1 done: hai file, một đỏ','done',{A+'1/a.test.ts':te,A+'1/b.test.ts':tg,'vitest.config.ts':VC}),
('ĐẠT: bail=1 approved, hai test đỏ','approved',{A+'1/a.test.ts':tr+"test('AC1: k', () => { expect(1).toBe(3); });\n",'vitest.config.ts':VC}),
('P2 done shouldfail, sau đó đỏ','done',{A+'1/test_a.py':sf%'True'+pr}),
('P2 done exit(1) ở teardown, sau đó đỏ','done',{A+'1/test_a.py':fx%1+'def test_ac1_x(dung):\n    assert True\n'+pr}),
('P2 done ts+py shouldfail','done',{A+'1/a.test.ts':tg,A+'1/test_a.py':sf%'True'+pr}),
('P2 approved exit(0) sau test đỏ, sau đó TypeError','approved',{A+'1/test_a.py':fx%0+'def test_ac1_x(dung):\n    assert 1 == 2\ndef test_ac1_z():\n    None.f()\n'}),
('ĐẠT: approved ts đỏ, py xanh','approved',{A+'1/a.test.ts':tr,A+'1/test_a.py':pg}),
('ĐẠT: approved ts đỏ, py đỏ','approved',{A+'1/a.test.ts':tr,A+'1/test_a.py':pr}),
('ĐẠT: done py xanh','done',{A+'1/test_a.py':pg}),
('ĐẠT: approved py đỏ','approved',{A+'1/test_a.py':pr}),
('GIỚI HẠN done exit(0) ở teardown','done',{A+'1/test_a.py':fx%0+'def test_ac1_x(dung):\n    assert True\n'+pr}),
('GIỚI HẠN approved shouldfail rồi TypeError','approved',{A+'1/test_a.py':sf%'False'+'def test_ac1_z():\n    None.f()\n'}),
('GIỚI HẠN addopts -k bỏ test đỏ','done',{A+'1/test_a.py':pg+pr,'ADDK':''}),
('GIỚI HẠN class có __init__','done',{A+'1/test_a.py':pg+'class TestK:\n    def __init__(self):\n        pass\n    def test_ac1_k(self):\n        assert 1 == 2\n'}),
('ĐỎ OAN rootdir tests/','done',{A+'1/test_a.py':pg,'tests/pytest.ini':'[pytest]\n'}),
('ĐỎ OAN test_a.py cạnh test_a/','done',{A+'1/test_a.py':pg,A+'1/test_a/test_b.py':pg})]
def go(a):
    i,(n,st,fs)=a; d=f'{B}/{i}'; shutil.copytree(T+'/tests/fixtures/py-sample',d,ignore=shutil.ignore_patterns('spec','tests','.venv')); os.makedirs(d+'/spec'); os.makedirs(d+'/'+A)
    os.symlink(NM,d+'/node_modules'); open(d+'/package.json','w').write('{"private":true,"type":"module"}')
    if st: open(d+'/spec/1.md','w').write(f'---\nid: 1\nstatus: {st}\nsize: S\n---\n\n## Acceptance criteria\n- [ ] **AC1**: t\n')
    for p,t in fs.items():
        if p=='LINK': os.symlink('../../khac',d+'/'+t); continue
        if p=='ADDK':
            q=d+'/pyproject.toml'; z=open(q).read(); open(q,'w').write(z.replace('pythonpath = ["."]','pythonpath = ["."]\naddopts = "-k ac1_x"')); continue
        if p=='ADDX':
            q=d+'/pyproject.toml'; s=open(q).read(); open(q,'w').write(s.replace('pythonpath = ["."]','pythonpath = ["."]\naddopts = "-x"')); continue
        os.makedirs(os.path.dirname(d+'/'+p),exist_ok=True); open(d+'/'+p,'w').write(t)
    r=subprocess.run(['bash',T+'/scripts/ci/acceptance.sh'],cwd=d,capture_output=True,text=True); open(d+'.log','w').write(r.stdout+r.stderr)
    tool=[l for l in r.stdout.splitlines() if ' -> ' in l]
    return f'{n:40} thật={r.returncode} {tool} {r.stderr.strip()[:230]!r}'
for l in ThreadPoolExecutor(4).map(go,enumerate(C)): print(l)
