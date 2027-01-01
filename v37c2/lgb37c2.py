import tty,termios
def input(prompt=""):
    with open("/dev/tty","rb",buffering=0) as f:
        fd=f.fileno()
        old=termios.tcgetattr(fd)
        buf=[]
        try:
            tty.setcbreak(fd,termios.TCSANOW)
            print(prompt,end="",flush=True)
            import codecs
            dec=codecs.getincrementaldecoder("utf8")("ignore")
            while True:
                c=dec.decode(f.read(1))
                if not c: continue
                if c in "\r\n": print("\r");return "".join(buf)
                if c in "\b\x7f":
                    if buf: buf.pop();print("\b \b",end="",flush=True)
                elif c.isprintable(): buf.append(c);print(c,end="",flush=True)
        finally: termios.tcsetattr(fd,termios.TCSANOW,old)
"""Termux • Android 10 root • một gói Android riêng cho mỗi tab."""
import fcntl, json, os, re, shlex, subprocess, time
from pathlib import Path
from urllib.parse import urlparse, parse_qs
from getpass import getpass

HOME = Path.home()/'.rejoin-bss'
CONFIG = HOME/'tabs.json'
BANK = HOME/'vip.json'
LOG = HOME/'events.log'
PKG = r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+'
PLACE = '1537690962'
GAP, WAIT = 15, 90

def root(*args):
    try:
        p = subprocess.run(['su','-c',shlex.join(args)],capture_output=True,
                           text=True,timeout=25,errors='replace')
    except (OSError,subprocess.TimeoutExpired):
        raise RuntimeError('Không gọi được su hoặc quá thời gian. Kiểm tra quyền root Termux.')
    if p.returncode or re.search(r'(?im)^\s*(error[: ]|exception|securityexception|permission denial)',p.stdout+p.stderr):
        raise RuntimeError('Lệnh '+args[0]+' thất bại. Kiểm tra quyền root và hỗ trợ link của bản clone.')
    return p.stdout

def packages():
    data=root('pm','list','packages','-U','--user','0')
    result={p:int(u) for p,u in re.findall(r'package:('+PKG+r')\s+uid:(\d+)',data)}
    if not result: raise RuntimeError('Không đọc được các gói Android của user 0.')
    return result

def processes():
    rows=root('ps','-A','-o','UID,PID,ARGS').splitlines()
    if not rows or rows[0].split()[:1]!=['UID']:
        raise RuntimeError('Máy không hỗ trợ ps UID,PID,ARGS.')
    found={}
    for line in rows[1:]:
        parts=line.strip().split(None,2)
        if len(parts)==3 and parts[0].isdigit() and parts[1].isdigit():
            found[int(parts[0]),parts[2].split()[0]]=int(parts[1])
    if (1000,'system_server') not in found or not any(u>=10000 for u,n in found):
        raise RuntimeError('Danh sách tiến trình không đầy đủ. Tạm ngưng mở tab.')
    return found

def foreground():
    for line in root('dumpsys','activity','activities').splitlines():
        if 'mResumedActivity' in line or 'topResumedActivity' in line:
            match=re.search(r'\bu0 ('+PKG+r')/',line)
            if match: return match[1]
    raise RuntimeError('Không nhận ra tab ở user 0. Thử nhập tên gói trực tiếp.')

def vip(value):
    u=urlparse(value)
    if u.path.rstrip("/").lower()=="/share":
        q=parse_qs(u.query)
        k=q.get("code",[""])[0]
        if u.scheme!="https" or u.netloc.lower() not in ("www.roblox.com","roblox.com") or q.get("type",[""])[0].lower()!="server" or not re.fullmatch("[a-zA-Z0-9_-]{1,256}",k):raise ValueError("Cần link Roblox Share có type=Server")
        return "https://www.roblox.com/share?code="+k+"&type=Server"
    return oldvip(value)

def oldvip(value):
    if value.startswith('https://'):
        url=urlparse(value)
        if url.hostname not in ('www.roblox.com','roblox.com'):
            raise ValueError('Chỉ nhận link Roblox.')
        params=parse_qs(url.query)
        value=(params.get('privateServerLinkCode') or params.get('linkCode') or [''])[0]
        if not value: raise ValueError('Link chia sẻ /share không có privateServerLinkCode. Hãy nhập linkCode hoặc để trống.')
    if not re.fullmatch('[A-Za-z0-9_-]{0,256}',value):
        raise ValueError('Mã VIP không hợp lệ.')
    return value

def save(tabs):
    write_json(CONFIG,tabs)

def write_json(path,tabs):
    tmp=path.with_suffix('.tmp')
    tmp.write_text(json.dumps(tabs,indent=2,ensure_ascii=False))
    tmp.replace(path)

last={}
def event(name,msg):
    line=time.strftime('%d/%m %H:%M:%S')+' | '+name+' | '+msg
    if re.search('thất bại|Không |Tạm dừng|Sai |Lỗi|quá thời|chưa có',str(msg),re.I):problem(name,msg)
    last[name]=str(msg).split(" | ")[0]
    try:
        if LOG.exists() and LOG.stat().st_size>128000: LOG.replace(HOME/'old.log')
        with LOG.open('a') as f: print(line,file=f)
    except OSError:problem('Log','Không ghi được nhật ký')

def add(tabs):
    p=input('Tên gói (Enter để nhận diện trong 12 giây): ').strip()
    if not p:
        print('Mở ngay tab Roblox cần thêm, giữ ở màn hình game 12 giây rồi về Termux.',flush=True)
        time.sleep(12)
        p=foreground()
    if p in tabs: raise ValueError('Gói đã có. Không thể tách hai acc dùng chung gói.')
    apps=packages()
    if p not in apps or apps[p]<10000 or p=='com.termux':
        raise ValueError('Không thấy bản ứng dụng phù hợp trong user 0.')
    if (apps[p],p) not in processes():
        raise ValueError('Hãy mở tab trước. Cần xác nhận tiến trình chính trùng tên gói.')
    print('Đã nhận:',p)
    if input('Đúng bản Roblox của bạn? [y/N] ').lower()!='y': return
    name=input('Tên gợi nhớ: ').strip() or p
    code=vip(getpass('Mã VIP hoặc link có privateServerLinkCode (Enter = public): ').strip())
    tabs[p]=dict(name=name,uid=apps[p],code=code)
    save(tabs)

def destination(v):
    if re.fullmatch('[1-9][0-9]{0,19}',v):return v,''
    if not v.startswith('https://') or any(ch.isspace() for ch in v):raise ValueError('Nhập link Roblox đầy đủ hoặc Place ID lớn hơn 0')
    u=urlparse(v)
    if u.netloc.lower() not in ('www.roblox.com','roblox.com'):raise ValueError('Sai tên miền Roblox')
    q=parse_qs(u.query,keep_blank_values=True)
    if any(len(a)!=1 for a in q.values()):raise ValueError('Link có thông số trùng')
    if u.path.rstrip('/').lower()=='/share':
        if any(k in q for k in ('placeId','linkCode','privateServerLinkCode')):raise ValueError('Link Share không rõ đích')
        return 'Share',vip(v)
    m=re.fullmatch(r'/games/([1-9][0-9]{0,19})(?:/.*)?',u.path)
    pid=m[1] if m else q.get('placeId',[''])[0]
    if not m and u.path.rstrip('/')!='/games/start':raise ValueError('Cần link VIP có Place ID')
    if not re.fullmatch('[1-9][0-9]{0,19}',pid) or q.get('placeId',[pid])[0]!=pid:raise ValueError('Sai Place ID')
    if sum(k in q for k in ('privateServerLinkCode','linkCode'))!=1:raise ValueError('Thiếu hoặc trùng mã VIP. Muốn Public hãy nhập Place ID.')
    return pid,vip(v)

