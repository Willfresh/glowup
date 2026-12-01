import puppeteer from 'puppeteer-core'
const OUT = 'C:/Users/Fresh/ZCodeProject/glowup/video/assets/screens'
const B = 'http://localhost:8010/api/v1'
const H = { Accept: 'application/json', 'Content-Type': 'application/json' }
const tok = (await (await fetch(`${B}/auth/login`, { method: 'POST', headers: H, body: JSON.stringify({ login: 'client@glowup.test', password: 'glowup2026', device_name: 'video' }) })).json()).data.token
// RDV en attente de paiement pour la page « Payer »
const when = new Date(Date.now() + 2 * 86400000); when.setUTCHours(9, 0, 0, 0)
const bk = await (await fetch(`${B}/bookings`, { method: 'POST', headers: { ...H, Authorization: `Bearer ${tok}` }, body: JSON.stringify({ salon: 'maison-akossiwa', service_id: 1, starts_at: when.toISOString() }) })).json()
const ref = bk.data?.reference; console.log('booking', ref, bk.message ?? '')
const br = await puppeteer.launch({ executablePath: 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', headless: true })
const page = await br.newPage()
await page.setViewport({ width: 390, height: 844, deviceScaleFactor: 3, isMobile: true, hasTouch: true })
const wait = (ms) => new Promise((r) => setTimeout(r, ms))
const shots = [
  ['anon', 'home', '/'], ['anon', 'salons', '/salons'], ['anon', 'salon', '/salons/maison-akossiwa'],
  ['anon', 'articles', '/articles'], ['anon', 'article', '/articles/1'], ['anon', 'inscription', '/inscription'], ['anon', 'pros', '/pros'],
  ['client', 'pay', `/rdv/${ref}`], ['client', 'chat', '/messages/1'], ['client', 'compte', '/mon-compte?onglet=rdv'],
]
for (const [who, name, path] of shots) {
  await page.deleteCookie({ name: 'glowup_session', domain: 'localhost' })
  if (who === 'client') await page.setCookie({ name: 'glowup_session', value: encodeURIComponent(tok), domain: 'localhost', path: '/' })
  await page.goto('http://localhost:3010' + path, { waitUntil: 'networkidle2', timeout: 90000 }); await wait(2500)
  await page.addStyleTag({ content: '::-webkit-scrollbar{display:none} *{scrollbar-width:none} .nuxt-loading-indicator{display:none!important}' })
  // charge les images paresseuses
  await page.evaluate(async () => { for (let y = 0; y < document.body.scrollHeight; y += 600) { scrollTo(0, y); await new Promise((r) => setTimeout(r, 120)) } scrollTo(0, 0) })
  await wait(1500)
  await page.screenshot({ path: `${OUT}/${name}.png`, fullPage: true })
  await page.screenshot({ path: `${OUT}/${name}_top.png` })
  const h = await page.evaluate(() => document.documentElement.scrollHeight)
  console.log(name, h)
}
await br.close()
