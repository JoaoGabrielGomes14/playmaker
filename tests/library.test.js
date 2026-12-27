const test=require('node:test'),assert=require('node:assert/strict'),vm=require('node:vm'),fs=require('node:fs')
function app(){
 const nodes={}
 const ctx=vm.createContext({crypto,clearTimeout,setTimeout:()=>{},console,window:{},document:{addEventListener(){},querySelector:k=>nodes[k]??={}},localStorage:{getItem:k=>ctx.data,setItem:(k,v)=>ctx.data=v}})
 for(const f of ['engine','icons','draw','examples','library','editor','start'])vm.runInContext(fs.readFileSync('app/'+f+'.js','utf8'),ctx)
 return code=>vm.runInContext(code,ctx)
}
test('saved, reopened and imported copy produce the same diagram and motion',()=>{
 const pc=app(),phone=app()
 pc("plays[1].name='Prueba';save(plays[1]);plays=[];start()")
 assert.equal(pc('plays[1].name'),'Prueba')
 phone('importPlay('+JSON.stringify(pc('JSON.stringify(plays[1])'))+')')
 for(const expr of ['preview(P)','JSON.stringify(timeline(P).sample(3456))'])assert.equal(pc(expr.replace('P','plays[1]')),phone(expr.replace('P','plays[0]')))
 phone("importPlay('{}');importPlay('bad')")
 assert.equal(phone('plays.length'),7)
})
module.exports=app