def routes_for(t):
    place=t.get('place')
    code=t.get('code')
    if not isinstance(place,str) or not isinstance(code,str):raise ValueError('Cần đặt mục 04')
    raw=t.get('source35')
    if raw is not None and destination(raw)!=(place,code):raise ValueError('Đích đã thay đổi, đặt lại mục 04')
    if place=='Share' and code.startswith('https://') and destination(code)==('Share',code):
        return [raw or code,'roblox://navigation/share_links?'+urlparse(code).query]
    if not re.fullmatch('[1-9][0-9]{0,19}',place) or not re.fullmatch('[A-Za-z0-9_-]{0,256}',code):raise ValueError('Cần đặt lại mục 04')
    query='placeId='+place+('&linkCode='+code if code else '')
    deep='roblox://'+query
    if code and raw:return [raw,deep]
    return [deep,'https://www.roblox.com/games/start?'+query]

JOIN_WINDOW, OPEN_GAP = 90, 8

def warm_clone(p,uid):
    # Only warm a cold package with a real launcher. MAIN carries no game URI.
    key=(uid,p)
    if processes().get(key):return
    intent=('--user','0','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',p)
    try:
        if p+'/' not in root('cmd','package','resolve-activity','--brief',*intent):return
        root('am','start','-W',*intent)
    except RuntimeError:
        return
    last=None
    for _ in range(5):
        time.sleep(1)
        pid=processes().get(key)
        if pid and pid==last:return
        last=pid

def launch(p,t,timed=False):
    if not re.fullmatch(PKG,p) or packages().get(p)!=t['uid']:
        raise RuntimeError('Gói đã đổi, hãy xóa và thêm lại tab.')
    routes=routes_for(t)
    if t.get("_attempt",1)%2==0:routes.reverse()
    for uri in routes:
        try:result=root("cmd","package","resolve-activity","--brief","--user","0","-a","android.intent.action.VIEW","-d",uri,"-p",p)
        except RuntimeError:continue
        if p+"/" in result:break
    else:raise RuntimeError("Clone không nhận link game")
    if not timed:warm_clone(p,t['uid'])
    root("am","start",*(["-S"] if timed else []),'--user','0','-a','android.intent.action.VIEW','-d',uri,'-p',p)

from collections import deque
recent=deque(maxlen=3)
def problem(name,msg):
    text=(name[:15]+" "+str(msg)).replace("\n"," ")
    if not recent or recent[0][9:]!=text:recent.appendleft(time.strftime("%H:%M:%S ")+text)

