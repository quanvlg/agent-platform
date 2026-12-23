import sys,subprocess,shutil,tempfile,os,concurrent.futures as cf
src=os.getcwd(); s=open('scripts/ai/check_patch.sh',encoding='utf-8').read()
M=[('nul','"\\0|\\r','"\\r'),('cr','\\0|\\r(?!\\n)|','\\0|'),('crlf','\\r(?!\\n)','\\r'),('ls','[\\u2028\\u2029%s]" % HIDDEN)\nUNSAFE','[\\u2029%s]" % HIDDEN)\nUNSAFE'),
('ps','[\\u2028\\u2029%s]" % HIDDEN)\nUNSAFE','[\\u2028%s]" % HIDDEN)\nUNSAFE'),('bidi','\\u202a-\\u202e',''),('tags','\\U000e0000-\\U000e0fff',''),('alm','\\u061c',''),('zwsp','\\u200b',''),('iso','\\u2060-\\u206f',''),('bom','\\ufe0d\\ufeff\\uffa0','\\ufe0d\\uffa0'),('shy','\\u00ad',''),('hangul','\\u3164',''),('vs','\\ufe00-\\ufe0d',''),('jamo','\\u115f\\u1160',''),
('bomstart','text[1:] if text.startswith("\\ufeff") else text','text'),('zwj','            return ZWJ','            pass'),('modifier','while i >= 0 and','while False and'),
('casefold','path).casefold())','path))'),('nfd','unicodedata.normalize("NFD", unicodedata.normalize("NFD", path).casefold())','path.casefold()'),
('collide','if any(len(','if False and any(len('),('fold','                if folds_to_ascii(c):','                if False:'),('pathbad','            c = bad_char(path)','            c = None'),
('utf8','yield "file không phải UTF-8: " + path','pass'),('gitcheck','stdout=subprocess.PIPE, check=True','stdout=subprocess.PIPE'),('show','if UNSAFE.match(c) or folds_to_ascii(c) else c','if False else c'),
('onlyadd','        if status == "D":','        if status != "A":'),('limit','bytes <= 65536','bytes <= 65537'),('limit-','bytes <= 65536','bytes < 65536'),('pyfail','die "không kiểm được nội dung','echo "không kiểm được nội dung'),
('charset','! "$p" =~ ^([A-Za-z','"" =~ ^([A-Za-z'),('len','{1,64}$','{1,65}$'),('nm','"/$p" == */node_modules/* ||',''),('pyc','|| "/$p" == */__pycache__/*',''),('oddraw','if len(raw) % 2','if False'),('pathutf8','if "\\udc80" <= c','if False and "\\udc80" <= c')]

import re,time
bats=open('tests/ai/check_patch.bats',encoding='utf-8').read()
new=re.findall(r'^@test "(.*)" \{',bats.split('# --- nội dung và tên file')[1],re.M)
FILTER='^('+'|'.join(re.escape(n) for n in new)+')$'
def bats_run(d,*args):
    r=subprocess.run(['npx','--yes','bats@1.13.0',*args,'tests/ai/check_patch.bats'],cwd=d,stdin=subprocess.DEVNULL,capture_output=True,text=True,env={**os.environ,'LC_ALL':'C'})
    bad=[l[:75] for l in r.stdout.splitlines() if l.startswith('not ok')]
    n=sum(l.startswith(('ok','not ok')) for l in r.stdout.splitlines())
    return n,r.returncode,bad
def one(m):
    n,a,b=m
    if a not in s: return n,'KHÔNG KHỚP'
    d=tempfile.mkdtemp(dir=OUT)
    for x in('scripts','tests'): shutil.copytree(x,d+'/'+x)
    open(d+'/scripts/ai/check_patch.sh','w',encoding='utf-8').write(s.replace(a,b,1))
    c,rc,bad=bats_run(d,'-f',FILTER)
    if bad: return n,'BỊ BẮT',len(bad),bad[0]
    c2,rc,bad=bats_run(d)
    return (n,'BỊ BẮT (cả file)',bad[0]) if bad else (n,'SỐNG',c,c2,rc)
OUT=sys.argv[1]; os.makedirs(OUT)
with cf.ThreadPoolExecutor(max(2,os.cpu_count()-2)) as ex:
    for f in cf.as_completed([ex.submit(one,m) for m in [('gốc','reasons=()','reasons=()')]+M]): print(*f.result(),flush=True)
print('XONG',round(time.process_time()))
