"""Single-class DEX 035 writer for the Playmaker Android activity.

Encoding follows https://source.android.com/docs/core/runtime/dex-format .
Only the instructions used by the activity are supported.
"""
import hashlib,zlib
from struct import pack

def words(*v):return pack('<'+'H'*len(v),*v)
def ints(*v):return pack('<'+'I'*len(v),*v)
def leb(n):
    assert n>=0
    return bytes([n]) if n<128 else bytes([128|(n&127)])+leb(n>>7)

def short(t):return 'L' if t[0]=='[' else t[0]
def shorty(proto):return ''.join(map(short,proto))

class Dex:
    def __init__(self,name,parent):
        self.name,self.parent=name,parent
        self.types={name,parent,'Landroid/webkit/JavascriptInterface;','Ljava/lang/Exception;'}
        self.strings=set()
        self.methods=set()
        self.fields=set()
        self.code={}
        self.bridge=[]
    def method(self,owner,name,ret,*args):
        sig=(ret,*args)
        self.types.update((owner,*sig))
        self.strings.update([name,shorty(sig)])
        ref=owner,name,sig
        self.methods.add(ref)
        return ref
    def field(self,name,t):
        self.types.add(t)
        self.strings.add(name)
        self.fields.add((name,t))
        return name,t
    def define(self,name,ret,*args,bridge=False):
        self.current=self.method(self.name,name,ret,*args)
        self.body=[]
        self.code[self.current]=self.body
        if bridge:self.bridge.append(self.current)
    def emit(self,*op):self.body.append(op)
    def string(self,r,value):
        self.strings.add(value)
        self.emit(0x1a+r*256,('s',value))
    def new(self,r,t):
        self.types.add(t)
        self.emit(0x22+r*256,('t',t))
    def call(self,op,regs,owner,name,ret,*args,out=None):
        assert len(regs)==len(args)+1 and len(regs)<=5
        ref=self.method(owner,name,ret,*args)
        rr=sum(r<<(4*i) for i,r in enumerate(regs))
        self.emit(op+len(regs)*4096+(rr>>16)*256,('m',ref),rr&65535)
        if out is not None:self.emit((0xc if short(ret)=='L' else 0xa)+256*out)
    def build(self):
        strings=sorted(self.types|self.strings)
        types=sorted(self.types)
        protos=sorted(set(m[2] for m in self.methods))
        fields=sorted(self.fields)
        methods=sorted(self.methods)
        tables={'s':strings,'t':types,'f':fields,'m':methods}
        si,ti,mi=strings.index,types.index,methods.index
        sections=[(0,1,0)]
        offset=112
        hdr=b''
        for k,table,size in [(1,strings,4),(2,types,4),(3,protos,12),(4,fields,8),(5,methods,8),(6,[self.name],32)]:
            sections.append((k,len(table),offset))
            hdr+=ints(len(table),offset)
            offset+=size*len(table)
        data=bytearray()
        def pos():return offset+len(data)
        def align():data.extend(bytes(-pos()%4))
        def section(k,n):
            sections.append((k,n,pos()))
            return pos()
        section(0x2002,len(strings))
        ids=b''
        for s in strings:
            ids+=ints(pos())
            data.extend(leb(len(s))+s.encode('ascii')+b'\0')
        ids+=ints(*map(si,types))
        lists=sorted(set(p[1:] for p in protos if len(p)>1))
        align();section(0x1001,len(lists))
        addresses={():0}
        for params in lists:
            addresses[params]=pos()
            data.extend(ints(len(params))+words(*map(ti,params)))
            align()
        for p in protos:ids+=ints(si(shorty(p)),ti(p[0]),addresses[p[1:]])
        for name,t in fields:ids+=words(ti(self.name),ti(t))+ints(si(name))
        for owner,name,p in methods:ids+=words(ti(owner),protos.index(p))+ints(si(name))
        annotation=section(0x2004,1)
        data.extend(b'\x01'+leb(ti('Landroid/webkit/JavascriptInterface;'))+b'\0')
        align();aset=section(0x1003,1)
        data.extend(ints(1,annotation))
        directory=section(0x2006,1)
        data.extend(ints(0,0,len(self.bridge),0))
        for ref in sorted(self.bridge):data.extend(ints(mi(ref),aset))
        section(0x2001,len(self.code))
        loc={}
        for ref,ops in sorted(self.code.items()):
            align();loc[ref]=pos()
            labels={};pc=0
            for op in ops:
                if isinstance(op[0],str):labels[op[0]]=pc
                else:pc+=len(op)
            guarded='catch' in labels
            data.extend(words(12,len(ref[2]),5,int(guarded))+ints(0,pc))
            cur=0
            for op in ops:
                if isinstance(op[0],str):continue
                for x in op:
                    if isinstance(x,str):x=(labels[x]-cur)&65535
                    if isinstance(x,tuple):x=tables[x[0]].index(x[1])
                    data.extend(words(x))
                cur+=len(op)
            if guarded:
                align()
                data.extend(ints(0)+words(labels['catch'],1)+leb(1)+leb(1)+leb(ti('Ljava/lang/Exception;'))+leb(labels['catch']))
        cls=section(0x2000,1)
        ids+=ints(ti(self.name),1,ti(self.parent),0,0xffffffff,directory,cls,0)
        data.extend(leb(0)+leb(len(fields))+leb(1)+leb(len(loc)-1))
        for i in range(len(fields)):data.extend(leb(int(i>0))+leb(2))
        for constructor in (True,False):
            last=0
            for ref in sorted(loc):
                if (ref[1]=='<init>')!=constructor:continue
                data.extend(leb(mi(ref)-last)+leb(0x10001 if constructor else 1)+leb(loc[ref]))
                last=mi(ref)
        align();mapping=section(0x1000,1)
        data.extend(ints(len(sections)))
        for k,n,addr in sections:data.extend(ints(k,n,addr))
        body=ints(pos(),112,0x12345678,0,0,mapping)+hdr+ints(len(data),offset)+ids+data
        assert len(body)+32==pos()
        signed=hashlib.sha1(body).digest()+body
        return b'dex\n035\0'+ints(zlib.adler32(signed))+signed
