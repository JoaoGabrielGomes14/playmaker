"""Offline builders for the shared Playmaker application."""
from pathlib import Path
from base64 import b64encode,b64decode
from io import BytesIO
from zipfile import ZipFile,ZIP_DEFLATED
from struct import pack
import sys, zlib
root=Path(__file__).resolve().parent
out=root/'dist'
out.mkdir(exist_ok=True)
sys.path.insert(0,str(root/'packaging'))
assets={f.name:f.read_bytes() for f in (root/'app').iterdir() if f.is_file()}

def archive(files):
    stream=BytesIO()
    with ZipFile(stream,'w',ZIP_DEFLATED) as z:
        for name,data in sorted(files.items()):
            z.writestr(name,data)
    return stream.getvalue()

def icon():
    def pixel(x,y):
        x,y=x-32,y-32
        if x*x+y*y>940:return bytes(4)
        if abs(x)<1.5 or abs(y)<1.5 or abs(abs(x)-12-y*y/53)<1.6:return bytes([255]*4)
        return bytes([7,121,100,255])
    def chunk(name,data):return pack('>I',len(data))+name+data+pack('>I',zlib.crc32(name+data))
    raw=b''.join(b'\0'+b''.join(pixel(x,y) for x in range(64)) for y in range(64))
    png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',pack('>IIBBBBB',64,64,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')
    return pack('<HHHBBBBHHII',0,1,1,64,64,0,0,1,32,len(png),22)+png

def windows():
    data=archive({**assets,'playmaker.ico':icon()})
    script=(root/'packaging/install.ps1').read_text()
    stub="""@echo off
setlocal
set "PLAYMAKER_SETUP=%~f0"
powershell.exe -NoProfile -Command "$parts=[IO.File]::ReadAllText($env:PLAYMAKER_SETUP) -split '(?m)^---\\r?\\n'; $payload=$parts[2]; & ([scriptblock]::Create($parts[1]))"
if errorlevel 1 pause
exit /b
---
"""
    path=out/'Playmaker-Setup.cmd'
    path.write_bytes((stub+script+'---\n'+b64encode(data).decode()+'\n').replace('\n','\r\n').encode('ascii'))
    with ZipFile(BytesIO(b64decode(path.read_bytes().split(b'\r\n---\r\n')[-1]))) as z:
        assert not z.testzip() and all(z.read(k)==v for k,v in assets.items())
    print(path)

if __name__=='__main__':
    windows()
    if '--windows' not in sys.argv:
        from android import build
        build(root,out,archive,assets)
