// Run inside a disposable browser profile with the real app scripts loaded.
function scenario(pointerType){
 const check=(v,msg)=>{if(!v)throw Error(msg)}
 const click=id=>{
  const b=document.querySelector('[data-cmd="'+id+'"]')
  check(b,'Missing '+id)
  b.click()
 }
 const form=fields=>{
  for(const [name,value] of Object.entries(fields))modal.querySelector('[name="'+name+'"]').value=value
  modal.querySelector('form').requestSubmit()
 }
 const input=(key,x,y)=>{
  const p=new DOMPoint(x,y).matrixTransform($('#plane').getScreenCTM())
  $('#board').dispatchEvent(new PointerEvent('pointer'+key,{pointerType,isPrimary:true,pointerId:1,clientX:p.x,clientY:p.y,button:0}))
 }
 const tap=(x,y)=>{input('down',x,y);input('up',x,y)}
 check($('h1').textContent==='My playbook','Start')
 click('new');form({name:'Live',description:'Coach'})
 check(active.name==='Live','Create')
 for(const k of ['Attack','Defense']){
  click('tool:'+k)
  for(let i=1;i<=6;i++)tap(2*i,k==='Attack'?3:5)
 }
 for(const k of ['Coach','Cone','Marker','Ball']){
  click('tool:'+k)
  tap({Coach:2,Cone:4,Marker:6,Ball:8}[k],10)
 }
 check(slide().items.length===15&&slide().ball,'Place objects')
 click('tool:Select')
 input('down',2,5);input('move',2,6);input('up',2,6)
 const defender=findItem(selected)
 check(Math.abs(defender.y-6)<.2,'Drag')
 click('rotate')
 click('style')
 form({color:'#3948ef',text:'#aaddff',Shape:'Diamond',Style:'Italic'})
 check(defender.shape==='Diamond'&&defender.style==='Italic'&&defender.color==='#3948ef'&&defender.angle===30,'Style')
 $('#number').value='14';$('#number').dispatchEvent(new Event('input'))
 check(defender.num==='14','Renumber')
 click('remove');check(slide().items.length===14,'Delete')
 tap(2,3);click('own')
 click('tool:Dribble');tap(2,3);tap(1,6);tap(4,8);click('finish')
 click('tool:Pass');tap(2,3);tap(4,3);click('finish')
 click('add')
 check(slide().owner===slide().items[1].id&&Math.abs(slide().items[0].y-8)<.2,'Inherit')
 check(!$('.notes'),'Hidden notes')
 click('notes');form({name:'Curl',description:'Go'})
 check($('.notes').textContent.includes('Curl'),'Notes')
 click('settings');click('duplicate');click('settings');click('earlier')
 check(index===1&&active.slides.length===3,'Reorder')
 click('settings');click('drop');form({})
 check(active.slides.length===2,'Drop')
 click('slide:0');click('settings')
 $('#stepRate').value='2';$('#stepRate').dispatchEvent(new Event('change'))
 $('#rate').value='1.5';$('#rate').dispatchEvent(new Event('change'))
 click('play');click('pause')
 check(movie.t.total===1200&&active.speed===1.5,'Speed')
 click('stop')
 click('rename');form({name:'Saved'})
 click('back')
 start()
 const saved=plays.find(p=>p.name==='Saved')
 check(saved.description==='Coach'&&saved.slides[1].name==='Curl','Reopen')
 click('more:'+saved.id);click('delete:'+saved.id);form({})
 check(!plays.includes(saved),'Delete play')
 document.body.innerText=pointerType+' passed'
}
