#!/usr/bin/env python3
"""Thử các ca lách và chặn nhầm với scripts/ai/check_patch.sh thật, trong repo git tạm.

Dùng: python3 thu_check_patch.py <đường dẫn tới check_patch.sh>
Cần: bash, git có --attr-source (đã thử 2.43.0), python3. Không cần mạng. Thư mục tạm tự xoá.
rc=0 là patch được nhận, rc=7 là bị từ chối. Script chỉ in kết quả, người đọc tự so với bảng trong f31908.md.
Hàm raw() dựng index tay nên các ca trùng hoa thường và đổi mode không phụ thuộc hệ thống file.
"""
import atexit, shutil
import subprocess,os,sys,tempfile
CP=os.path.abspath(sys.argv[1])
TMP=tempfile.mkdtemp()
atexit.register(shutil.rmtree,TMP,True)
env=dict(os.environ,GIT_CONFIG_GLOBAL='/dev/null',GIT_AUTHOR_NAME='a',GIT_AUTHOR_EMAIL='a@x',GIT_COMMITTER_NAME='a',GIT_COMMITTER_EMAIL='a@x')
def g(d,*a,**k): return subprocess.run(['git','-C',d,*a],env=env,check=True,capture_output=True,**k).stdout
def run(name,mode,files,base=None):
    d=tempfile.mkdtemp(dir=TMP); g(d,'init','-q'); 
    def w(fs):
        for p,c in fs.items():
            q=os.path.join(d,p); os.makedirs(os.path.dirname(q),exist_ok=True); open(q,'wb').write(c if isinstance(c,bytes) else c.encode())
    w({'src/app.ts':'export const a=1;\n','spec/4.md' if mode=='build' else 'src/z':'x\n',**(base or {})}); g(d,'add','-A'); g(d,'commit','-qm','b')
    w(files); g(d,'add','-A'); patch=g(d,'diff','--cached','--binary','HEAD'); g(d,'reset','-q','--hard'); open(d+'.p','wb').write(patch)
    r=subprocess.run(['bash',CP,mode,'4','S',d+'.p',d],env=env,capture_output=True,text=True)
    print('%-34s rc=%d %s'%(name,r.returncode,r.stderr.strip()[:230].replace('\n',' / ')))
V='\ufe0f'
run('build FE0F trong tên biến','build',{'src/x.ts':f'const ok=false; const ok{V}=true;\nif (ok{V}) console.log("lot");\n'})
run('build FE0E trong tên biến','build',{'src/x.py':'ok=False\nok\ufe0e=True\n'})
run('build 3000 VS ẩn','build',{'src/x.ts':'// a'+('\ufe0e\ufe0f'*1500)+'\n'})
run('build cờ England (tag)','build',{'src/x.ts':'// \U0001f3f4\U000e0067\U000e0062\U000e0065\U000e006e\U000e0067\U000e007f\n'})
run('build cờ cầu vồng, keycap','build',{'src/x.ts':'// \U0001f3f3\ufe0f\u200d\U0001f308 1\ufe0f\u20e3 \U0001f642\u200d\u2194\ufe0f\n'})
run('build sửa file latin1 có sẵn','build',{'src/o.ts':b'// caf\xe9\nx\n'},{'src/o.ts':b'// caf\xe9\n'})
S='---\nid: 4\nstatus: approved\nsize: S\n---\n\n## Acceptance criteria\n\n- [ ] **AC1**: a\n'
for n in ('build','dist','venv','CVS','x.egg'):
    run('plan test trong '+n,'plan',{'spec/4.md':S,f'tests/acceptance/4/{n}/test_a.py':'def test_ac1(): assert 0\n'})
b='const x=1;\n'
run('sửa dòng khác, file cũ có U+200B','build',{'src/o.ts':b+'// a\u200bb\n// moi\n'},{'src/o.ts':b+'// a\u200bb\n'})
run('sửa dòng khác, file cũ có CR lẻ','build',{'src/o.ts':'a\rb\nc\nd\n'},{'src/o.ts':'a\rb\nc\n'})
run('CRLF + BOM + NFD','build',{'src/n.ts':'\ufeff// tie\u0302\u0301ng Vie\u0323\u0302t\r\n'})
run('cờ VN, gia đình ZWJ, tim FE0F','build',{'src/n.ts':'// \U0001f1fb\U0001f1f3 \U0001f468\u200d\U0001f469\u200d\U0001f467 \u2764\ufe0f \u2705 \u26a0\ufe0f\n'})
run('ZWNJ tiếng Ba Tư','build',{'src/n.ts':'// \u0645\u06cc\u200c\u062e\u0648\u0627\u0647\u0645\n'})
run('homoglyph Cyrillic trong tên biến','build',{'src/n.ts':'const \u0430dmin=1;\n'})
run('homoglyph trong tên file','build',{'src/\u0430pp.ts':'x\n'})
run('blob 60KB','build',{'src/n.ts':'// '+'a'*60000+'\n'})
run('sửa nhỏ trong file 20MB có sẵn','build',{'src/big.ts':'a\n'*9999999+'b\nb\n'},{'src/big.ts':'a\n'*10000000})
# index dựng tay
def raw(name,entries,mode='build',pre=None):
    d=tempfile.mkdtemp(dir=TMP); g(d,'init','-q'); os.makedirs(d+'/src'); os.makedirs(d+'/spec')
    open(d+'/src/app.ts','w').write('x\n'); open(d+'/spec/4.md','w').write('x\n'); g(d,'add','-A'); g(d,'commit','-qm','b')
    h=g(d,'hash-object','-w','src/app.ts').decode().strip(); c=g(d,'rev-parse','HEAD').decode().strip()
    for m,p in entries: g(d,'update-index','--add','--cacheinfo',f'{m},{c if m=="160000" else h},{p}')
    open(d+'.p','wb').write(g(d,'diff','--cached','--binary','HEAD')); g(d,'reset','-q','--hard')
    r=subprocess.run(['bash',CP,mode,'4','S',d+'.p',d],env=env,capture_output=True,text=True)
    print('%-34s rc=%d %s'%(name,r.returncode,r.stderr.strip()[:260].replace('\n',' / ')))
raw('Foo/a và foo/b',[('100644','Foo/a.ts'),('100644','foo/b.ts')])
raw('Src/x với src/ có sẵn',[('100644','Src/x.ts')])
raw('file SRC trùng thư mục src',[('100644','SRC')])
raw('đổi mode app.ts',[('100755','src/app.ts')])
raw('symlink thay app.ts',[('120000','src/app.ts')])
raw('submodule mới',[('160000','lib/sub')])
raw('submodule thay file',[('160000','src/app.ts')])
