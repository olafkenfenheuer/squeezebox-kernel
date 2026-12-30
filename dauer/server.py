# Gegenstelle fuer den Dauerlauf: /daten (2 MB fest), /player, /log?...  Nur fuers Heimnetz.
import http.server,hashlib,os,re,sys,time,urllib.parse
D=os.path.dirname(os.path.abspath(__file__)); BIND,PLAYER=sys.argv[1:3]
# nur diese Adressen duerfen zugreifen: ERLAUBT="IP [IP]" in dauer.conf
ERLAUBT=tuple(re.search(r'^ERLAUBT="?([^"\n]+)',open(D+'/dauer.conf').read(),re.M)[1].split())
p=D+'/daten.bin'
if not os.path.exists(p): open(p,'wb').write(os.urandom(2<<20))
daten=open(p,'rb').read(); player=open(PLAYER,'rb').read()
print('daten',hashlib.md5(daten).hexdigest(),'player',hashlib.md5(player).hexdigest(),flush=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        if s.client_address[0] not in ERLAUBT: return s.send_error(403)
        if s.path.startswith('/log?'):
            b=b'ok'; print(time.strftime('%H:%M:%S'),urllib.parse.unquote_plus(s.path[5:])[:300],flush=True)
        elif s.path=='/phase': b=open(D+'/phase.txt','rb').read()
        elif s.path=='/cmd': b=open(D+'/cmd.sh','rb').read()
        elif s.path=='/schrift.tar': b=open(D+'/schrift.tar','rb').read()
        elif s.path=='/ton.tar': b=open(D+'/ton.tar','rb').read()
        elif s.path=='/daten': b=daten
        elif s.path=='/player': b=player
        else: return s.send_error(404)
        s.send_response(200); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def log_message(s,*a): pass
def bilder():   # Port 8098: "name\n" + Rohdaten des Bildspeichers
    import socket,re
    l=socket.create_server((BIND,8098))
    while True:
        c,a=l.accept()
        with c:
            if a[0] not in ERLAUBT: continue
            c.settimeout(15); d=b''
            try:
                while len(d)<400000:
                    x=c.recv(65536)
                    if not x: break
                    d+=x
            except OSError: continue
            n,_,d=d.partition(b'\n'); n=re.sub(r'[^a-z0-9]','',n[:20].decode('ascii','replace'))
            open(f'{D}/bild-{n}.raw','wb').write(d); print(time.strftime('%H:%M:%S'),'BILD',n,len(d),flush=True)
import threading; threading.Thread(target=bilder,daemon=True).start()
http.server.ThreadingHTTPServer((BIND,8099),H).serve_forever()
