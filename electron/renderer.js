const $ = id => document.getElementById(id)
const rows = object => Object.entries(object).map(([key, value]) => `<tr><td>${key}</td><td>${String(value)}</td></tr>`).join('')

let samples = []
let frameCount = 0
let windowStart = performance.now()
let lastFrame = 0
let intervalMin = Infinity
let intervalMax = 0
const testStart = windowStart

async function updateState() {
  $('runtime').innerHTML = rows({
    visibilityState: document.visibilityState,
    documentHasFocus: document.hasFocus(),
    pageFullscreen: Boolean(document.fullscreenElement),
    userAgent: navigator.userAgent,
    platform: navigator.platform,
    devicePixelRatio,
    viewportCSSPixels: `${innerWidth}x${innerHeight}`,
    elapsedSeconds: ((performance.now() - testStart) / 1000).toFixed(1)
  })
  $('host').innerHTML = rows(await window.electronTest.hostState())
}

function reset() {
  samples = []
  frameCount = 0
  windowStart = performance.now()
  intervalMin = Infinity
  intervalMax = 0
  $('min').textContent = $('avg').textContent = $('max').textContent = '—'
  $('samples').textContent = '0'
}

function frame(now) {
  if (lastFrame) {
    const interval = now - lastFrame
    intervalMin = Math.min(intervalMin, interval)
    intervalMax = Math.max(intervalMax, interval)
  }
  lastFrame = now
  frameCount++

  const travel = Math.max(1, $('stage').clientWidth - 74)
  const phase = (now % 2400) / 2400
  $('orb').style.transform = `translateX(${(0.5 - 0.5 * Math.cos(phase * Math.PI * 2)) * travel}px)`

  const elapsed = now - windowStart
  if (elapsed >= 1000) {
    const fps = frameCount * 1000 / elapsed
    samples.push(fps)
    if (samples.length > 600) samples.shift()
    $('fps').textContent = fps.toFixed(1)
    $('min').textContent = Math.min(...samples).toFixed(1)
    $('max').textContent = Math.max(...samples).toFixed(1)
    $('avg').textContent = (samples.reduce((a, b) => a + b, 0) / samples.length).toFixed(1)
    $('samples').textContent = samples.length
    $('intervals').textContent = `${intervalMin.toFixed(2)} / ${intervalMax.toFixed(2)}`
    frameCount = 0
    windowStart = now
  }
  requestAnimationFrame(frame)
}

$('reset').addEventListener('click', reset)
addEventListener('focus', updateState)
addEventListener('blur', updateState)
addEventListener('resize', updateState)
document.addEventListener('visibilitychange', updateState)
setInterval(updateState, 500)
updateState()
requestAnimationFrame(frame)

