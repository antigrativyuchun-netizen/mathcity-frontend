import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import vm from 'node:vm'

const html = readFileSync(new URL('./index.html', import.meta.url), 'utf8')
const snippet = (a,b) => {
  const start = html.indexOf(a), end = html.indexOf(b,start)
  assert.ok(start > 0 && end > start)
  return html.slice(start,end)
}
const timers = new Map(), sockets = [], listeners = {}
let refreshes = 0
const addEventListener = (name,cb) => { listeners[name] = cb }
class Socket {
  static OPEN = 1
  static CONNECTING = 0
  readyState = 1
  constructor() { sockets.push(this) }
  send(data) { this.sent = JSON.parse(data) }
  close() { this.readyState = 3; this.onclose?.() }
}
const fixture = {
  window: {addEventListener}, document: {addEventListener, getElementById:()=>null},
  URL, WebSocket: Socket, currentToken:'fixture', isSupabaseBackend:true,
  backendConfig:{SUPABASE_URL:'https://example.invalid',SUPABASE_ANON_KEY:'fixture'},
  supportActiveUserId:null, loadSupportThreads(){}, currentView:'overview',
  loadDashboardData(){refreshes++}, realtimePollingInterval:null,
  revenueBackupInterval:null, supportPollingInterval:null,
  clearInterval(){}, setInterval(){return 1},
  setTimeout(cb,ms){timers.set(cb,ms);return cb},clearTimeout(id){timers.delete(id)}
}
vm.runInNewContext(snippet('let adminSupportWs = null', 'let supportMessagesCache')+
  snippet('function initAdminSupportWebSocket()', 'function updateSupportUnreadCounters('), fixture)
function fire(ms) {
  const cb = [...timers.keys()].find(key=>timers.get(key)===ms)
  assert.ok(cb);timers.delete(cb);cb()
}
fixture.initAdminSupportWebSocket()
sockets[0].onopen()
assert.deepEqual(sockets[0].sent.payload.config.postgres_changes.map(row=>row.table),
  ['support_messages','support_threads','subscription_plans','promotions','realtime_signals'])
assert.equal(sockets[0].sent.payload.config.postgres_changes.at(-1).filter,'scope=eq.admin')
const change = {data:JSON.stringify({event:'postgres_changes',payload:{data:{table:'subscription_plans'}}})}
await sockets[0].onmessage(change)
await sockets[0].onmessage(change)
assert.equal(timers.size,1)
fire(250)
assert.equal(refreshes,1)
const signal = scope => ({data:JSON.stringify({event:'postgres_changes',
  payload:{data:{table:'realtime_signals', record:{scope}}}})})
await sockets[0].onmessage(signal('profile'))
assert.equal(timers.size,0)
fixture.currentView='house'
fixture.loadHouseCatalog=()=>refreshes++
await sockets[0].onmessage(signal('admin'))
fire(250)
assert.equal(refreshes,2)
fixture.document.activeElement={matches:()=>true}
await sockets[0].onmessage(signal('admin'))
fire(250)
assert.equal(refreshes,2)
fixture.document.activeElement={matches:()=>false}
const sectionCounts = {reports:0, ai:0, settings:0, security:0, contest:0, promos:0}
fixture.loadReports=()=>sectionCounts.reports++
fixture.loadRagKnowledge=()=>sectionCounts.ai++
fixture.loadAiAnalytics=()=>sectionCounts.ai++
fixture.loadSettings=()=>sectionCounts.settings++
fixture.loadSecurityEvents=()=>sectionCounts.security++
fixture.loadContestSettings=()=>sectionCounts.contest++
fixture.loadPromoCodes=()=>sectionCounts.promos++
fixture.loadPromoAuditLogs=()=>sectionCounts.promos++
for (const view of ['reports','ai','settings','promos']) {
  fixture.currentView = view
  await sockets[0].onmessage(signal('admin'))
  fire(250)
}
assert.equal(sectionCounts.reports, 1)
assert.equal(sectionCounts.ai, 2)
assert.equal(sectionCounts.settings, 1)
assert.equal(sectionCounts.security, 1)
assert.equal(sectionCounts.contest, 1)
assert.equal(sectionCounts.promos, 2)
// Active input editing blocks overwriting drafts in ai/settings/promos
fixture.document.activeElement={matches:()=>true}
for (const view of ['ai','settings','promos']) {
  fixture.currentView = view
  await sockets[0].onmessage(signal('admin'))
  fire(250)
}
assert.equal(sectionCounts.ai, 2)
assert.equal(sectionCounts.settings, 1)
assert.equal(sectionCounts.promos, 2)
fixture.document.activeElement={matches:()=>false}
sockets[0].close()
fire(1500)
sockets[1].onopen()
await sockets[1].onmessage({data:JSON.stringify({event:'phx_error'})})
fire(2400)
listeners.online()
assert.equal(sockets.length,3)
fixture.currentToken=''
fixture.stopAdminRealtime()
listeners.online()
assert.equal(timers.size,0)
assert.equal(sockets.length,3)
assert.equal(sockets[2].readyState,3)
console.log('Realtime refresh, backoff and logout passed with local sockets')
