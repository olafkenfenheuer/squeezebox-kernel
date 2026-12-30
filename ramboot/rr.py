# rr.py IP put QUELLE ZIEL | rr.py IP run BEFEHL   (RADIO_PASS: SSH-Passwort, sonst das ab Werk)
import paramiko,os,sys,socket,hashlib
def conn(ip):
    s=socket.create_connection((ip,22),10); t=paramiko.Transport(s); o=t.get_security_options()
    o.ciphers=('aes128-cbc','3des-cbc'); o.digests=('hmac-sha1','hmac-md5')
    o.kex=('diffie-hellman-group14-sha1','diffie-hellman-group1-sha1'); o.key_types=('ssh-rsa',)
    t.start_client(timeout=20); t.auth_password('root',os.environ.get('RADIO_PASS','1234')); return t
def run(t,cmd,data=None):
    c=t.open_session(); c.settimeout(60); c.exec_command(cmd)
    if data is not None: c.sendall(data); c.shutdown_write()
    out=b''
    while True:
        d=c.recv(65536)
        if not d: break
        out+=d
    return out
t=conn(sys.argv[1])
if sys.argv[2]=='put':
    d=open(sys.argv[3],'rb').read(); z=sys.argv[4]
    run(t,f'cat > {z}',d); ok=run(t,f'md5sum {z}; chmod 755 {z}').decode().startswith(hashlib.md5(d).hexdigest())
    print(z,'ok' if ok else 'MD5 FALSCH'); sys.exit(not ok)
sys.stdout.buffer.write(run(t,sys.argv[3])); t.close()
