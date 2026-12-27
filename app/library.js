const $=q=>document.querySelector(q),main=$('main'),modal=$('dialog')
const icon=(name,size=19)=>name?`<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[name]}</svg>`:''
const btn=(cmd,img,label='',cls='',title=label)=>`<button type="button" class="${cls}" title="${esc(title)}" aria-label="${esc(title)}" data-cmd="${cmd}">${icon(img)}${label}</button>`
const closeBtn=btn('close','X','','','Close')
const logo='<svg width="37" height="37" viewBox="0 0 40 40"><g fill="#077964" stroke="white" stroke-width="2.1" transform="rotate(-32 20 20)"><circle cx="20" cy="20" r="20"/><path d="M1 20H39M20 1V39M7 5Q24 20 7 35M33 5Q16 20 33 35" fill="none"/></g></svg>'
let plays=[],active=null,query='',starred=false,list=false,sort='Last edited',toastTimer
function toast(message,persistent=false){
 const el=$('[role=status]')
 el.hidden=false;el.textContent=message
 clearTimeout(toastTimer)
 if(!persistent)toastTimer=setTimeout(()=>el.hidden=true,3200)
}
const key='playmaker.library.1'
function save(p){
 if(p)p.changed=Date.now()
 try{
   const data=JSON.stringify(plays)
   if(window.Native){if(!Native.save(data))throw Error()}
   else localStorage.setItem(key,data)
   return true
 }catch{toast('Unable to save. Export your play before leaving.',true);return false}
}
function start(){
 try{
  const data=window.Native?Native.load():localStorage.getItem(key)
  plays=data?JSON.parse(data):examples()
  if(!data)save()
  home()
 }catch(e){main.textContent='Could not open the playbook. Your saved data has not been overwritten.';throw e}
}
function dialog(title,content,submit,accept='Save'){
 modal.innerHTML=`<form><div class="row"><h2>${esc(title)}</h2>${closeBtn}</div>${content}
 ${submit?`<footer>${btn('close','','Cancel','border')}<button class="${accept==='Delete'?'danger':'primary'}">${accept}</button></footer>`:''}</form>`
 modal.querySelector('form').onsubmit=e=>{e.preventDefault();const data=new FormData(e.target);modal.close();submit?.(data)}
 if(!modal.open)modal.showModal()
}
function details(p,slide=false){
 const o=p||{}
 dialog(slide?'Slide notes':p?'Edit play':'New play',`
 <label>Name<input name="name" ${slide?'':'required pattern=".*\\S.*"'} value="${esc(o.name)}" placeholder="${slide?'Optional title':'Play name'}" autofocus></label>
 <label>Description<textarea name="description" rows="3" placeholder="Optional coaching notes">${esc(o.description)}</textarea></label>
 ${slide?'':`<label>Court color</label><div class="swatches">${palettes.map(([f],i)=>`<input type="radio" name="tone" aria-label="Court color ${i+1}" style="background:${f}" value="${i}" ${(o.tone||0)===i?'checked':''}>`).join('')}</div>`}`,data=>{
 const info={name:data.get('name').trim(),description:data.get('description').trim()}
 if(slide)return edit(()=>Object.assign(o,info))
 if(p){Object.assign(p,info,{tone:+data.get('tone')}); save(p);active?editor():home()}
 else{const play=blank(info.name,info.description,+data.get('tone'));plays.unshift(play);save(play);openPlay(play)}
 },p?'Save':'Create play')
}
function home(){
 active=null
 main.innerHTML=`<header><div class="wrap row"><strong>${logo}Playmaker</strong><div class="right"><span class="local">${icon('HardDrive',17)} Saved on this device</span>${btn('help','CircleHelp','','','Help')}</div></div></header>
 <section class="wrap"><div class="row heading"><h1>My playbook</h1><div class="right">${btn('import','Upload','Import','border')}${btn('new','Plus','New play','primary')}</div></div>
 <div class="filters"><div class="tabs">${btn('all','','All plays <small>'+plays.length+'</small>',!starred?'active':'','All plays')}${btn('stars','Star','Favorites',starred?'active':'')}</div>
 <div class="right"><label class="search">${icon('Search',18)}<input type="search" placeholder="Search plays" aria-label="Search plays" value="${esc(query)}"></label>
 <label class="sort">${icon('ArrowUpDown',16)}<select aria-label="Sort plays">${['Last edited','Name','Most slides'].map(v=>`<option ${v===sort?'selected':''}>${v}</option>`).join('')}</select></label>
 <div class="view">${btn('grid','LayoutGrid','',list?'':'on','Grid view')}${btn('list','List','',list?'on':'','List view')}</div></div></div>
 <div id="cards"></div></section>`
 $('.search input').oninput=e=>{query=e.target.value;cards()}
 $('.sort select').onchange=e=>{sort=e.target.value;cards()}
 cards()
}
function preview(p,s=p.slides[0],small=false){
 const view=p.full?'-1 -1 17 30':small?'-.5 -.5 16 15':'-1 -.55 17 10.9'
 return `<svg class="preview" style="background:${palettes[p.tone][0]}" viewBox="${view}">${court(p.tone,p.full)}${diagram(s)}</svg>`
}
function cards(){
 const data=plays.filter(p=>(!starred||p.star)&&(p.name+' '+p.description).toLowerCase().includes(query.trim().toLowerCase())).sort((a,b)=>sort==='Name'?a.name.localeCompare(b.name):sort==='Most slides'?b.slides.length-a.slides.length:(b.changed||0)-(a.changed||0))
 const root=$('#cards')
 root.className=list?'list':'grid'
 root.innerHTML=data.map(p=>`<article>
 <button class="card" data-cmd="open:${p.id}">${preview(p)}
 <div class="caption"><h3>${esc(p.name)}</h3><span>${icon('Layers',16)}${p.slides.length} slide${p.slides.length===1?'':'s'} <b>·</b> ${p.full?'Full':'Half'} court</span></div></button>
 ${btn('star:'+p.id,'Star','','favorite '+(p.star?'marked':''),p.star?'Remove favorite':'Add favorite')}
 ${btn('more:'+p.id,'Ellipsis','','more','Play options')}</article>`).join('')||`<div class="empty">${icon('BookOpen',38)}<h2>${query?'No matching plays':starred?'Star a play to save it here':'Create your first play'}</h2></div>`
}
function exportPlay(p){
 const data=JSON.stringify(p)
 if(window.Native)return Native.share(data)
 const a=document.createElement('a')
 a.href=URL.createObjectURL(new Blob([data],{type:'application/json'}))
 a.download=p.name.replace(/[^\w -]/g,'_')+'.play.json'
 a.click();setTimeout(()=>URL.revokeObjectURL(a.href),30000)
 toast('Send the saved file to your device and choose Import.')
}
function validate(p){
 const ok=v=>{if(!v)throw Error('Invalid play')}
 const coord=v=>Number.isFinite(v)&&Math.abs(v)<40
 const pos=q=>coord(q.x)&&coord(q.y)
 const id=v=>typeof v==='string'&&/^[\w-]+$/.test(v)
 const text=v=>v==null||typeof v==='string'
 const speed=v=>Number.isFinite(v)&&v>=.1&&v<=5
 ok(p.version===1&&typeof p.name==='string'&&text(p.description)&&Number.isInteger(p.tone)&&palettes[p.tone]&&speed(p.speed)&&Array.isArray(p.slides)&&p.slides.length)
 for(const s of p.slides){
  ok(text(s.name)&&text(s.description)&&speed(s.speed)&&Array.isArray(s.items)&&Array.isArray(s.actions)&&(!s.ball||pos(s.ball)))
  if(s.pending)ok(kinds.includes(s.pending.kind)&&Array.isArray(s.pending.points)&&s.pending.points.every(pos))
  for(const i of s.items){
   ok(id(i.id)&&pos(i)&&(player(i.kind)||['Cone','Marker'].includes(i.kind))&&[i.color,i.text].every(c=>!c||/^#[\da-f]{6}$/i.test(c))&&(!i.angle||Number.isFinite(i.angle)))
   ok(!i.shape||['Circle','Square','Diamond'].includes(i.shape))
   ok(!i.num||typeof i.num==='number'||typeof i.num==='string')
  }
  for(const a of s.actions)ok(id(a.id)&&['Move','Dribble','Pass','Handoff','Screen','Shot'].includes(a.kind)&&Array.isArray(a.points)&&a.points.length>=2&&a.points.every(pos))
 }
 return p
}
function importPlay(data){
 try{
   const p=validate(JSON.parse(data));p.id=uid()
   plays.unshift(p); save(p);query='';starred=false;home();toast('Imported '+p.name)
 }catch{toast('Could not read this file. Choose a Playmaker export.')}
}
$('#file').onchange=async e=>{const f=e.target.files[0];e.target.value='';if(f)importPlay(await f.text())}
function command(cmd){
 const [op,id]=cmd.split(':'),p=id?plays.find(p=>p.id===id):active
 if(op==='help')return dialog('Using Playmaker','<p>Open a play or choose New play. Select a player tool and tap the court to place it. Drag to move.</p><p>Choose an action and tap a player, then tap points on the court. Finish the line and add a slide to carry positions forward.</p><p>To transfer a play, choose Export and send the file to your other device. Choose Import there to add a copy.</p>')
 if(op==='close')return modal.close()
 if(op==='new')return details()
 if(op==='open')return openPlay(p)
 if(op==='star'){p.star=!p.star;save();return cards()}
 if(op==='more')return dialog(p.name,`<p>${esc(p.description)}</p><div class="menu">${btn('rename:'+id,'Pencil','Edit play')+btn('copy:'+id,'Copy','Duplicate')+btn('export:'+id,'Download','Export play')+btn('delete:'+id,'Trash2','Delete','red')}</div>`)
 if(op==='delete')return dialog('Delete play?',`<p>“${esc(p.name)}” will be deleted from this device.</p>`,()=>{plays.splice(plays.indexOf(p),1);save();home()},'Delete')
 if(op==='rename')return details(p)
 if(op==='copy'){modal.close();return importPlay(JSON.stringify({...p,name:p.name+' copy'}))}
 if(op==='export'){modal.close();return exportPlay(p)}
 if(op==='import')return window.Native?Native.pick():$('#file').click()
 if(['all','stars','list','grid'].includes(op)){
   if(['list','grid'].includes(op))list=op==='list'
   else starred=op==='stars'
   return home()
 }
 editorCommand(op,id)
}
document.addEventListener('click',e=>{const b=e.target.closest('[data-cmd]');if(b)command(b.dataset.cmd)})