class Meter:
    def __init__(self):
        self.samples={}
        self.anr={}
        self.start=time.time()
        self.stats={}
        self.pss={};self.refresh={}
        self.memory={}
        self.alerts={}
    def track(self,pid,start,now,rss,playing):
        if not playing or self.memory.get(pid,(None,))[0]!=start:
            self.memory.pop(pid,None)
            self.alerts.pop(pid,None)
            if not playing:return
        state=self.memory.setdefault(pid,[start,now,[],None,None])
        if now-state[1]<60:return
        if state[3] is None:
            state[2].append(rss)
            if len(state[2])==3:state[3]=sorted(state[2])[1]
            return
        delta=rss-state[3]
        if delta>=max(150,state[3]*.25):
            if state[4] is None:state[4]=now
            if now-state[4]>=60:self.alerts[pid]=delta
        else:
            state[4]=None
            self.alerts.pop(pid,None)
    def sample(self,pid,line,now,playing):
        a=line.rsplit(")",1)[1].split()
        ticks=int(a[11])+int(a[12])
        rss=round(int(a[21])*os.sysconf("SC_PAGESIZE")/1048576)
        if pid in self.pss and self.pss[pid][0]!=a[19]:
            self.pss.pop(pid);self.refresh.pop(pid,None)
        if pid in self.pss:self.track(pid,a[19],now,self.pss[pid][1]//1024,playing)
        old=self.samples.get(pid)
        cpu=None;heavy=0;quiet=now
        if old and old[0]==a[19] and now>old[1]:
            cpu=max(0,100*(ticks-old[2])/os.sysconf("SC_CLK_TCK")/(now-old[1]))
            if playing and old[5]:
                if cpu>=80:heavy=old[3] or now
                if ticks==old[2]:quiet=old[4]
        self.samples[pid]=(a[19],now,ticks,heavy,quiet,playing)
        level=2 if playing and now-quiet>=60 else 1 if heavy and now-heavy>=45 else 0
        self.stats[pid]=(str(round(cpu)) if cpu!=None else "--",str(rss),level)
    def poll(self,ids,playing):
        self.stats.clear()
        self.samples={p:v for p,v in self.samples.items() if p in ids}
        for p in list(self.memory):
            if p not in ids:self.memory.pop(p);self.alerts.pop(p,None)
        if not ids:self.pss.clear();self.refresh.clear();return
        nums="|".join(str(int(n)) for n in ids)
        paths=" ".join("/proc/%d/stat"%int(n) for n in ids)
        pattern="^[0-9.]+ +("+nums+") +|am_anr.*,[ ]*("+nums+"),|^LGBFAIL$"
        cmd="cat "+paths+" 2>/dev/null; echo LGBLOG; (logcat -b main -b events -d -v epoch -t 2000 || echo LGBFAIL) | grep -E "+shlex.quote(pattern)+" || :"
        self.refresh={p:v for p,v in self.refresh.items() if p in ids}
        self.pss={p:v for p,v in self.pss.items() if p in ids}
        read=[p for p in ids if time.monotonic()>=self.refresh.get(p,0)]
        mem="".join(f"echo MEM{int(p)}; cat /proc/{int(p)}/smaps_rollup 2>/dev/null || :; " for p in read)
        cmd=mem+"echo END_MEM; "+cmd+" | grep -iE 'LGBFAIL|am_anr|different session|529|277|replicator created|connection accepted|disconnect|connection lost' || :"
        raw=root("sh","-c",cmd)
        memory,sep,tail=raw.partition("END_MEM\n")
        if sep:
            raw=tail
            parts=re.split(r"(?m)^MEM(\d+)$",memory)
            for key,data in zip(parts[1::2],parts[2::2]):
                n=int(key);self.refresh[n]=time.monotonic()+29
                pss=re.search(r"(?m)^Pss:\s+(\d+)",data)
                swap=re.search(r"(?m)^SwapPss:\s+(\d+)",data)
                start=next((x.rsplit(")",1)[-1].split()[19] for x in tail.partition("LGBLOG")[0].splitlines() if x.startswith(key+" ") and len(x.rsplit(")",1)[-1].split())>19),None)
                if pss and start:self.pss[n]=(start,int(pss[1]),int(swap[1]) if swap else None)
                else:self.pss.pop(n,None)
        rows,sep,lines=raw.partition("LGBLOG\n")
        if not sep or "LGBFAIL" in lines:raise RuntimeError("Không đọc được thống kê")
        now=time.monotonic()
        for row in rows.splitlines():
            try:
                pid=int(row.split()[0])
                if pid in ids:self.sample(pid,row,now,pid in playing)
            except (ValueError,IndexError,OSError):pass
        grouped={pid:[] for pid in ids}
        for line in lines.splitlines():
            fields=line.split(None,3)
            if len(fields)<4 or not fields[1].isdigit():continue
            pid=int(fields[1])
            if pid in grouped:grouped[pid].append(line)
            hit=re.search(r"\bam_anr\s*:\s*\[\d+,\s*(\d+),",line)
            if hit and re.fullmatch(r"\d+\.\d+",fields[0]):
                n=int(hit[1]);ts=float(fields[0])
                if n in grouped and ts>=self.start and time.time()-ts<45:self.anr[n]=ts
        for pid in ids:
            batch[pid]="\n".join(grouped[pid])
            if time.time()-self.anr.get(pid,0)<45:
                self.stats[pid]=(*self.stats.get(pid,("--","--",0))[:2],3)

def view():
    try:raw=root("dumpsys","display")
    except RuntimeError:raw=""
    m=re.search(r"displayId 0,.*?real (\d+) x (\d+)",raw)
    if not m:
        sizes=re.findall(r"(?i)(?:override|physical) size:\s*(\d+)\s*x\s*(\d+)",root("wm","size"))
        if not sizes:raise RuntimeError("Chưa đọc được màn hình")
        w,h=map(int,sizes[-1])
        try:
            rot=re.search(r"SurfaceOrientation:\s*([0-3])",root("dumpsys","input"))
            if rot and int(rot[1])%2:w,h=h,w
        except RuntimeError:pass
        return w,h
    return tuple(map(int,m.groups()))

def tasks(wanted=()):
    result={}
    try:lines=root("am","stack","list").splitlines()
    except RuntimeError:lines=[]
    for line in lines:
        m=re.search(r"taskId=(\d+):?\s+([\w.]+)(?:/|\s)",line)
        if not m or re.search(r"userId=(?!0\b)",line):continue
        b=re.search(r"bounds=\[(-?\d+),\s*(-?\d+)\]\[(-?\d+),\s*(-?\d+)\]",line)
        result.setdefault(m[2],(m[1],tuple(map(int,b.groups())) if b else None))
    if any(p not in result for p in wanted):
        try:lines=root("dumpsys","activity","activities").splitlines()
        except RuntimeError:lines=[]
        for line in lines:
            m=re.search(r'ActivityRecord[{][^}]*?\bu0\s+([\w.]+)/[^ ]+\s+t(\d+)\b',line)
            if m and m[1] in wanted:result.setdefault(m[1],(m[2],None))
    return result

def tile(i,w,h):
    x,y=i%2,i//2
    return (x*w//2,y*h//2,(x+1)*w//2,(y+1)*h//2)

def arrange(tabs,live):
    missing=False
    w,h=view()
    before=tasks([p for p,t in tabs.items() if (t["uid"],p) in live]);check={}
    for i,(p,t) in enumerate(list(tabs.items())[:4]):
        if (t["uid"],p) not in live:continue
        if p not in before:
            missing=True;problem(t["name"],"Không thấy cửa sổ");continue
        tid,old=before[p];box=tile(i,w,h)
        if old==box:continue
        try:
            root("am","task","resize",tid,*map(str,box))
            check[p]=(tid,box)
        except RuntimeError:
            try:
                root("cmd","activity","task","resize",tid,*map(str,box))
                check[p]=(tid,box)
            except RuntimeError:problem(t["name"],"Android từ chối xếp tab")
    if check:
        time.sleep(.35)
        after=tasks(check)
        for p,goal in check.items():
            if after.get(p)!=goal:problem(tabs[p]["name"],"Chưa xác nhận lưới 2x2")

    return missing

batch={}
def code2(pid,since):
    # Only inspect the selected app process. Never persist raw Android logs.
    lines=batch.pop(pid,None)
    if lines is None:lines=root('logcat','-b','main','-d','-v','epoch','--pid='+str(pid),'-t','150')
    state=0
    for line in lines.splitlines():
        z=line.split()
        if not z or not re.fullmatch("[0-9]+[.][0-9]+",z[0]) or float(z[0])<=since:continue
        m=line.lower()
        if "different session" in m and "code 2" in m:return 2
        if state==529 and "replicator created for player" not in m:continue
        if re.search(r"(?:error code|mã lỗi|disconnect reason)\s*[:=]?\s*277\b",m):state=-1
        if re.search(r"(?:error\s*code|mã lỗi|disconnect reason|http(?: error)?)\s*[:=]?\s*529\b",m):state=529;continue
        if "flog::network" in m:
            if "replicator created for player" in m or "connection accepted from" in m:state=1
            if re.search(r"\b(disconnected|disconnect reason|connection lost)\b",m):state=-1
    return state

def distinct(tabs):
    seen=set()
    for t in tabs.values():
        key=t['name'].strip().casefold()
        if not key or key in seen:
            raise ValueError('Trùng tên acc. Kiểm tra và đổi tên bằng mục 9.')
        seen.add(key)
    return tabs

class Watch:
    def __init__(self):
        self.tries=self.total=self.until=0
        self.stable=self.missing=self.pending=self.pid=None
        self.since=time.time()-120
        self.blocked=False

    def mark(self,pid,now):
        if self.pending is None and not self.blocked:
            self.pending=pid
            self.until=max(self.until,now+120)
            self.stable=None

    def check(self,pid,now):
        if self.pending is not None and pid and pid!=self.pending:
            self.pending=None
        if pid!=self.pid:
            self.stable=None
            self.pid=pid
        if self.blocked: return 'Lỗi điều khiển ứng dụng'
        if pid:
            self.missing=None
            if self.pending is None:
                if self.stable is None: self.stable=now
                if now-self.stable>=300: self.tries=0
                return 'Đang có tiến trình'
        else:
            self.stable=None
            if self.missing is None: self.missing=now
        if self.pending is not None and now<self.until: return 'Code 2 • chờ 120 giây'
        if not pid and now-self.missing<15: return 'Đã thoát • đang chờ'
        if now<self.until: return 'Chờ thử lại'
        return 'Sẵn sàng'

    def tried(self,now):
        self.tries+=1
        self.total+=1
        self.until=now+15
        self.pending=None
        self.since=time.time()
        self.stable=None

WATCH_FILES={}
def atlas_rows(row,base=Path("/sdcard"),cache=WATCH_FILES,bridge=None,tabs=None,live=None):
    now=int(time.time())
    if now>=cache.get("next",0):
        data={}
        try:
            for q in base.glob("[Dd]elta*/[Ww]orkspace/atlas-watch-*.txt"):
                try:
                    uid=q.stem[12:]
                    if not uid.isdigit() or q.is_symlink() or q.stat().st_size>512:continue
                    stamp,msg,count=q.read_text(encoding="utf8").split("|")
                    stamp=int(stamp)
                    if 0<=now-stamp<86400 and msg.isprintable() and count.strip().isdigit() and stamp>data.get(uid,(0,))[0]:
                        data[uid]=(stamp,msg[:48])
                except (OSError,ValueError):pass
        except OSError:pass
        cache.update(next=now+5,data=data)
    if bridge and tabs:
        row("Atlas Watch · theo clone")
        for i,(p,t) in enumerate(tabs.items(),1):
            pid=(live or {}).get((t['uid'],p))
            info=bridge.watch.get(p)
            label=f"{i:02} "
            if not pid:row(label+"Chưa mở");continue
            if not info or info[0]!=pid:
                row(label+"Chờ kết nối Watch");continue
            _,uid,stamp,msg,at=info
            disk=cache["data"].get(uid)
            if disk and disk[0]>stamp:stamp,msg=disk
            age=max(0,now-stamp)
            if stamp and max(age,now-at)>=120:row(label+"Kiểm tra Watch "+str(int(max(age,now-at)))+"s",1)
            elif now-at>=60 and age>=60:row(label+"Mất kết nối Watch",1)
            elif not stamp:row(label+"Chưa đọc được file Atlas",1)
            elif age>=60:row(label+f"Atlas chậm {age}s",1)
            else:row(label+f"{age}s "+msg)
        return
    entries=sorted(((u,v) for u,v in cache["data"].items() if now-v[0]<=180),key=lambda x:-x[1][0])
    row("Atlas Watch" if entries else "Atlas Watch · Chưa có tín hiệu")
    for uid,(stamp,msg) in entries[:6]:
        age=now-stamp
        row(f"{uid} {age}s "+("Mất tín hiệu" if age>40 else msg),2 if age>40 else 0)

def open_gap(path=Path("/proc/meminfo")):
    try:
        mem={k:int(v.split()[0]) for line in path.read_text().splitlines() if ":" in line for k,v in [line.split(":",1)]}
        if mem["MemAvailable"]<max(256*1024,mem["MemTotal"]//10):return 25
    except (OSError,ValueError,KeyError,IndexError):pass
    return OPEN_GAP

class Recovery:
    def __init__(self):
        self.low={}
        self.history={}
        self.age={}
        self.ready=set()
    def scan(self,tabs,live,bridge,meter,due,now,wall):
        self.age.clear()
        self.ready.clear()
        for p,t in tabs.items():
            pid=live.get((t['uid'],p))
            info=bridge.watch.get(p) if bridge else None
            if pid and info and info[0]==pid and info[2]>0:
                self.age[p]=max(0,wall-max(info[2],WATCH_FILES.get("data",{}).get(info[1],(0,))[0]))
        healthy=sum(a<60 for a in self.age.values())
        for p,t in tabs.items():
            pid=live.get((t['uid'],p))
            age=self.age.get(p,0)
            cpu,_,level=meter.stats.get(pid,('--','--',0))
            mem=meter.pss.get(pid)
            weak=(str(cpu).isdigit() and int(cpu)<=10 and mem and mem[1] is not None and mem[2] is not None
                  and mem[1]<300*1024 and mem[2]>=256*1024)
            if age<120 or not healthy or due[p]==float('inf') or not (weak or level==2):
                self.low.pop(p,None)
                continue
            old,start,last=self.low.get(p,(pid,now,now))
            if old!=pid or now-last>35:start=now
            self.low[p]=(pid,start,now)
            hist=[x for x in self.history.get(p,[]) if now-x<3600]
            self.history[p]=hist
            if age>=180 and now-start>=60 and len(hist)<2 and (not hist or now-hist[-1]>=600):
                self.ready.add(p)
    def confirm(self,p,pid,bridge):
        info=bridge.watch.get(p) if bridge else None
        return (p in self.ready and info and info[0]==pid and info[2]>0
                and time.time()-max(info[2],WATCH_FILES.get("data",{}).get(info[1],(0,))[0])>=180)
    def record(self,p,now):
        self.history.setdefault(p,[]).append(now)
        self.ready.discard(p)
        self.low.pop(p,None)

def run(tabs,rotate=False,bridge=None):
    import select as io, sys
    if not tabs: return
    states={p:Watch() for p in distinct(tabs)}
    print('Ctrl+C về menu. Nếu có đúng lỗi khác phiên (Code 2), gõ số trong nhóm dưới rồi Enter để báo thủ công.')
    for i,t in enumerate(tabs.values(),1): print(i,t['name'])
    inf=float("inf");due=dict.fromkeys(tabs,inf);first=set(tabs);print("Vào game rồi mà chưa đếm? Gõ +1 hoặc +all rồi Enter.")
    rest={};unblock={};anr_hits={};failures=0;read_keys=sys.stdin.isatty()
    first=set(tabs);errors={}
    frame=None;next_close=next_open=0;fallback=0
    tries={};deadline={}
    previous={}
    warned=set();sent={};accepted=set()
    import socket
    def online():
        for host in ("www.roblox.com","apis.roblox.com"):
            try:
                with socket.create_connection((host,443),timeout=3):return True
            except OSError:pass
        return False
    meter=Meter();flags={};sort_at=inf
    recovery=Recovery();seen_pid={};sort_retry=False
    strikes={};failed529={};waiting529=set()
    last.clear()
    print("\033[2J",end="")
    while True:
        try:
            now=time.monotonic()
            try:live=processes()
            except RuntimeError as e:
                problem("LGB",str(e));print("Lỗi đọc tiến trình, thử lại sau 20s",flush=True);time.sleep(20);continue
            for pkg,tab in tabs.items():
                current=live.get((tab["uid"],pkg))
                if current and seen_pid.get(pkg)!=current:
                    sort_at=min(sort_at,now+6)
                    sort_retry=True
                seen_pid[pkg]=current
            if now>=sort_at:
                sort_at=inf
                try:
                    if arrange(tabs,live) and sort_retry:
                        sort_retry=False
                        sort_at=now+15
                except RuntimeError as e:problem("Lưới",str(e));sort_at=now+120
            batch.clear();stamp0=time.time()
            ids=[live[t["uid"],p] for p,t in tabs.items() if (t["uid"],p) in live and p not in rest]
            if now>=fallback:
                try:meter.poll(ids,{live.get((t["uid"],p)) for p,t in tabs.items() if due[p]!=inf})
                except RuntimeError:
                    fallback=now+120;meter.stats.clear();problem("LGB","Dùng log riêng 120s")
            recovery.scan(tabs,live,bridge,meter,due,now,time.time())
            width=max(28,min(66,shutil.get_terminal_size().columns-5))
            out=["\033[H\033[96m╭"+"─"*(width+2)+"╮"]
            def row(x,c=0):
                x="".join(k if k.isprintable() else " " for k in x)
                out.append("│ "+f"\033[{[97,93,91,91][c]}m"+x[:width].ljust(width)+"\033[96m │")
            row(("LGB37C.2 •  2×2  •  "+str(len(tabs))+" acc").center(width))
            row(f"PID {len(ids)}/{len(tabs)} | Watch {sum(a<60 for a in recovery.age.values())}/{len(tabs)} | Kiểm tra {sum(a>=120 for a in recovery.age.values())}")
            values=[v for k,v in meter.pss.items() if k in ids and k in meter.stats]
            total=str(round(sum(v[1] for v in values)/1024)) if values else "--"
            sw=str(round(sum(v[2] for v in values)/1024)) if values and all(v[2]!=None for v in values) else "--"
            row(f"PSS {total} Swap {sw} MiB" + (f" · {len(values)}/{len(tabs)}" if width>=36 else ""))
            wide=width>=51
            d=width-41 if wide else width-19
            row("ID "+ "Tên".ljust(d)+" CPU%  PSS Swap"+(" Trạng thái      Còn lại" if wide else ""))
            for n,(p,t) in enumerate(tabs.items(),1):
                pid=live.get((t["uid"],p))
                cpu,ram,level=meter.stats.get(pid,("--","--",0))
                _,kb,sk=meter.pss.get(pid,(None,None,None)) if pid in meter.stats else (None,None,None)
                ram=str(round(kb/1024)) if kb!=None else "--"
                swap=str(round(sk/1024)) if sk!=None else "--"
                end=due[p];st=states[p]
                if p in rest:m="529 • Chờ" if p in waiting529 else "Nghỉ";end=rest[p][0]
                elif st.blocked:m="Tạm dừng";end=inf
                elif st.pending:m="Code 2";end=st.until
                elif not pid:m="Chờ mở";end=inf
                elif end!=inf and p in accepted:m="Đếm • Delta"
                elif p in warned and end==inf:m="Chờ Delta"
                elif end!=inf:m="Đang đếm"
                elif p in deadline:m="Chờ vào game";end=deadline[p]
                else:m="Chờ vào"
                if level:
                    m=["","CPU cao","Nghi treo","Treo (ANR)"][level]
                    if flags.get(p)!=level and not (level==1 and pid in meter.alerts):problem(t["name"],f"{m} {cpu}% {ram}M")
                if pid in meter.alerts and ram.isdigit() and end!=inf and p not in rest and level<2:
                    m=f"RAM +{meter.alerts[pid]}M"
                    if flags.get(p)!=4:problem(t["name"],m+" / "+ram+"M")
                    level=1;flags[p]=4
                else:flags[p]=level
                if kb!=None and kb>512000 and level==0:
                    level=1
                    if m=="Đang đếm":m="RAM >500"
                c="--:--:--"
                if end!=inf:
                    z=max(0,int(end-now+.99));c=f"{z//3600:02}:{z//60%60:02}:{z%60:02}"
                detail=f"{m:<13} {c}"
                row(f"{n:02} {t['name'][:d]:<{d}} {cpu:>4} {ram:>4} {swap:>4} "+(detail if wide else ""),level)
                if not wide:row("   "+detail,level)
            atlas_rows(row,bridge=bridge,tabs=tabs,live=live)
            row("─ Lỗi gần đây "+("· chưa có" if not recent else ""))
            for msg in recent:row(msg)
            row("+all đếm | s xếp | Ctrl+C")
            out.append("╰"+"─"*(width+2)+"╯\033[0m\033[J")
            if frame!=out:frame=out;print("\r\n".join(out),end="\r\n",flush=True)
            if read_keys and io.select([sys.stdin],[],[],0)[0]:
                try:
                    x=sys.stdin.readline()
                    if not x:read_keys=False;continue
                    x=x.strip()
                    if x.lower()=="s":sort_at=0;continue
                    for i in select(x.lstrip("+"),len(tabs)):
                        p=list(tabs)[i]
                        t=tabs[p]
                        pid=live.get((t['uid'],p))
                        if pid and x.startswith("+"):
                            due[p]=time.monotonic()+WAIT;first.discard(p);states[p].since=time.time();previous.pop(p,None)
                        elif pid: states[p].mark(pid,time.monotonic())
                except ValueError as e: print(e)
            for p in sorted(tabs,key=lambda q:(q not in first,deadline.get(q,0),due[q])):
                t=tabs[p]
                w=states[p]
                key=(t['uid'],p)
                pid=live.get(key)
                if w.blocked and time.monotonic()>=unblock.get(p,inf):
                    w.blocked=False
                    if pid:due[p]=time.monotonic()+15
                    else:first.add(p)
                if p in rest:
                    end,old=rest[p]
                    if pid==old:
                        if time.monotonic()<end+15:continue
                        w.blocked=True;unblock[p]=time.monotonic()+90
                    if not pid and time.monotonic()<end:continue
                    waiting529.discard(p)
                    del rest[p]
                    if not pid:first.add(p)
                if failed529.get(p)!=pid:failed529.pop(p,None)
                if not pid or pid!=w.pid:
                    if due[p]!=inf:problem(t['name'],'Đổi hoặc mất tiến trình')
                    due[p]=inf
                if p not in first and pid and not w.pending and not w.blocked:
                    signal=0
                    stamp=stamp0 if pid in batch else time.time()
                    try:
                        signal=code2(pid,w.since)
                        if signal==529 and p not in failed529:
                            failed529[p]=pid
                            strikes[p]=min(4,strikes.get(p,0)+1)
                            problem(t["name"],"Join Error 529")
                        elif signal in (1,2):
                            failed529.pop(p,None)
                            if signal==1:strikes.pop(p,None)
                        if signal==2:problem(t['name'],'Code 2');w.mark(pid,time.monotonic())
                        if signal==-1 and due[p]!=inf:
                            problem(t['name'],'Mất kết nối')
                            due[p]=inf;deadline[p]=time.monotonic()+5;tries[p]=0
                        if signal==1 and due[p]==inf:due[p]=time.monotonic()+WAIT;first.discard(p)
                        warned.discard(p)
                        w.since=stamp
                    except RuntimeError:
                        if p not in warned:
                            event(t['name'],'Không đọc được log. Kiểm tra tín hiệu Delta.')
                            warned.add(p)
                    if bridge:
                        source,at=bridge.signals.pop(p,(None,0))
                        if p not in failed529 and source==pid and at>=sent.get(p,inf) and signal not in (-1,2) and not w.pending and due[p]==inf:
                            due[p]=time.monotonic()+WAIT
                            strikes.pop(p,None)
                            accepted.add(p)
                            event(t["name"],"Delta xác nhận vào game")
                now=time.monotonic()
                if pid and due[p]!=inf and not w.blocked and not w.pending and meter.stats.get(pid,(0,0,0))[2]==3 and time.time()-meter.anr.get(pid,0)<45:
                    prev=anr_hits.get(p)
                    if prev and prev[0]==pid and now-prev[1]>=10 and meter.anr[pid]>prev[2]:
                        due[p]=min(due[p],now)
                        problem(t["name"],"ANR • đến lượt mở lại")
                    elif not prev or prev[0]!=pid:anr_hits[p]=(pid,now,meter.anr[pid])
                else:anr_hits.pop(p,None)
                if (bridge and pid and p not in failed529 and not w.pending and not w.blocked and p not in first
                    and due[p]!=inf and p in sent and now>=next_open and now>=next_close and now>=w.until and p in bridge.dead):
                    request=bridge.dead.get(p)
                    if (request and request[0]==pid and request[1]>=sent[p] and 0<=time.time()-request[1]<8
                        and online() and processes().get(key)==pid and bridge.dead.get(p)==request):
                        try:
                            launch(p,dict(t,_attempt=1),True)
                        except (ValueError,RuntimeError) as e:
                            problem(t["name"],str(e))
                            w.until=now+15
                            continue
                        bridge.dead.pop(p,None)
                        bridge.signals.pop(p,None)
                        sent[p]=time.time()
                        accepted.discard(p)
                        due[p]=inf
                        tries[p]=1
                        states[p]=Watch()
                        states[p].tried(time.monotonic())
                        deadline[p]=time.monotonic()+JOIN_WINDOW
                        next_close=time.monotonic()+GAP
                        next_open=max(next_open,time.monotonic()+open_gap())
                        sort_at=time.monotonic()+6
                        event(t["name"],"Auto Recovery • chưa hồi sinh sau 30s")
                        continue
                if p in failed529:
                    if now<w.until or now<next_close:continue
                    due[p]=now
                status=w.check(pid,now)
                recover=bool(pid and now<due[p]<inf and p not in first and p not in failed529
                             and not w.pending and not w.blocked and now>=w.until and recovery.confirm(p,pid,bridge))
                timed=recover or bool(pid and not w.pending and not w.blocked and now>=due[p] and now>=w.until)
                if w.pending or w.blocked:due[p]=inf;first.discard(p)
                elif timed or p in first:status="Sẵn sàng"
                elif pid:status="Chờ xác nhận vào game" if due[p]==inf else "Đang đếm"
                if not pid and not w.pending and now<deadline.get(p,0):continue
                retry=False
                if due[p]!=inf:
                    tries.pop(p,None);deadline.pop(p,None);w.tries=0
                elif not w.pending and not w.blocked and pid and p not in first:
                    if p in warned and not bridge:status="Kiểm tra thủ công"
                    elif now>=deadline.setdefault(p,now+30):
                        retry=tries.get(p,0)>0
                        status="Sẵn sàng"
                if (timed or retry) and now<next_close:continue
                if status!=previous.get(p):
                    event(t['name'],status+' | Đã thử '+str(tries.get(p,0))+' lần')
                    previous[p]=status
                if status!='Sẵn sàng' or (not timed and now<next_open): continue
                try:
                    if processes().get(key)!=pid: continue
                except RuntimeError as e:
                    event(t['name'],str(e))
                    continue
                if not online():
                    problem("LGB","Chờ mạng");print("Chờ mạng");frame=None;time.sleep(8);break
                first.discard(p)
                if timed or retry:
                    old_due=due[p]
                    due[p]=inf
                    try:
                        if not re.fullmatch(PKG,p) or packages().get(p)!=t["uid"]:raise RuntimeError("Sai gói")
                        if recover and (not recovery.confirm(p,pid,bridge) or processes().get(key)!=pid):
                            due[p]=old_due
                            continue
                        root("am","force-stop","--user","0",p)
                        if recover:
                            recovery.record(p,time.monotonic())
                            problem(t["name"],"Watch chậm + tiến trình yếu • phục hồi")
                        delay=5 if retry or recover else REST
                        if failed529.pop(p,None)==pid:
                            delay=(60,120,240,300)[strikes[p]-1]
                            waiting529.add(p)
                            if bridge:
                                bridge.dead.pop(p,None)
                                bridge.signals.pop(p,None)
                        rest[p]=(time.monotonic()+delay,pid)
                        states[p]=Watch();next_close=time.monotonic()+GAP
                        event(t["name"],f"Nghỉ {delay}s")
                    except RuntimeError as e:w.blocked=True;unblock[p]=time.monotonic()+90;event(t["name"],str(e))
                    continue
                tries[p]=tries.get(p,0)+1
                deadline[p]=time.monotonic()+JOIN_WINDOW
                next_open=time.monotonic()+open_gap()
                w.tried(time.monotonic())
                try:
                    errors.pop(p,None)
                    sent[p]=time.time();accepted.discard(p)
                    launch(p,dict(t,_attempt=tries[p]),False)
                    w.since=sent[p]
                    sort_at=time.monotonic()+6
                    event(t['name'],'Đã gửi lệnh vào game')
                except (RuntimeError,ValueError) as e:errors[p]=str(e);problem(t['name'],str(e));event(t["name"],str(e))
                due[p]=inf
                deadline[p]=time.monotonic()+JOIN_WINDOW
                next_open=time.monotonic()+open_gap()
            now=time.monotonic()
            nap=10 if all(v!=inf or states[k].blocked or k in rest for k,v in due.items()) else 4
            timers=list(due.values())+list(deadline.values())+[v[0] for v in rest.values()]+[next_open,next_close,sort_at]
            delay=min([nap]+[max(.2,x-now) for x in timers if now<x<inf])
            if bridge:
                until=time.monotonic()+delay
                while time.monotonic()<until:
                    if read_keys and io.select([sys.stdin],[],[],0)[0]:break
                    if bridge.wake.wait(min(0.4,max(0,until-time.monotonic()))):break
                bridge.wake.clear()
            elif read_keys:io.select([sys.stdin],[],[],delay)
            else:time.sleep(delay)
            failures=0
        except Exception as exc:
            import traceback
            failures=min(6,failures+1)
            where=traceback.extract_tb(exc.__traceback__)[-1]
            msg=f"{type(exc).__name__} {where.name}:{where.lineno}"
            try:event("Lỗi vòng chạy",msg)
            except OSError:pass
            problem("V37",msg)
            frame=None
            time.sleep(min(60,2**failures))


def select(value,n):
    value=value.strip().lower()
    if n<1: raise ValueError('Danh sách trống.')
    if value in ('all','*'): return list(range(n))
    result={}
    for item in value.split(','):
        m=re.fullmatch(r'(\d+)(?:\s*-\s*(\d+))?',item.strip())
        if not m: raise ValueError('Ví dụ 1,3-5 hoặc all.')
        a,b=int(m[1]),int(m[2] or m[1])
        if not 1<=a<=b<=n: raise ValueError('Số ngoài danh sách hoặc khoảng bị đảo.')
        for i in range(a-1,b): result[i]=None
    return list(result)

def manage37(k,tabs,ids):
    if k==7:return []
    if k==6:
        scan(tabs)
        return ids
    if not tabs:raise ValueError("Danh sách trống.")
    keys=list(tabs)
    for i,p in enumerate(keys,1):print(i,tabs[p]["name"],p)
    answer=input("Xóa số nào? 1,3-5 / all / Enter hủy: ").strip()
    if not answer:return ids
    remove={keys[i] for i in select(answer,len(keys))}
    for p in keys:
        if p in remove:print("−",tabs[p]["name"],p)
    if input("Xóa khỏi tool và bỏ gán link của các clone trên? [y/N] ").strip().lower()!="y":return ids
    keep={p:t for p,t in tabs.items() if p not in remove}
    write_json(HOME/"tabs.before-delete.json",tabs)
    save(keep)
    tabs.clear()
    tabs.update(keep)
    return [p for p in ids if p in tabs]

def group(tabs):
    keys=list(tabs)
    return {keys[i]:tabs[keys[i]] for i in select(input('Chọn acc (1,3-5 hoặc all): '),len(keys))}

def assign(codes,n,rotate):
    if not codes: raise ValueError('Chưa chọn link.')
    out=[]
    for i in range(n):
        j=i%len(codes)
        seq=codes[j:]+codes[:j]
        out.append(seq if rotate else seq[:1])
    return out

def target(t,retry):
    return dict(t)

def pool(tabs):
    result=json.loads(BANK.read_text()) if BANK.exists() else []
    for t in tabs.values():
        for code in t.get('links') or [t['code']]:
            if code and code not in result: result.append(code)
    return result

def label(seq,bank):
    return ' → '.join('VIP '+str(bank.index(c)+1) if c else 'Public' for c in seq)

def listing(bank,tabs):
    for i,c in enumerate(bank,1):
        used=[t['name'] for t in tabs.values() if c in (t.get('links') or [t['code']])]
        print(i,'••••'+(c[-4:] if len(c)>6 else ''),' | ', ', '.join(used) or 'Chưa gán')

def manage(tabs):
    bank=pool(tabs)
    listing(bank,tabs)
    action=input('1 Thêm nhiều link   2 Xóa link chưa gán   Enter Quay lại: ').strip()
    if action=='1':
        print('Dán mã VIP hoặc URL, mỗi dòng một link. Nhập dòng trống để lưu. Nội dung được ẩn.')
        while True:
            raw=getpass('VIP '+str(len(bank)+1)+': ').strip()
            if not raw: break
            try:
                code=vip(raw)
                if code in bank: print('Đã có VIP',bank.index(code)+1)
                else: bank.append(code)
            except ValueError as e: print(e)
    elif action=='2':
        remove=select(input('Số link muốn xóa: '),len(bank))
        used={c for t in tabs.values() for c in t.get('links') or [t['code']]}
        if any(bank[i] in used for i in remove): raise ValueError('Link đang dùng. Hãy gán lại acc trước.')
        bank=[c for i,c in enumerate(bank) if i not in remove]
    else: return
    write_json(BANK,bank)
    print('Đã lưu',len(bank),'link.')

def configure(tabs):
    chosen=group(tabs)
    bank=pool(tabs)
    listing(bank,tabs)
    raw=input('Chọn VIP (2,1 hoặc all), 0 = Public: ').strip()
    codes=[''] if raw=='0' else [bank[i] for i in select(raw,len(bank))]
    mode='1'
    if len(codes)>1:
        mode=input('1 Chia lần lượt, cố định   2 Chia và đổi link khi thử lại: ').strip()
        if mode not in ('1','2'): raise ValueError('Chưa chọn chế độ.')
    plan=assign(codes,len(chosen),mode=='2')
    updated=tabs.copy()
    for (p,t),links in zip(chosen.items(),plan):
        print(t['name'],p,'→',label(links,bank))
        updated[p]=dict(t,code=links[0],links=links)
    if input('Lưu cách gán này? [y/N] ').lower()=='y':
        write_json(BANK,bank)
        save(updated)
        tabs.update(updated)
        print('Đã lưu. Chọn 2 để theo dõi hoặc 4 để gửi link ngay.')

def manual(chosen):
    print('Đã chọn:',', '.join(t['name'] for t in chosen.values()))
    if input('Gửi link ngay cả khi tab đang chạy? [y/N] ').lower()!='y': return
    for i,(p,t) in enumerate(chosen.items()):
        if i: time.sleep(GAP)
        try:
            launch(p,t)
            event(t['name'],'Đã gửi yêu cầu thủ công')
        except (RuntimeError,ValueError) as e:errors[p]=str(e);problem(t['name'],str(e));event(t["name"],str(e))


import sys, shutil, unicodedata
def dashboard(tabs,bank,live=None):
    width=max(26,min(89,shutil.get_terminal_size().columns-1))
    inner=width-4
    color=sys.stdout.isatty() and 'NO_COLOR' not in os.environ
    def ink(s,c):
        return f'\033[1;{c}m{s}\033[0m' if color else s
    def fit(s,n):
        out=''
        for ch in unicodedata.normalize('NFC',str(s)):
            if not ch.isprintable() or unicodedata.combining(ch): continue
            if unicodedata.east_asian_width(ch) in ('W','F'): ch='?'
            out+=ch
        return out.ljust(n) if len(out)<=n else out[:n-1]+'…'
    lines=[]
    def rule(pair):
        lines.append(ink(pair[0]+'─'*(width-2)+pair[1],36))
    def row(value):
        lines.append(ink('│ ',36)+value+ink(' │',36))
    rule('╭╮')
    row(ink(fit('BEE SWARM  /  V3.3',inner),33))
    row(fit(f'{len(tabs)} acc   •   {len(bank)} VIP',inner))
    rule('├┤')
    if tabs:
        a=min(21,(inner-5)//2)
        b=inner-5-a
        def entry(i,name,server,c):
            row(ink(fit(i,3),33)+' '+fit(name,a)+' '+ink(fit(server,b),c))
        entry('#','Tài khoản','Máy chủ' if live is None else 'Tiến trình',36)
        for i,(p,t) in enumerate(tabs.items(),1):
            if live is None:
                entry(i,t['name'],label(t.get('links') or [t['code']],bank),32)
            else:
                ok=(t['uid'],p) in live
                entry(i,t['name'],'Đang chạy' if ok else 'Đã tắt',32 if ok else 31)
            if inner>=64: row(ink(fit('    '+p,inner),90))
    else: row(ink(fit('Nhấn 1 để quét',inner),32))
    if live is None:
        rule('├┤')
        items=['Quét Roblox','Theo dõi nhóm','Trạng thái','Mở lại nhóm','Xóa tab','Nhật ký','Kho link VIP','Gán link nhóm','Đặt tên acc','Thoát']
        def item(i,n):
            return ink('['+str((i+1)%10)+'] ',33 if i!=9 else 31)+fit(items[i],n-4)
        if inner>=41:
            left=(inner-3)//2
            for i in range(5): row(item(i,left)+ink(' │ ',36)+item(i+5,inner-left-3))
        else:
            for i in range(10): row(item(i,inner))
    rule('╰╯')
    print('\r'+'\r\n'.join(lines)+'\r',flush=True)

def align_terminal():
    if sys.stdout.isatty():
        import termios
        try:
            attr=termios.tcgetattr(1)
            attr[1]|=termios.OPOST|termios.ONLCR
            termios.tcsetattr(1,termios.TCSANOW,attr)
        except termios.error: pass


def scan(tabs):
 apps=packages()
 try: raw=root("cmd","package","query-activities","--components","--user","0","-a","android.intent.action.VIEW","-d","roblox://placeId="+PLACE)
 except RuntimeError: raw=""
 hits={x.strip().split("/")[0] for x in raw.splitlines() if "/" in x}
 found=sorted([p for p,u in apps.items() if u>=10000 and p not in tabs and (p in hits or "roblox" in p.lower())],key=lambda p:p not in hits)
 for i,p in enumerate(found,1): print(i,p,"[link Roblox]" if p in hits else "[kiểm tra tên]")
 if not found: print("Không thấy bản mới")
 x=input("Chọn 1,3-5 hoặc all | m thêm tay | Enter bỏ qua: ").strip()
 if x=="m": return add(tabs)
 if not x:return
 chosen=[found[i] for i in select(x,len(found))]
 if input("Chỉ chọn bản Roblox bạn tin cậy. Thêm? [y/N] ").lower()=="y":
  for p in chosen: tabs[p]=dict(name=p,uid=apps[p],code="")
  save(tabs)
  print("Đã thêm",len(chosen),"tab. Chọn 03 để chọn acc, 04 để gán VIP.")

def names(tabs):
    import xml.etree.ElementTree as ET
    for i,(p,t) in enumerate(tabs.items(),1):print(i,p,t["name"])
    x=input("Enter: quét clone mới | all hoặc số clone để lấy tên: ").strip()
    if not x:return scan(tabs)
    for i in select(x,len(tabs)):
        p=list(tabs)[i]
        print(p,"• Mở hồ sơ của chính bạn trong clone này và giữ 15 giây rồi về Termux.",flush=True)
        time.sleep(12)
        u=""
        try:
            if foreground()==p:
                raw=root("uiautomator","dump","/dev/fd/1")
                tree=ET.fromstring(raw[raw.index("<hierarchy"):raw.index("</hierarchy>")+12])
                hits={v.strip() for n in tree.iter("node") if n.get("package")==p for v in (n.get("text",""),n.get("content-desc","")) if re.fullmatch("@[A-Za-z0-9_]{3,20}",v.strip())}
                if len(hits)==1 and foreground()==p:u=hits.pop()
        except (RuntimeError,ValueError,ET.ParseError):pass
        print(p,u or "Chưa đọc được tên")
        v=input("Enter giữ tên gợi ý, nhập username để sửa, - bỏ qua: ").strip() or u
        if not v or v=="-":continue
        if not re.fullmatch("@?[A-Za-z0-9_]{3,20}",v):raise ValueError("Tên không hợp lệ")
        name="@"+v.lstrip("@")
        if any(q!=p and t["name"].lstrip("@").lower()==name[1:].lower() for q,t in tabs.items()):raise ValueError("Tên đã có ở clone khác")
        tabs[p]["name"]=name
        save(tabs)


import threading, secrets
from http.server import BaseHTTPRequestHandler,HTTPServer
class Bridge(HTTPServer):
    def __init__(self,tabs):
        self.tabs=tabs
        self.key='/'+secrets.token_hex(16)+'/'
        self.signals={}
        self.watch={}
        self.dead={}
        self.wake=threading.Event()
        super().__init__(('127.0.0.1',0),Receiver)
    def sender(self,port):
        # IPv4 and IPv4-mapped IPv6 loopback, client side only.
        ids=set()
        for line in root('sh','-c','cat /proc/net/tcp /proc/net/tcp6 2>/dev/null || :').splitlines():
            f=line.split()
            if len(f)<8 or f[3]!='01':continue
            for ip in ('0100007F','0000000000000000FFFF00000100007F'):
                if f[1]==f'{ip}:{port:04X}' and f[2]==f'{ip}:{self.server_port:04X}':ids.add(f[7])
        matches=[p for p,t in self.tabs.items() if str(t['uid']) in ids]
        return matches[0] if len(matches)==1 else None
    def script(self):
        return """task.spawn(function()
 if not game:IsLoaded() then game.Loaded:Wait() end
 local send=request or http_request or (syn and syn.request)
 if type(send)~="function" then return end
 local pl=game:GetService("Players").LocalPlayer
 while not pl do task.wait(0.5) pl=game:GetService("Players").LocalPlayer end
 task.spawn(function()
  local since,armed,notified,last=false,false,false,-100
  local function report(kind)
   local ok,res=pcall(send,{Url="http://127.0.0.1:PORTKEY"..tostring(game.PlaceId).."/"..kind,Method="GET"})
   return ok and res and res.StatusCode==200
  end
  while task.wait(0.5) do
   local ch=pl.Character
   local hum=ch and ch:FindFirstChildOfClass("Humanoid")
   local now=os.clock()
   if hum and hum.Health>0 then
    if last>=0 then report("alive") end
    armed,since,notified,last=true,false,false,-100
   elseif (hum and hum.Health<=0) or armed then
    since=since or now
    if now-since>=15 and not notified then
     notified=true
     warn("[Auto Recovery] Chờ hồi sinh 15s")
    end
    if now-since>=30 and now-last>=5 then
     last=now
     report("dead")
    end
   end
  end
 end)
 while not (pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")) do
  task.wait(1)
  pl=game:GetService("Players").LocalPlayer
 end
 task.spawn(function()
  local file="atlas-watch-"..pl.UserId..".txt"
  while task.wait(15) do
   local ok,data=pcall(function() return readfile(file) end)
   local stamp,msg
   if ok and type(data)=="string" and #data<=512 then
    stamp,msg=data:match("^(%d+)|([^|]+)|%d+")
   end
   local url="http://127.0.0.1:PORTKEY"..game.PlaceId.."/watch/"..pl.UserId.."/"..(stamp or "0").."/"..game:GetService("HttpService"):UrlEncode(msg or "NA")
   local sent,res=pcall(send,{Url=url,Method="GET"})
   if sent and res and res.StatusCode==403 then task.wait(15) end
  end
 end)
 for i=1,6 do
  local ok,res=pcall(send,{Url="http://127.0.0.1:PORTKEY"..tostring(game.PlaceId),Method="GET"})
  if ok and res and res.StatusCode==200 then break end
  task.wait(3)
 end
end)""".replace('PORTKEY',str(self.server_port)+self.key)
class Receiver(BaseHTTPRequestHandler):
    timeout=2
    def log_message(self,*args):pass
    def do_GET(self):
        b=self.server
        result=403
        match=re.fullmatch(b.key+r'([1-9][0-9]{0,19})(?:/(dead|alive)|/watch/([0-9]{1,20})/([0-9]{1,12})/([^/?]{1,768}))?',self.path)
        if match:
            at=time.time()
            try:
                p=b.sender(self.client_address[1])
                if p:
                    t=b.tabs[p]
                    if t.get('code','').startswith('https://') or match[1]==str(t.get('place',PLACE)):
                        pid=processes().get((t['uid'],p))
                        if pid:
                            if match[3]:
                                from urllib.parse import unquote_plus
                                msg=unquote_plus(match[5])
                                stamp=int(match[4])
                                if msg.isprintable() and stamp<=at+5:
                                    b.watch[p]=(pid,match[3],stamp,msg[:48],at)
                            elif match[2]=="dead":
                                b.dead[p]=(pid,at)
                                b.wake.set()
                            else:
                                b.dead.pop(p,None)
                                if not match[2]:b.signals[p]=(pid,at)
                            result=200
            except RuntimeError:pass
        try:
            self.send_response(result)
            self.end_headers()
        except OSError:pass

def start34(a):
    try:b=Bridge(a)
    except OSError:
        print("Không mở được cổng nội bộ, dùng log")
        fps28(a);return run(a)
    with b:
        th=threading.Thread(target=b.serve_forever,daemon=True)
        th.start()
        try:
            fps28(a,b.script())
            run(a,bridge=b)
        finally:b.shutdown();th.join()

def fps28(a,notify=""):
    base="/storage/emulated/0/"
    lua="if type(setfpscap)==\"function\" then local ok=pcall(setfpscap,10) print(\"LGB32 10 FPS\",ok) else warn(\"LGB32: no setfpscap\") end"
    lua += ' task.delay(3,function() if type(getfpscap)=="function" then pcall(function() game:GetService("StarterGui"):SetCore("SendNotification",{Title="LGB V32",Text="FPS Limit: "..tostring(getfpscap()),Duration=10}) end) end end)'
    def add(d):
        if not root("sh","-c",'test -d "$1" && echo y || :',"sh",d).strip():return ""
        names=root("ls","-1",d).splitlines()
        if notify:
            path=d+"/LGB34_join.lua"
            root("sh","-c",'set -e; set -C; f="$1.tmp.$$"; printf "%s" "$2" > "$f"; mv -f "$f" "$1"',"sh",path,notify)
        files=[x for x in ("LGB32_10.lua","LGB30_15.lua","LGB29_30.lua","LGB28_30.lua") if x in names]
        if len(files)>1:return "Nhiều file FPS, giữ nguyên"
        f=d+"/"+(files or ["LGB32_10.lua"])[0]
        old=""
        if files:
            old=root("sh","-c",'[ -f "$1" ] && [ ! -L "$1" ] && cat "$1"',"sh",f).strip()
            if old==lua:return "OK"
            valid=[lua.replace("LGB32","LGB"+v).replace("V32","V"+v).replace("setfpscap,10","setfpscap,"+n).replace("10 FPS",n+" FPS") for v in ("28","29","30") for n in ("15","20","30")]
            if old not in valid and old not in [x.split(" task.delay")[0] for x in valid]:return "Giữ file tùy chỉnh"
        return root("sh","-c",r"""set -e; set -C; tmp="$1.tmp.$$"; echo "$2" > "$tmp"; if [ -L "$1" ] || { [ -e "$1" ] && [ "$(cat "$1")" != "$3" ]; }; then rm -f "$tmp"; echo Conflict; exit; fi; mv "$tmp" "$1"; echo OK""","sh",f,lua,old).strip()
    def scan(ds):
        for d in ds:
            r=add(d)
            if r:print(r,d);return True
        return False
    try:
        u=packages();missing=[]
        for p,t in a.items():
            if re.fullmatch(PKG,p) and u.get(p)==t["uid"]:
                d=base+"Android/data/"+p+"/files/"
                if not scan(d+x for x in ("Delta/Autoexecute","Autoexecute","Delta/Autoexec","Autoexec")):missing.append(p)
        if missing:
            print("Thiếu thư mục riêng:",*missing)
            if not scan(base+"Delta/"+x for x in ("Autoexecute","Autoexec")):print("Chưa thấy Auto Execute")
    except RuntimeError as e:print(e)
    time.sleep(2)

def main():
    align_terminal()
    os.umask(0o077)
    HOME.mkdir(mode=0o700,exist_ok=True)
    lock=(HOME/'lock').open('a')
    try: fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    except BlockingIOError: return print('Tool đang chạy ở phiên Termux khác.')
    if root('id','-u').strip()!='0': return print('Termux chưa có quyền root.')
    try:os.nice(8)
    except OSError:pass
    try:
        root("wm","size","180x320");root("wm","density","80")
    except RuntimeError as e:print(e)
    for k in ("window_animation_scale","transition_animation_scale","animator_duration_scale"):root("settings","put","global",k,"0")
    try:
        for key in ("peak_refresh_rate","min_refresh_rate"):root("settings","put","system",key,"30.0")
    except RuntimeError as e:print(e)
    tabs=json.loads(CONFIG.read_text()) if CONFIG.exists() else {}
    global WAIT,REST
    rf=HOME/"rest.json"
    REST=json.loads(rf.read_text()) if rf.exists() else 30
    f=HOME/"chon.json"
    ids,WAIT=json.loads(f.read_text()) if f.exists() else [list(tabs),60]
    while True:
        try:
            a={p:tabs[p] for p in ids if p in tabs}
            b=pool(tabs)
            align_terminal()
            w=max(24,min(54,shutil.get_terminal_size().columns-5))
            def line(x):print(x,end="\r\n")
            def bar(x):line(x[0]+"─"*(w+2)+x[1])
            def row(x):line("│ "+fit(x,w)+" │")
            def fit(x,n):
                x="".join(c if c.isprintable() and unicodedata.east_asian_width(c) not in "WF" else "?" for c in unicodedata.normalize("NFC",x))
                return x.ljust(n) if len(x)<=n else x[:n-1]+"…"
            print("\033[2J\033[H\033[96m",end="")
            bar("╭╮")
            for x in ("██   ████ ███ ","██   █    █  █","██   █ ██ ███ ","██   █  █ █  █","████ ████ ███ "):row(x.center(w))
            row(f"{len(a)}/{len(tabs)} acc  Chơi {WAIT}s | Nghỉ {REST}s".center(w))
            bar("├┤")
            d=min(17,(w-15)//2)
            def account(no,p,u,sv):
                if w<40:
                    row(no+fit(p,w-14)+"  "+sv)
                    row("     "+u)
                else:row(no+fit(p,d)+" "+fit(u,w-d-15)+"  "+sv)
            account("No   ","Clone","Username","Máy chủ")
            for n,(p,t) in enumerate(tabs.items(),1):
                u=t["name"] if t["name"]!=p else "Chưa có tên"
                account(f"{n:02} "+("+ " if p in a else "- "),p,u,label([t["code"]],b) if t.get("place") else "Mục 04")
            bar("├┤")
            row("LGB37C.2  Auto Sort 2x2")
            for n,x in enumerate(["Start auto rejoin","Clone / Username","Setup package to run","Setup game and private sv","Xóa clone khỏi tool","Quét clone mới","Bỏ chọn tất cả"],1):row(f"{n:02}   {x}")
            bar("╰╯")
            k=int(input("\033[0mChọn (0 thoát): "))
            if k==0:return
            if k==1 and a:
                for p in list(a):
                    try:routes_for(a[p])
                    except ValueError:
                        print(p,"Bỏ qua • cần đặt lại mục 04");del a[p]
                if not a:raise ValueError("Chưa có đích hợp lệ ở mục 04")
                line("V37C.2 Smart Join | Đóng sau "+str(WAIT)+"s | Mở lại sau "+str(REST)+"s")
                n=int(input(f"1/2 Chơi bao lâu thì ĐÓNG (giây) [{WAIT}]: ").strip() or WAIT)
                r=int(input(f"2/2 Đợi bao lâu rồi MỞ LẠI (giây) [{REST}]: ").strip() or REST)
                if n<1 or r<0:raise ValueError("Thời gian không hợp lệ")
                WAIT,REST=n,r
                write_json(f,[ids,n]);write_json(rf,r)
                try:
                    subprocess.run(["termux-wake-lock"],timeout=6,check=True)
                except (OSError,subprocess.SubprocessError):print("Không lấy được wake lock")
                try:start34(a)
                finally:
                    try:subprocess.run(["termux-wake-unlock"],timeout=6)
                    except (OSError,subprocess.SubprocessError):pass
            if k==1 and not a:input("Quét ở 06, chọn acc ở 03. Enter để quay lại.")
            if k==2:names(tabs)
            if k==3:ids=list(group(tabs))
            if k in (5,6,7):ids=manage37(k,tabs,ids)
            if k==4:
                g=group(tabs)
                v=input("Link Share / VIP / Place ID: ").strip()
                if not v:continue
                game,c=destination(v)
                print(game,*g)
                if input("Lưu? y/N: ").lower()=="y":
                    for t in g.values():t.update(place=game,code=c,links=[c],source35=v)
                    save(tabs)
            write_json(f,[ids,WAIT])
        except KeyboardInterrupt:print("Menu")
        except (ValueError,RuntimeError) as e:print(e);input("Enter để quay lại")
if __name__=="__main__":
    try:main()
    except RuntimeError as e:sys.exit(str(e))
