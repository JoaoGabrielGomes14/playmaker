"""Check the signed file itself, independently parsing its v2 records."""
from struct import unpack_from
from pathlib import Path
from zipfile import ZipFile
from subprocess import check_output
from tempfile import TemporaryDirectory
import hashlib,zlib,sys
sys.path.insert(0,'packaging')
from android import digest,ints
def u(buf,i=0):return unpack_from('<I',buf,i)[0]
def records(buf):
    while buf:
        n=u(buf)
        assert n<=len(buf)-4
        yield buf[4:n+4]
        buf=buf[n+4:]
path=Path('dist/Playmaker.apk')
data=path.read_bytes()
end=u(data,len(data)-6)
assert data[end-16:end]==b'APK Sig Block 42'
size=unpack_from('<Q',data,end-24)[0]
start=end-size-8
assert u(data,start)==size and u(data,start+16)==0x7109871a
[signers]=records(data[start+20:end-24])
[signer]=records(signers)
body,signatures,pub=records(signer)
hashes,certs,attrs=records(body)
[cert]=records(certs)
[algo_sig]=records(signatures)
[algo_hash]=records(hashes)
assert u(algo_sig)==u(algo_hash)==0x103
[sig]=records(algo_sig[4:])
[expected]=records(algo_hash[4:])
assert digest([data[:start],data[end:-22],data[-22:-6]+ints(start)+data[-2:]])==expected
with TemporaryDirectory() as td:
    pem=check_output(['openssl','x509','-inform','DER','-pubkey','-noout'],input=cert)
    assert check_output(['openssl','pkey','-pubin','-outform','DER'],input=pem)==pub
    key=Path(td)/'public.pem';key.write_bytes(pem)
    signature=Path(td)/'signature';signature.write_bytes(sig)
    print(check_output(['openssl','dgst','-sha256','-verify',key,'-signature',signature],input=body).decode())
with ZipFile(path) as z:
    dex=z.read('classes.dex')
    assert u(dex,8)==zlib.adler32(dex[12:]) and dex[12:32]==hashlib.sha1(dex[32:]).digest()
    assert u(dex,32)==len(dex)
    pos=u(dex,52)
    sections=[unpack_from('<HHII',dex,pos+4+i*12) for i in range(u(dex,pos))]
    assert [s[-1] for s in sections]==sorted(s[-1] for s in sections)
    xml=z.read('AndroidManifest.xml')
    assert u(xml,4)==len(xml)
    i=8
    while i<len(xml):
        size=u(xml,i+4)
        assert size>0 and not size%4
        i+=size
    assert i==len(xml)
print('Signature, package digest, DEX checksum, map and manifest chunks passed')
code=next(s for s in sections if s[0]==0x2001)
addr=code[-1]
writes=0
for i in range(code[2]):
    addr=(addr+3)&~3
    count=u(dex,addr+12)
    start=addr+16
    end=start+2*count
    pc=start
    while pc<end:
        op=dex[pc]
        assert op in [10,12,13,14,15,17,19,26,34,50,51,84,91,110,111,112,113,114],hex(op)
        if op==91:writes+=1
        if op==0x33:assert dex[pc+1]==0x0a
        pc+=6 if op>=110 else 4 if op>=19 else 2
    assert pc==end
    addr=end
    if unpack_from("<H",dex,start-10)[0]:
        addr=((end+3)&~3)+8
        for field in range(4):
            while dex[addr]&128:addr+=1
            addr+=1
assert writes==2
