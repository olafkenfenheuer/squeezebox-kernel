import sys,struct
d=open(sys.argv[1],'rb').read(); sig,start,size=struct.unpack('<III',d[:12]); b=d[12:]
if sig!=0x43474244: sys.exit(f'kein Protokoll (sig {sig:#x})')
print(f'[start={start} size={size}]'); print((b[start:size]+b[:start] if size>=len(b) else b[:size]).decode('utf-8','replace'))
