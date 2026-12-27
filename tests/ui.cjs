const {chromium}=require('playwright')
const {pathToFileURL}=require('node:url')
const assert=require('node:assert/strict')
const fs=require('node:fs')
fs.mkdirSync('dist/screens',{recursive:true})
const url=pathToFileURL('app/index.html').href
async function verify(){
 const browser=await chromium.launch()
 try{
  let transfer
  for(const [name,width,height] of [['desktop',1440,960],['tablet',800,1100],['phone',375,812],['landscape',812,375]]){
   const touch=name!=='desktop'
   const page=await browser.newPage({viewport:{width,height},hasTouch:touch,isMobile:touch})
   const errors=[]
   page.on('pageerror',e=>errors.push(e.message))
   page.setDefaultTimeout(5000)
   const hit=async loc=>touch?loc.tap():loc.click()
   const click=cmd=>hit(page.locator('[data-cmd="'+cmd+'"]').first())
   const capture=async label=>{
     await page.evaluate(()=>document.fonts.ready)
     await page.screenshot({path:'dist/screens/'+name+'-'+label+'.png',fullPage:true})
     assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
   }
   await page.goto(url)
   await page.waitForSelector('article')
   await capture('library')
   if(!transfer){
     await hit(page.locator('article').nth(1).locator('.more'))
     const download=page.waitForEvent('download')
     await hit(page.getByText('Export play'))
     transfer=await (await download).path()
   }else{
     await page.locator('#file').setInputFiles(transfer)
     await page.waitForSelector('article:nth-child(7)')
   }
   await hit(page.getByText('Spain Pick & Roll',{exact:true}).first())
   await capture('editor')
   await click('play')
   await click('pause')
   for(const time of [650,1700,3600,5400,8650]){
     await page.locator('#seek').fill(String(time))
     await capture(time)
   }
   await click('stop')
   await click('back')
   await click('new')
   await page.locator('[name=name]').fill('Transition test')
   await page.locator('textarea').fill('Test notes')
   await hit(page.getByText('Create play'))
   async function tap(x,y){
     const q=await page.evaluate(([x,y])=>{
       const p=new DOMPoint(x,y).matrixTransform(document.querySelector('#plane').getScreenCTM())
       return [p.x,p.y]
     },[x,y])
     if(touch)await page.touchscreen.tap(...q)
     else await page.mouse.click(...q)
   }
   await click('tool:Attack');await tap(3,5)
   await click('tool:Select');await tap(3,5)
   await page.locator('#number').fill('8')
   await click('own')
   await click('tool:Dribble');await tap(3,5);await tap(4,8);await tap(9,9)
   await click('finish');await click('add')
   assert.equal(await page.locator('#plane text').textContent(),'8')
   await click('notes')
   await page.locator('[name=name]').fill('Catch')
   await hit(page.locator('dialog footer .primary'))
   await click('court')
   await capture('full')
   await page.reload()
   await hit(page.getByText('Transition test',{exact:true}))
   await click('slide:1')
   assert.equal(await page.locator('.notes b').textContent(),'Catch')
   await click('settings');await click('duplicate');await click('settings');await click('earlier')
   await click('settings');await click('drop');await hit(page.locator('dialog .danger'))
   await click('rename')
   await page.locator('[name=name]').fill('Revised')
   await hit(page.locator('dialog footer .primary'))
   await click('back')
   await hit(page.locator('article').filter({hasText:'Revised'}).locator('.more'))
   await hit(page.locator('dialog .red'));await hit(page.locator('dialog .danger'))
   assert.equal(await page.getByText('Revised').count(),0)
   await page.addScriptTag({url:pathToFileURL("tests/scenario.js").href})
   await page.evaluate(mode=>scenario(mode),touch?"touch":"mouse")
   assert.deepEqual(errors,[])
   await page.close()
  }
 }finally{await browser.close()}
}
verify().catch(e=>{console.error(e);process.exitCode=1})
