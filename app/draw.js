const {point,dist,uid,compile,advance,player,flight,route,timeline}=Engine
const esc=v=>String(v??'').replace(/[<>&"']/g,c=>'&#'+c.charCodeAt(0)+';')
const path=pts=>'M'+pts.map(p=>p.x.toFixed(3)+' '+p.y.toFixed(3)).join('L')
const ink='#152e37',blue='#215ae3',red='#de4842'
const palettes=[
 ['#dceae4','#b9d6cb','#799e90'],['#f9e5cd','#f0cda7','#c49869'],
 ['#dfe8fa','#c2d4f5','#859fc8'],['#ece4f8','#d7c8ee','#a58cc4'],
 ['#f8e0de','#f2bfbc','#ca8f8e'],['#ddeef0','#badde2','#72a6ae']
]
function court(tone=0,full=false){
 const [floor,key,line]=palettes[tone]
 const side=`<path d="M5.075 0V5.775H9.925V0" fill="${key}"/>
 <path d="M.925 0V2.988A6.725 6.725 0 0 0 14.075 2.988V0 M5.725 5.775a1.775 1.775 0 0 0 3.55 0 M6.225 1.2v.375a1.275 1.275 0 0 0 2.55 0V1.2 M-.2 8.3H0M15 8.3h.2"/>
 ${[1.775,2.625,3.025,3.875,4.725].map(y=>`<path d="M4.95 ${y}h.125M9.925 ${y}h.125"/>`).join('')}
 <path d="M4.98 2.625v.4M10.02 2.625v.4" stroke-width=".08"/>
 <path d="M6.6 1.17h1.8M7.5 1.2v.15" stroke="${ink}" stroke-width=".09"/>
 <circle cx="7.5" cy="1.575" r=".23" stroke="#e86522" stroke-width=".08"/>`
 return `<rect x="-1" y="-1" width="17" height="${full?30:15.5}" fill="${floor}"/>
 <g stroke="${line}" stroke-width=".05" fill="none">
 <path d="M-.025 14V-.025H15.025V14${full?'V28.025H-.025V14':''}"/>
 <path d="M-.2 14H15.2M-.05 0h-.95M-.05 9h-.95${full?'M-.05 19h-.95M-.05 28h-.95':''}"/>
 <path d="M5.725 14a1.775 1.775 0 0 1 3.55 0${full?'a1.775 1.775 0 0 1 -3.55 0':''}"/>${side}${full?`<g transform="rotate(180 7.5 14)">${side}</g>`:''}</g>`
}
function symbol(p){
 const defense=p.kind==='Defense',color=p.color||(defense?red:blue)
 const shapes={Square:'<rect x="-.45" y="-.45" width=".9" height=".9" rx=".14"/>',Diamond:'<path d="M0 -.62L.62 0 0 .62 -.62 0Z"/>'}
 const label=(defense?'x':'')+esc(p.kind==='Coach'?'C':p.num)
 let body=`<g fill="${color}" stroke="white" stroke-width=".054">${shapes[p.shape]||'<circle r=".49"/>'}</g>
 <text text-anchor="middle" y=".169" fill="${p.text||'white'}" font-size="${Math.min(.56,1.22/label.length)}" font-weight="${p.style==='Regular'?500:810}" font-style="${p.style==='Italic'?'italic':'normal'}">${label}</text>`
 if(defense)body+=`<path transform="rotate(${p.angle||0})" d="M-.74 -.48Q-.78 .13 -.44 .19M.74 -.48Q.78 .13 .44 .19" stroke="${color}" stroke-linecap="round" stroke-width=".108" fill="none"/>`
 if(p.kind==='Cone')body='<path d="M-.38 .39L0 -.47 .38 .39Z" fill="#fd852b" stroke="#ae4e11" stroke-width=".052"/><path d="M-.19 0H.19" stroke="white" stroke-width=".15"/>'
 if(p.kind==='Marker')body='<circle r=".32" fill="#ffd04d" stroke="#bc8921" stroke-width=".08"/>'
 if(p.kind==='Ball')body='<circle r=".256" fill="#ff892c" stroke="#422316" stroke-width=".045"/><path d="M-.24 0H.24M0 -.24V.24M-.18 -.18Q0 0 -.18 .18M.18 -.18Q0 0 .18 .18" fill="none" stroke="#422316" stroke-width=".029"/>'
 return `<g transform="translate(${p.x} ${p.y})">${body}</g>`
}
function action(kind,r,color=ink,trim=0){
 const dotted=kind==='Pass'||kind==='Shot',screen=kind==='Screen'
 const len=Math.max(.01,r.length-trim)
 const b=r.at(len/r.length),a=r.at((len-.09)/r.length)
 let pts=r.samples
 if(kind==='Dribble'||trim){
   const n=kind==='Dribble'?Math.max(2,Math.round(len/.22)):Math.ceil(len*18)
   pts=Array.from({length:n+1},(_,i)=>{
     const t=i/n*len/r.length,p=r.at(t),u=r.at(t-.001),v=r.at(t+.001)
     const w=kind==='Dribble'&&i&&i<n?(i%2?.092:-.092)/(dist(u,v)||1):0
     return {x:p.x+w*(v.y-u.y),y:p.y-w*(v.x-u.x)}
   })
 }
 const end=screen?'M0 -.42V.42':kind==='Handoff'?'M-.27 -.27L.27 .27M.27 -.27L-.27 .27':'M-.35 -.2L0 0 -.35 .2'
 return `<g stroke="${color}" stroke-linejoin="round" fill="none" stroke-linecap="round" stroke-width=".087"><path d="${path(pts)}" ${dotted?'stroke-dasharray=".055 .225"':''}/><path d="${end}" transform="translate(${b.x} ${b.y}) rotate(${Math.atan2(b.y-a.y,b.x-a.x)*180/Math.PI})" stroke-width="${screen?.18:.12}"/></g>`
}
function diagram(s,selected){
 const {lines,frame}=compile(s)
 return s.actions.map(a=>action(a.kind,lines.get(a.id),a.id===selected?blue:ink,a.to?.8:a.kind==='Shot'?.33:0)).join('')+pieces(frame(0),selected)
}
function pieces(s,selected){
 return s.items.concat(s.ball?[{...s.ball,id:'ball',kind:'Ball'}]:[]).map(p=>
 (p.id===selected?`<circle cx="${p.x}" cy="${p.y}" r=".72" fill="none" stroke="${blue}" stroke-width=".07" stroke-dasharray=".14 .09"/>`:'')+symbol(p)).join('')
}
