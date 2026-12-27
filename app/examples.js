function blank(name,description='',tone=0){
 return {version:1,id:uid(),name,description,tone,speed:1,slides:[{items:[],actions:[],speed:1}]}
}
function examples(){
 const create=(name,description,tone,positions)=>{
   const p=blank(name,description,tone)
   p.slides[0].items=positions.map(([x,y],i)=>({id:'p'+(i+1),kind:i<5?'Attack':'Defense',num:i%5+1,x,y,angle:180}))
   p.slides[0].owner='p1'
   return p
 }
 function stage(p,...actions){
   const s=p.slides.at(-1)
   for(const [kind,id,...steps] of actions){
     const from='p'+id,to=typeof steps.at(-1)==='number'?'p'+steps.pop():null
     const get=id=>point(s.items.find(i=>i.id===id))
     const points=[get(from),...steps.map(([x,y])=>({x,y}))]
     if(to)points.push(get(to))
     s.actions.push({kind,id:uid(),from,to,points})
   }
   p.slides.push(advance(s))
 }
 const a=create('Horns Flare','High post entry into a weak-side flare screen.',0,[[7.5,9.3],[1.55,2],[13.45,2],[4.8,5.7],[10.2,5.7]])
 stage(a,['Pass',1,4],['Move',1,[10,7.9],[12.5,5.6]],['Screen',5,[11.1,7]],['Move',2,[1.6,4],[2.5,6.6]])
 stage(a,['Pass',4,1],['Move',3,[9.6,2.5]])
 stage(a,['Shot',1,[7.5,1.575]])
 const b=create('Spain Pick & Roll','Ball screen with a back screen on the roller.',1,[[6,9.4],[2,2],[13,2],[11.8,6.9],[8,6.2],[6.2,8],[3.3,2.6],[11.7,2.6],[10.65,6],[8,4.7]])
 stage(b,['Screen',5,[7.5,7.8]],['Dribble',1,[8.6,8.75],[9.6,6.7]],['Move',2,[2,5],[5,6.3]],['Move',6,[7,9]],['Move',10,[8.8,5.4]],['Pass',1,4])
 stage(b,['Screen',2,[7.9,5.35]],['Move',5,[7,6],[7,2.9]],['Move',10,[7.8,4]],['Handoff',4,1])
 stage(b,['Pass',1,5],['Move',5,[8.5,2.2]],['Move',7,[5,3]])
 stage(b,['Shot',5,[7.5,1.575]])
 const c=create('Baseline Stack','Baseline inbound with staggered cuts to the rim.',2,[[11,.55],[6,2.7],[6,4.2],[6,5.7],[6,7.2]])
 stage(c,['Move',2,[3.2,2],[1.65,3.9]],['Move',3,[8.7,4.3],[9.1,2.4]],['Screen',4,[4,5.7]],['Move',5,[8,8.5],[11.8,7.2]],['Pass',1,3])
 stage(c,['Shot',3,[7.5,1.575]])
 const d=create('Motion Strong','Reverse the ball and screen away.',3,[[4,8],[11,8],[1.4,2.8],[13.6,2.8],[8,4]])
 stage(d,['Pass',1,2],['Screen',1,[2.3,5.2]],['Move',3,[4.3,4],[6,7]],['Move',5,[10,3],[11.8,4.9]])
 stage(d,['Pass',2,3],['Move',4,[9,2]])
 stage(d,['Pass',3,4])
 stage(d,['Shot',4,[7.5,1.575]])
 const e=create('Box Elevator','Double screen to free the shooter at the top.',4,[[12.6,6.1],[5,2.5],[10,2.5],[5,5.6],[10,5.6]])
 stage(e,['Move',2,[7.5,4],[7.5,9.3]],['Screen',4,[6.5,5.6]],['Screen',5,[8.5,5.6]],['Pass',1,2])
 stage(e,['Shot',2,[7.5,1.575]])
 const f=create('Give & Go','A quick pass and basket cut from the wing.',5,[[7.5,9.2],[12.9,5],[2.1,5],[4.5,2],[10.5,2]])
 stage(f,['Pass',1,2],['Move',1,[5.8,6.3],[7.4,3.1]],['Move',4,[2,1.5]])
 stage(f,['Pass',2,1])
 stage(f,['Shot',1,[7.5,1.575]])
 a.star=d.star=true
 return [a,b,c,d,e,f]
}
if(typeof module!=='undefined')module.exports=examples
