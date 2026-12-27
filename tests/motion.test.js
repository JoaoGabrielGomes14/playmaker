const test=require('node:test'), assert=require('node:assert/strict')
const {compile,route,dist,advance,held,timeline}=require('../app/engine')
const p=(x,y=0)=>({x,y})
const slide={items:[{...p(0),id:1},{...p(0,5),id:2}],owner:1,speed:1,actions:[
 {id:'a',kind:'Dribble',from:1,points:[p(0),p(4)]},
 {id:'b',kind:'Move',from:2,points:[p(0,5),p(8,5)]},
 {id:'c',kind:'Pass',from:1,to:2,points:[p(0),p(4,4),p(0,5)]}
]}
test('both players depart and arrive together at 1:2 speed',()=>{
 const {frame}=compile(slide)
 for(const t of [0,.001,.1,.35,.9,.999,1])assert.deepEqual(frame(t).items.map(i=>i.x),[4*t,8*t])
})
test('arc speed through irregularly spaced knots',()=>{
 const r=route([p(0),p(.15,.1),p(1,2),p(8,3),p(9,8)])
 for(let i=1;i<=2000;i++)assert.ok(Math.abs(dist(r.at(i/2000),r.at((i-1)/2000))*2000/r.length-1)<.01)
})
test('dribble then flight to the moving receiver is continuous',()=>{
 const {frame}=compile(slide)
 assert.deepEqual(frame(.5).ball,held(frame(.5).items[0]))
 for(let i=1;i<=1000;i++)assert.ok(dist(frame(i/1000).ball,frame((i-1)/1000).ball)<.04)
 assert.deepEqual(frame(1).ball,held(frame(1).items[1]))
 const next=advance(slide)
 assert.equal(next.owner,2)
 assert.deepEqual(compile(next).frame(0).ball,frame(1).ball)
 assert.equal(timeline({slides:[{...slide,speed:2},next]}).total,1200)
})
