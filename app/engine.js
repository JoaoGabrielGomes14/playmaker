'use strict'
const Engine = (() => {
const uid=()=>Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('')
const dist=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y)
const point=({x,y})=>({x,y})
const mix=(a,b,t)=>({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t})
const flight=k=>['Pass','Handoff','Shot'].includes(k)
const player=k=>['Attack','Defense','Coach'].includes(k)
const held=p=>({x:p.x+.35,y:p.y-.3})
function route(points,straight=false){
  const samples=[point(points[0])], lengths=[0]
  let length=0
  for(let i=1;i<points.length;i++){
    const a=points[i-2]||points[i-1],b=points[i-1],c=points[i],d=points[i+1]||c
    const n=straight||points.length===2?1:Math.max(32,Math.ceil((dist(a,b)+dist(b,c)+dist(c,d))*20))
    // Bound tangents by local chord length to avoid loops near clustered taps.
    const tangent=(u,v,w,k)=>((v[k]-u[k])/(dist(u,v)||1)+(w[k]-v[k])/(dist(w,v)||1))*dist(b,c)/2
    for(let j=1;j<=n;j++){
      const t=j/n
      const value=k=>b[k]+(c[k]-b[k])*t*t*(3-2*t)+t*(1-t)*((1-t)*tangent(a,b,c,k)-t*tangent(b,c,d,k))
      const p=n===1||j===n?point(c):{x:value('x'),y:value('y')}
      length+=dist(samples.at(-1),p)
      lengths.push(length); samples.push(p)
    }
  }
  function at(t){
    if(t<=0||!length)return samples[0]
    if(t>=1)return samples.at(-1)
    let l=0,h=samples.length-1,goal=length*t
    while(h-l>1){
      let m=(h+l)>>1
      if(lengths[m]<goal)l=m
      else h=m
    }
    return mix(samples[l],samples[h],(goal-lengths[l])/(lengths[h]-lengths[l]))
  }
  return {length,at,samples}
}
function actionRoute(points,straight){
 return straight?route([points[0],points.at(-1)]):route(points)
}
function compile(s,next){
  const tracks=new Map(), lines=new Map()
  for(const p of s.items){
    let samples=[p]
    for(const a of s.actions.filter(a=>a.from===p.id&&!flight(a.kind))){
      const path=actionRoute([samples.at(-1),...a.points.slice(1)],a.straight)
      samples=samples.concat(path.samples.slice(1))
      lines.set(a.id,path)
    }
    const end=next?.items.find(i=>i.id===p.id)
    if(end&&dist(samples.at(-1),end)>1e-6)samples.push(end)
    tracks.set(p.id,route(samples,true))
  }
  for(const a of s.actions)if(!lines.has(a.id))lines.set(a.id,actionRoute(a.points,a.straight))
  const transfers=s.actions.filter(a=>flight(a.kind))
  const initial=s.owner || (!s.ball && (transfers[0]?.from||s.actions.find(a=>a.kind==='Dribble')?.from))
  const location=(id,t,fallback)=>tracks.has(id)?held(tracks.get(id).at(t)):fallback
  let owner=initial, loose=s.ball
  const flights=transfers.map((a,i)=>{
    const start=(i+(tracks.get(owner)?.length ? .55 : 0))/transfers.length
    const end=(i+1)/transfers.length
    const source=location(owner,start,loose||a.points[0])
    const target=location(a.to,end,a.points.at(-1))
    const path=actionRoute([source,...a.points.slice(1,-1),target],a.straight)
    lines.set(a.id,path)
    owner=a.to;loose=target
    return {start,end,path,owner}
  })
  // A reordered or independently edited slide may start with a different
  // possession. Reserve a final exchange only when the two states disagree.
  const finalBall=location(owner,1,loose)
  const nextHolder=next?.items.find(i=>i.id===next.owner)
  const nextBall=nextHolder?held(nextHolder):next?.ball
  let exchange
  if(finalBall&&nextBall&&dist(finalBall,nextBall)>1e-6){
    for(const f of flights){
      f.start*=.75;f.end*=.75
    }
    const source=location(owner,.75,loose)
    exchange={source,target:nextBall}
    if(flights.length){
      for(const [i,f] of flights.entries()){
        const a=transfers[i]
        const start=location(i?flights[i-1].owner:initial,f.start,f.path.at(0))
        const end=location(f.owner,f.end,f.path.at(1))
        f.path=actionRoute([start,...a.points.slice(1,-1),end],a.straight)
      }
    }
  }
  function frame(t){
    const items=s.items.map(p=>({...p,...tracks.get(p.id).at(t)}))
    let owner=initial, ball=location(owner,t,s.ball)
    for(const f of flights){
      if(t<f.start)break
      if(t<f.end){
        ball=f.path.at((t-f.start)/(f.end-f.start));owner=null;break
      }
      owner=f.owner;ball=location(owner,t,f.path.at(1))
    }
    if(exchange&&t>=.75){
      ball=mix(exchange.source,exchange.target,(t-.75)*4)
      owner=t===1?next.owner:null
    }
    return {items,owner,ball}
  }
  return {frame,lines,tracks}
}
function advance(s){
  const {items,owner,ball}=compile(s).frame(1)
  return {items,owner,ball:owner?null:ball,actions:[],speed:1}
}
function timeline(play){
  const stages=play.slides.map((s,i)=>({...compile(s,play.slides[i+1]),duration:2400/s.speed}))
  if(stages.length>1&&!play.slides.at(-1).actions.length)stages.at(-1).duration=0
  const total=stages.reduce((n,s)=>n+s.duration,0)
  function sample(ms){
    for(let i=0;i<stages.length;i++){
      const s=stages[i]
      if(ms<s.duration||i===stages.length-1)return {index:i,...s.frame(Math.min(1,s.duration?ms/s.duration:1))}
      ms-=s.duration
    }
  }
  return {total,sample}
}
return {actionRoute,compile,advance,timeline,point,route,dist,uid,player,flight,held}
})()
if(typeof module!=='undefined')module.exports=Engine
