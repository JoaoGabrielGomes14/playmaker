let index=0,selected='',tool='Select',draft=[],straight=false,drag=null,undo=[],redo=[],movie=null
const kinds=['Move','Dribble','Pass','Screen','Handoff','Shot']
const slide=()=>active.slides[index]
const findItem=id=>slide().items.find(i=>i.id===id)
const selectedLine=()=>slide().actions.find(a=>a.id===selected)
const snap=()=>JSON.stringify([active,index])
function reset(){selected='';tool='Select';draft=[];drag=null}
function saveDraft(){
 if(draft.length)slide().pending={kind:tool,points:draft,straight}
 else delete slide().pending
 save(active)
}
function resumeDraft(){
 reset()
 const pending=slide().pending
 if(pending){tool=pending.kind;draft=pending.points;straight=!!pending.straight}
}
function openPlay(p){
 active=p;index=Math.max(0,p.slides.findIndex(s=>s.pending));undo=[];redo=[];resumeDraft();editor()
}
function restore(from,to){
 if(!from.length)return
 to.push(snap())
 const [p,i]=JSON.parse(from.pop())
 Object.assign(active,p);index=i;resumeDraft();save(active);editor()
}
function remember(before){
 undo.push(before);if(undo.length>80)undo.shift()
 redo=[];save(active);editor()
}
function edit(fn){
 const before=snap()
 fn();remember(before)
}
// Propagate routes forward without erasing independently edited positions.
function sync(){
 for(let n=index;n<active.slides.length-1;n++){
  const s=active.slides[n],next=active.slides[n+1],end=advance(s)
  for(const p of next.items){
   const old=end.items.find(i=>i.id===p.id)
   if(old&&(!p.manual||s.actions.some(a=>a.from===p.id&&!flight(a.kind))))Object.assign(p,point(old))
  }
  if(!next.manualBall){next.owner=next.items.some(p=>p.id===end.owner)?end.owner:null;next.ball=end.ball}
 }
}
function speed(value,id,title){
 return `<select id="${id}" title="${title}" aria-label="${title}">${[.25,.5,.75,1,1.25,1.5,2,3].map(v=>`<option value="${v}" ${value===v?'selected':''}>${v}×</option>`).join('')}</select>`
}
function toolButton(k){
 const content=k==='Select'?icon('MousePointer2',22):kinds.includes(k)?
 `<svg width="38" height="24" viewBox="-.2 -.7 2.95 1.4">${action(k,route([{x:0,y:0},{x:2.4,y:0}]))}</svg>`:
 `<svg width="27" height="27" viewBox="-.85 -.85 1.7 1.7">${symbol({x:0,y:0,kind:k,num:1})}</svg>`
 return `<button data-cmd="tool:${k}" class="${tool===k?'chosen':''}">${content}${k}</button>`
}
function editor(){
 const p=active,s=slide()
 main.innerHTML=`<div class="editor">
 <header class="row"><div class="right">${btn('back','ArrowLeft','','','Playbook')}${btn('rename','Pencil',esc(p.name),'title','Edit play')}</div>
 <div class="right">${btn('undo','Undo2','','','Undo')}${btn('redo','Redo2','','','Redo')}${btn('court','PanelTop',p.full?'Full':'Half','border','Switch court')}${btn('export','Download','<span>Export</span>','border','Export play')}</div></header>
 <section class="workspace">
 <aside><div>${['Select','Attack','Defense','Ball','Cone','Coach','Marker'].map(toolButton).join('')}</div>
 <div>${kinds.map(toolButton).join('')}</div></aside>
 <div class="canvas"><div id="options"></div>
 ${s.name||s.description?`<div class="notes"><b>${esc(s.name)}</b> ${esc(s.description)}</div>`:''}
 <div class="surface"><svg id="board" aria-label="Basketball court"><g id="plane"></g></svg></div>
 </div></section>
 <div class="timeline"><div class="controls">
 ${btn('play','Play','Play','primary')}${speed(p.speed,'rate','Playback speed')}
 <div class="spacer"></div><span class="counter">Slide ${index+1} / ${p.slides.length}</span>
 ${btn('notes','StickyNote','','','Slide notes')}${btn('settings','SlidersHorizontal','<span>Slide options</span>','','Slide options')}
 ${btn('add','Plus','<span>Add slide</span>','border','Add slide')}</div>
 <div class="strip">${p.slides.map((s,i)=>`<button class="${index===i?'current':''}" data-cmd="slide:${i}" title="${esc(s.name||'Slide '+(i+1))}">${preview(p,s,true)}<b>${i+1}</b></button>`).join('')}</div>
 </div></div>`
 $('[data-cmd=undo]').disabled=!undo.length
 $('[data-cmd=redo]').disabled=!redo.length
 $('#rate').onchange=e=>edit(()=>p.speed=+e.target.value)
 const board=$('#board')
 board.onpointerdown=down;board.onpointermove=move;board.onpointerup=up;board.onpointercancel=()=>{if(drag?.before){Object.assign(active,JSON.parse(drag.before)[0]);drag=null;draw()}}
 $('.current').scrollIntoView?.({block:'nearest',inline:'nearest'})
 options();draw()
}
function draw(frame){
 const s=slide(),board=$('#board'),plane=$('#plane')
 const wide=active.full&&board.clientWidth>board.clientHeight
 board.setAttribute('viewBox',wide?'-.6 -.6 29.2 16.2':active.full?'-.6 -.6 16.2 29.2':'-.6 -.6 16.2 15.2')
 plane.setAttribute('class',wide?'wide':'')
 plane.setAttribute('transform',wide?'translate(28 0) rotate(90)':'')
 let pts=draft.length?draft:selectedLine()?.points||[]
 if(selectedLine()&&!draft.length){
   const line=compile(s).lines.get(selected)
   pts=[line.at(0),...pts.slice(1,-1),line.at(1)]
 }
 plane.innerHTML=court(active.tone,active.full)+(frame?pieces(frame):diagram(s,selected)+
 (draft.length>=2?action(tool,Engine.actionRoute(draft,straight),blue):'')+
 pts.map((p,i)=>((draft.length?straight:selectedLine()?.straight)&&i&&i<pts.length-1)?'':`<circle cx="${p.x}" cy="${p.y}" r=".18" stroke="${blue}" stroke-width=".08" fill="white"/>`).join(''))
}
function options(){
 const p=findItem(selected),a=selectedLine(),s=slide()
 let html=''
 const del=btn('remove','Trash2','','red','Delete selection')
 if(kinds.includes(tool)||a){
   const line=a||{straight}
   html=(a?'<b>'+a.kind+'</b>':'')+btn('curve','Spline','',''+(!line.straight?'chosen':''),'Curve')+btn('straight','MoveRight','',line.straight?'chosen':'','Straight')
   if(a)html+=btn('insert','Plus','','','Add control point')+(a.points.length>2?btn('reduce','Minus','','','Remove middle point'):'')+del+btn('clear','Check','Done','primary')
   else html+=(draft.length?btn('pop','Undo2','','','Remove last point'):'')+(draft.length>=2?btn('finish','Check','Finish','primary'):'<span>'+(draft.length?'Tap the next point':'Tap the starting point')+'</span>')+btn('clear','X','','','Cancel')
 }else if(p){
  if(player(p.kind)){
   if(p.kind!=='Coach')html+='<label># <input id="number" inputmode="numeric" aria-label="Player number" value="'+esc(p.num)+'"></label>'
   html+=btn('own','CircleDot',s.owner===p.id?'Drop':'Ball',s.owner===p.id?'chosen':'','Toggle possession')
   if(p.kind==='Defense')html+=btn('rotate','RotateCw','','','Rotate defender')
   html+=btn('style','Settings2','','','Player style')
  }
  html+=del+btn('clear','Check','','','Done')
 }else if(selected==='ball')html='Basketball'+del
 else html=tool==='Select'?'Select or drag a player or action':'Tap the court to place '+tool.toLowerCase()+btn('clear','Check','Done','border')
 $('#options').innerHTML=html
 if(p&&$('#number'))$('#number').oninput=e=>{
  const num=e.target.value.replace(/\D/g,'')
  e.target.value=num
  if(!num)return
  undo.push(snap());redo=[]
  for(const step of active.slides)for(const i of step.items)if(i.id===p.id)i.num=num
  save(active);draw();$('[data-cmd=undo]').disabled=false
 }
}
function stylePlayer(p){
 const select=(name,values,value)=>`<label>${name}<select name="${name}">${values.map(v=>`<option ${v===value?'selected':''}>${v}</option>`).join('')}</select></label>`
 dialog('Player style',`<label>Marker color<input type="color" name="color" value="${p.color||(p.kind==='Defense'?red:blue)}"></label><label>Number color<input type="color" name="text" value="${p.text||'#ffffff'}"></label>${select('Style',['Bold','Regular','Italic'],p.style)}${select('Shape',['Circle','Square','Diamond'],p.shape)}`,f=>edit(()=>{
  for(const step of active.slides)for(const i of step.items)if(i.id===p.id)Object.assign(i,{color:f.get('color'),text:f.get('text'),style:f.get('Style'),shape:f.get('Shape')})
 }))
}
const clamp=(v,max)=>Math.max(0,Math.min(v,max))
function coord(e){
 const q=new DOMPoint(e.clientX,e.clientY).matrixTransform($('#plane').getScreenCTM().inverse())
 return {x:clamp(q.x,15),y:clamp(q.y,active.full?28:14)}
}
function near(q,items,r=.73){
 let best
 for(const i of items){const d=dist(q,i);if(d<=r){r=d;best=i}}
 return best
}
function nearestLine(q){
 let result,best=.29
 for(const [id,r] of compile(slide()).lines){
   const n=Math.ceil(r.length*12)
   for(let j=0;j<=n;j++){
    const d=dist(q,r.at(j/n))
    if(d<best){best=d;result=id}
   }
 }
 return result
}
function down(e){
 if(movie||!e.isPrimary||e.button!==0)return
 const q=coord(e),s=slide(),p=near(q,s.items),a=selectedLine()
 if(kinds.includes(tool)){
  draft.push(q)
  if(straight&&draft.length===2)finish()
  else{saveDraft();draw();options()}
  return
 }
 if(tool!=='Select'){
  const kind=tool
  return edit(()=>{
   if(kind==='Ball'){s.owner=player(p?.kind)?p.id:null;s.ball=s.owner?null:q;s.manualBall=true}
   else{
    const nums=new Set(s.items.filter(i=>i.kind===kind).map(i=>+i.num))
    let num=1;while(nums.has(num))num++
    s.items.push({...q,id:uid(),kind,num})
   }
   sync()
  })
 }
 let handle
 if(a){
  const line=compile(s).lines.get(a.id)
  const pts=[line.at(0),...a.points.slice(1,-1),line.at(1)]
  const anchors=a.straight?[pts[0],pts.at(-1)]:pts
  handle=a.points[pts.indexOf(near(q,anchors,.5))]
  if(handle)Object.assign(handle,pts[a.points.indexOf(handle)])
 }
 if(!handle)selected=s.ball&&dist(q,s.ball)<.43?'ball':p?.id||nearestLine(q)||''
 const target=handle||(selected==='ball'?s.ball:findItem(selected))
 if(target){
  drag={before:snap(),target,q,origin:point(target),handle}
  if(e.isTrusted)$('#board').setPointerCapture(e.pointerId)
 }
 options();draw()
}
function move(e){
 if(!drag||!e.isPrimary)return
 const q=coord(e),{origin,target}=drag
 target.x=clamp(origin.x+q.x-drag.q.x,15)
 target.y=clamp(origin.y+q.y-drag.q.y,active.full?28:14)
 if(drag.handle){
  const a=selectedLine()
  if(target===a.points[0])a.from=near(target,slide().items)?.id
  if(target===a.points.at(-1)&&flight(a.kind))a.to=near(target,slide().items)?.id
 }
 draw()
}
function up(e){
 if(!drag||!e.isPrimary)return
 const {before,target,origin,handle}=drag
 drag=null
 if(dist(target,origin)<.001)return
 if(!handle)target.manual=true
 if(selected==='ball'){
   const p=near(target,slide().items)
   if(player(p?.kind)){slide().owner=p.id;slide().ball=null;selected=p.id}
 }
 sync();remember(before)
}
function finish(){
 if(draft.length<2)return
 const s=slide(),items=s.items.filter(p=>player(p.kind)),end=draft.at(-1)
 let from=near(draft[0],items)?.id,to
 const plan=compile(s)
 if(!from)for(const [id,tr] of plan.tracks)if(dist(draft[0],tr.at(1))<.7)from=id
 if(flight(tool)){
   if(tool==='Shot')Object.assign(end,{x:7.5,y:end.y>14?26.425:1.575})
   else to=near(end,items)?.id||near(end,plan.frame(1).items)?.id
   const owner=plan.frame(1).owner
   if(owner&&from&&owner!==from)return toast('Start at the player with the ball.')
   from=owner||from
 }
 edit(()=>{
  if(!s.owner&&!s.ball&&(flight(tool)||tool==='Dribble')){s.owner=from;s.manualBall=true}
  delete s.pending
  s.actions.push({kind:tool,id:uid(),points:draft,straight,from,to})
  reset();sync()
 })
}
function slideSettings(){
 dialog('Slide '+(index+1),`<div class="row">Transition speed ${speed(slide().speed,'stepRate','Transition speed')}</div><div class="menu">${btn('duplicate','Copy','Duplicate slide')}${index?btn('earlier','ChevronLeft','Move earlier'):''}${index<active.slides.length-1?btn('later','ChevronRight','Move later'):''}${active.slides.length>1?btn('drop','Trash2','Delete slide','red'):''}</div>`)
 $('#stepRate').onchange=e=>{modal.close();edit(()=>slide().speed=+e.target.value)}
}
function editorCommand(op,id){
 const s=slide(),p=findItem(selected),a=selectedLine(),slides=active.slides
 if(op==='back'){reset();home();return}
 if(op==='play')return play()
 if(op==='stop')return stop()
 if(op==='pause')return pause()
 if(op==='undo')return restore(undo,redo)
 if(op==='redo')return restore(redo,undo)
 if(op==='settings')return slideSettings()
 if(op==='notes')return details(s,true)
 if(op==='style')return stylePlayer(p)
 if(op==='finish')return finish()
 if(op==='add'&&draft.length){
  if(draft.length<2)return toast('Add an end point or cancel the line first.')
  finish()
  if(draft.length)return
 }
 if(op==='tool'||op==='clear'||op==='slide'){
  if(op!=='slide'&&draft.length){draft=[];saveDraft()}
  reset()
  if(op==='tool'){tool=id;straight=false}
  if(op==='slide'){index=+id;resumeDraft()}
  return editor()
 }
 if(op==='pop'){draft.pop();saveDraft();draw();options();return}
 if(!a&&['curve','straight'].includes(op)){straight=op==='straight';saveDraft();options();draw();return}
 if(op==='drop')return dialog('Delete this slide?','',()=>edit(()=>{slides.splice(index,1);index=Math.min(index,slides.length-1);resumeDraft()}),'Delete')
 if(op==='court'&&active.full&&slides.some(s=>s.items.concat(s.actions.flatMap(a=>a.points),s.ball||[]).some(i=>i.y>14)))return toast('Move objects and lines into the top half first.')
 modal.close()
 edit(()=>{
   switch(op){
    case 'court':active.full=!active.full;break
    case 'own':s.owner=s.owner===selected?null:selected;s.ball=s.owner?null:Engine.held(p);s.manualBall=true;sync();break
    case 'rotate':p.angle=((p.angle||0)+30)%360;break
    case 'curve':case 'straight':
     a.straight=op==='straight'
     if(!a.straight&&a.points.length===2){
       const r=compile(s).lines.get(a.id)
       const mid=r.at(.5),u=r.at(0),v=r.at(1)
       const w=Math.min(r.length/5,1.3)/(r.length||1)
       a.points.splice(1,0,{x:clamp(mid.x+w*(u.y-v.y),15),y:clamp(mid.y+w*(v.x-u.x),active.full?28:14)})
     }
     sync();break
    case 'insert':a.straight=false;a.points.splice(1,0,route(a.points.slice(0,2)).at(.5));break
    case 'reduce':a.straight=false;a.points.splice(1,1);sync();break
    case 'remove':
     if(selected==='ball'){s.ball=null;s.manualBall=true}
     if(selected===s.owner)s.owner=null
     s.items=s.items.filter(i=>i.id!==selected)
     s.actions=s.actions.filter(i=>![i.id,i.from,i.to].includes(selected))
     reset();sync();break
    case 'duplicate':case 'add':{
     const next=op==='add'?advance(s):structuredClone(s)
     if(op==='add')for(const i of next.items)delete i.manual
     slides.splice(++index,0,next);resumeDraft();break
    }
    case 'earlier':case 'later':{
     const to=index+(op==='earlier'?-1:1)
     slides.splice(to,0,slides.splice(index,1)[0]);index=to;resumeDraft();break
    }
   }
 })
}
function play(){
 const t=timeline(active)
 movie={t,ms:0,last:performance.now(),paused:false}
 main.innerHTML=`<div class="player"><header class="row"><h3>${esc(active.name)}</h3>${btn('stop','X','Close')}</header><div class="surface"><svg id="board"><g id="plane"></g></svg></div>
 <div id="subtitle"></div><div class="controls">${btn('pause','Pause','','primary','Pause')}<b id="stage"></b><input type="range" min="0" max="${t.total}" value="0" id="seek" aria-label="Seek">${speed(active.speed,'rate','Playback speed')}</div></div>`
 $('#rate').onchange=e=>{active.speed=+e.target.value;save(active)}
 $('#seek').oninput=e=>{movie.ms=+e.target.value;renderFrame()}
 tick(movie.last)
}
function renderFrame(){
 const f=movie.t.sample(movie.ms),s=active.slides[f.index]
 $('#stage').textContent=(f.index+1)+' / '+active.slides.length
 $('#seek').value=movie.ms
 $('#subtitle').textContent=[s.name,s.description].filter(Boolean).join(' — ')
 draw(f)
}
function tick(now){
 if(!movie||movie.paused)return
 movie.ms=Math.min(movie.t.total,movie.ms+(now-movie.last)*active.speed)
 movie.last=now;renderFrame()
 if(movie.ms>=movie.t.total)pause()
 else movie.raf=requestAnimationFrame(tick)
}
function pause(){
 movie.paused=!movie.paused
 const b=$('[data-cmd=pause]')
 b.innerHTML=icon(movie.paused?'Play':'Pause')
 b.setAttribute('aria-label',movie.paused?'Play':'Pause')
 if(movie.paused)cancelAnimationFrame(movie.raf)
 else{
  if(movie.ms===movie.t.total)movie.ms=0
  movie.last=performance.now();tick(movie.last)
 }
}
function stop(){cancelAnimationFrame(movie.raf);movie=null;editor()}
document.addEventListener('visibilitychange',()=>{
 if(document.hidden&&drag)up({isPrimary:true})
 if(document.hidden&&movie&&!movie.paused)pause()
})
window.onresize=()=>{if(active)movie?renderFrame():draw()}
window.onkeydown=e=>{
 if(!active||modal.open||['INPUT','TEXTAREA','SELECT'].includes(e.target.tagName))return
 if(e.key==='Escape')movie?stop():editorCommand('clear')
 else if(e.code==='Space'&&e.target.tagName!=='BUTTON'){e.preventDefault();movie?pause():play()}
 else if(!movie){
  if(e.ctrlKey&&e.key==='z')editorCommand(e.shiftKey?'redo':'undo')
  if(e.key==='Delete'&&selected)editorCommand('remove')
  if(e.key==='Enter'&&draft.length>=2)finish()
 }
}
