"""Android shell. Each method uses 12 registers with arguments at the top."""
from dex import Dex

MAIN='Lorg/playmaker/Main;'
ACT='Landroid/app/Activity;'
WEB='Landroid/webkit/WebView;'
CONF='Landroid/webkit/WebSettings;'
CTX='Landroid/content/Context;'
PREF='Landroid/content/SharedPreferences;'
EDIT='Landroid/content/SharedPreferences$Editor;'
INTENT='Landroid/content/Intent;'
URI='Landroid/net/Uri;'
RES='Landroid/content/ContentResolver;'
OUT='Ljava/io/OutputStream;'
IN='Ljava/io/InputStream;'
SCAN='Ljava/util/Scanner;'
STR='Ljava/lang/String;'
OBJ='Ljava/lang/Object;'
VOID='V'
VIRTUAL,SUPER,DIRECT,INTERFACE=0x6e,0x6f,0x70,0x72

def activity():
    d=Dex(MAIN,ACT)
    call,emit,string=d.call,d.emit,d.string
    def put(r,obj,f):emit(0x59+r*256+obj*4096,('f',f))
    def get(r,obj,f):emit(0x54+r*256+obj*4096,('f',f))
    def const(r,n):emit(0x13+r*256,n&65535)
    def js():
        get(6,8,web)
        const(7,0)
        call(VIRTUAL,[6,5,7],WEB,'evaluateJavascript',VOID,STR,'Landroid/webkit/ValueCallback;')
        emit(0xe)
    web=d.field('web',WEB)
    pending=d.field('pending',STR)
    d.define('<init>',VOID)
    call(DIRECT,[11],ACT,'<init>',VOID)
    emit(0xe)
    d.define('onCreate',VOID,'Landroid/os/Bundle;')
    call(SUPER,[10,11],ACT,'onCreate',VOID,'Landroid/os/Bundle;')
    const(2,1)
    call(VIRTUAL,[10,2],ACT,'requestWindowFeature','Z','I')
    d.new(0,WEB)
    call(DIRECT,[0,10],WEB,'<init>',VOID,CTX)
    put(0,10,web)
    call(VIRTUAL,[0],WEB,'getSettings',CONF,out=1)
    call(VIRTUAL,[1,2],CONF,'setJavaScriptEnabled',VOID,'Z')
    const(2,0)
    for name in ['setAllowFileAccess','setAllowContentAccess']:
        call(VIRTUAL,[1,2],CONF,name,VOID,'Z')
    string(2,'Native')
    call(VIRTUAL,[0,10,2],WEB,'addJavascriptInterface',VOID,OBJ,STR)
    call(VIRTUAL,[10,0],ACT,'setContentView',VOID,'Landroid/view/View;')
    string(2,'file:///android_asset/index.html')
    call(VIRTUAL,[0,2],WEB,'loadUrl',VOID,STR)
    emit(0xe)
    # Synchronous commit before acknowledging an edit to JavaScript.
    for save in [True,False]:
        if save:d.define('save','Z',STR,bridge=True)
        else:d.define('load',STR,bridge=True)
        const(0,0)
        call(VIRTUAL,[10 if save else 11,0],ACT,'getPreferences',PREF,'I',out=1)
        string(2,'library')
        if save:
            call(INTERFACE,[1],PREF,'edit',EDIT,out=3)
            call(INTERFACE,[3,2,11],EDIT,'putString',EDIT,STR,STR)
            call(INTERFACE,[3],EDIT,'commit','Z',out=4)
            emit(0x040f)
        else:
            string(3,'')
            call(INTERFACE,[1,2,3],PREF,'getString',STR,STR,STR,out=4)
            emit(0x0411)
    # Storage Access Framework. No network or broad storage permissions.
    for share in [True,False]:
        if share:
            d.define('share',VOID,STR,bridge=True)
            put(11,10,pending)
        else:d.define('pick',VOID,bridge=True)
        d.new(0,INTENT)
        string(1,'android.intent.action.'+('CREATE_DOCUMENT' if share else 'OPEN_DOCUMENT'))
        call(DIRECT,[0,1],INTENT,'<init>',VOID,STR)
        string(1,'application/json' if share else '*/*')
        call(VIRTUAL,[0,1],INTENT,'setType',INTENT,STR)
        string(1,'android.intent.category.OPENABLE')
        call(VIRTUAL,[0,1],INTENT,'addCategory',INTENT,STR)
        if share:
            string(1,'android.intent.extra.TITLE')
            string(2,'Playmaker.play.json')
            call(VIRTUAL,[0,1,2],INTENT,'putExtra',INTENT,STR,STR)
        const(1,2 if share else 1)
        call(VIRTUAL,[10 if share else 11,0,1],ACT,'startActivityForResult',VOID,INTENT,'I')
        emit(0xe)
    d.define('onActivityResult',VOID,'I','I',INTENT)
    call(SUPER,[8,9,10,11],ACT,'onActivityResult',VOID,'I','I',INTENT)
    const(0,-1)
    emit(0x0a33,'done') # if-ne v10,v0
    call(VIRTUAL,[11],INTENT,'getData',URI,out=1)
    call(VIRTUAL,[8],ACT,'getContentResolver',RES,out=2)
    const(0,1)
    emit(0x0932,'read')
    get(3,8,pending)
    call(VIRTUAL,[3],STR,'getBytes','[B',out=4)
    call(VIRTUAL,[2,1],RES,'openOutputStream',OUT,URI,out=0)
    call(VIRTUAL,[0,4],OUT,'write',VOID,'[B')
    call(VIRTUAL,[0],OUT,'close',VOID)
    string(5,"toast('Play exported')")
    js()
    emit('read')
    call(VIRTUAL,[2,1],RES,'openInputStream',IN,URI,out=0)
    d.new(3,SCAN)
    string(4,'UTF-8')
    call(DIRECT,[3,0,4],SCAN,'<init>',VOID,IN,STR)
    string(4,'\\A')
    call(VIRTUAL,[3,4],SCAN,'useDelimiter',SCAN,STR)
    call(VIRTUAL,[3],SCAN,'next',STR,out=4)
    call(VIRTUAL,[3],SCAN,'close',VOID)
    # Encode untrusted input as a JS string literal, never an expression.
    quote=d.method('Lorg/json/JSONObject;','quote',STR,STR)
    emit(0x1071,('m',quote),4)
    emit(0x040c)
    string(5,'importPlay(')
    call(VIRTUAL,[5,4],STR,'concat',STR,STR,out=5)
    string(4,')')
    call(VIRTUAL,[5,4],STR,'concat',STR,STR,out=5)
    js()
    emit('done');emit(0xe)
    emit('catch');emit(0x0d)
    string(5,"toast('File operation failed. Please try again.')")
    js()
    return d.build()
