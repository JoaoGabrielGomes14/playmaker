"""Android binary manifest and APK Signature Scheme v2 (Android 8+)."""
import hashlib,subprocess,os
from struct import pack,unpack_from
from io import BytesIO
from zipfile import ZipFile
from dex import words,ints
from activity import activity

def manifest():
    # android.R.attr resource IDs in ascending order
    attrs={'label':1,'name':3,'exported':16,'minSdkVersion':0x20c,'versionCode':0x21b,
           'versionName':0x21c,'targetSdkVersion':0x270,'allowBackup':0x280}
    pool=list(attrs)
    def ref(s):
        if s not in pool:pool.append(s)
        return pool.index(s)
    def chunk(tag,header,body):
        return words(tag,8+len(header))+ints(8+len(header)+len(body))+header+body
    nil=0xffffffff
    ns=ref('http://schemas.android.com/apk/res/android')
    prefix=ref('android')
    line=ints(1,nil)
    nodes=[chunk(0x100,line,ints(prefix,ns))]
    def tag(element,**args):
        attrs_data=b''
        for k,v in sorted(args.items(),key=lambda i:attrs.get(i[0],0xffffffff)):
            typ=18 if type(v)==bool else 16 if type(v)==int else 3
            val=ref(v) if typ==3 else int(v)
            attrs_data+=ints(ns if k in attrs else nil,ref(k),val if typ==3 else nil,8+(typ<<24),val)
        nodes.append(chunk(0x102,line,ints(nil,ref(element))+words(20,20,len(args),0,0,0)+attrs_data))
    def end(name):nodes.append(chunk(0x103,line,ints(nil,ref(name))))
    tag('manifest',package='org.playmaker',versionCode=1,versionName='1.0')
    tag('uses-sdk',minSdkVersion=26,targetSdkVersion=34)
    end('uses-sdk')
    tag('application',label='Playmaker',allowBackup=False)
    tag('activity',**{'name':'org.playmaker.Main','exported':True})
    tag('intent-filter')
    for el,v in [('action','android.intent.action.MAIN'),('category','android.intent.category.LAUNCHER')]:
        tag(el,**{'name':v});end(el)
    for t in ['intent-filter','activity','application','manifest']:end(t)
    nodes.append(chunk(0x101,line,ints(prefix,ns)))
    offsets=[];text=b''
    for s in pool:
        offsets.append(len(text))
        text+=words(len(s))+s.encode('utf-16le')+words(0)
    text+=bytes(-len(text)%4)
    strings=chunk(1,ints(len(pool),0,0,28+len(pool)*4,0),ints(*offsets)+text)
    resources=chunk(0x180,b'',ints(*(0x01010000+v for v in attrs.values())))
    return chunk(3,b'',strings+resources+b''.join(nodes))

def openssl(*cmd,data=None):
    return subprocess.run(['openssl',*cmd],input=data,stdout=subprocess.PIPE,check=True).stdout

def digest(parts):
    chunks=[]
    for part in parts:
        for i in range(0,len(part),1048576):
            buf=part[i:i+1048576]
            chunks.append(hashlib.sha256(b'\xa5'+ints(len(buf))+buf).digest())
    return hashlib.sha256(b'\x5a'+ints(len(chunks))+b''.join(chunks)).digest()

def lp(buf):return ints(len(buf))+buf
def long(n):return pack('<Q',n)
def sign(zipdata,key,cert):
    pos=unpack_from('<I',zipdata,len(zipdata)-6)[0]
    contents,directory,eocd=zipdata[:pos],zipdata[pos:-22],zipdata[-22:]
    value=digest([contents,directory,eocd])
    algorithm=ints(0x103)
    signed=lp(lp(algorithm+lp(value)))+lp(lp(cert.read_bytes()))+lp(b'')
    sig=openssl('dgst','-sha256','-sign',key,data=signed)
    pub=openssl('pkey','-in',key,'-pubout','-outform','DER')
    signer=lp(signed)+lp(lp(algorithm+lp(sig)))+lp(pub)
    pair=ints(0x7109871a)+lp(lp(signer))
    size=long(len(pair)+32)
    block=size+long(len(pair))+pair+size+b'APK Sig Block 42'
    return contents+block+directory+eocd[:16]+ints(pos+len(block))+eocd[20:]

def build(root,out,archive,assets):
    directory=root/'.signing'
    directory.mkdir(mode=0o700,exist_ok=True)
    key,cert=directory/'key.pem',directory/'cert.der'
    if not key.exists() and not cert.exists():
        openssl('genpkey','-algorithm','RSA','-out',key,'-quiet')
        openssl('req','-new','-x509','-key',key,'-days','10000','-subj','/CN=Playmaker/','-outform','DER','-out',cert)
    files={'AndroidManifest.xml':manifest(),'classes.dex':activity(),**{'assets/'+k:v for k,v in assets.items()}}
    result=sign(archive(files),key,cert)
    with ZipFile(BytesIO(result)) as z:
        assert not z.testzip() and all(z.read(k)==v for k,v in files.items())
    path=out/'Playmaker.apk'
    path.write_bytes(result)
    print(path)
