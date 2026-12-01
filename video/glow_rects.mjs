import puppeteer from 'puppeteer-core'
const br = await puppeteer.launch({ executablePath: 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', headless: true })
const page = await br.newPage()
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 1, isMobile: true, hasTouch: true })
const wait = (ms) => new Promise((r) => setTimeout(r, ms))
const out = {}
for (const [name, path, sels] of [
  ['salons', '/salons', ['a[href^="/salons/"]', 'h1', 'input', '.chip, button']],
  ['articles', '/articles', ['a[href^="/articles/"]', 'h1']],
  ['home', '/', ['h1', 'form', 'a[href^="/salons"]', 'img']],
  ['salon', '/salons/maison-akossiwa', ['h1', 'h2', 'li', 'button']],
]) {
  await page.goto('http://localhost:3010' + path, { waitUntil: 'networkidle2' }); await wait(2000)
  await page.evaluate(async () => { for (let y = 0; y < document.body.scrollHeight; y += 600) { scrollTo(0, y); await new Promise((r) => setTimeout(r, 100)) } scrollTo(0, 0) })
  await wait(800)
  out[name] = await page.evaluate((sels) => Object.fromEntries(sels.map((s) => [s, [...document.querySelectorAll(s)].map((e) => { const r = e.getBoundingClientRect(); return [Math.round(r.x), Math.round(r.y + scrollY), Math.round(r.width), Math.round(r.height), (e.innerText || e.alt || '').trim().slice(0, 30).replace(/\n/g, ' | ')] }).filter((r) => r[2] > 0)])), sels)
}
console.log(JSON.stringify(out))
await br.close()
