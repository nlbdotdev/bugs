const { app, BrowserWindow, ipcMain, powerMonitor, screen } = require('electron/main')
const path = require('node:path')

function hostState(window) {
  const display = screen.getDisplayMatching(window.getBounds())
  return {
    engine: `Electron ${process.versions.electron} / Chromium ${process.versions.chrome}`,
    node: process.versions.node,
    v8: process.versions.v8,
    os: `${process.getSystemVersion()} (${process.platform}, ${process.arch})`,
    displayID: display.id,
    displayFrequencyHz: display.displayFrequency,
    displayScaleFactor: display.scaleFactor,
    displayBounds: `${display.bounds.width}x${display.bounds.height}`,
    displayPixelSize: `${display.size.width * display.scaleFactor}x${display.size.height * display.scaleFactor}`,
    onBatteryPower: powerMonitor.isOnBatteryPower(),
    windowFocused: window.isFocused(),
    windowVisible: window.isVisible(),
    windowMinimized: window.isMinimized(),
    windowOccluded: 'not exposed by Electron public API',
    windowFullscreen: window.isFullScreen()
  }
}

app.whenReady().then(() => {
  const window = new BrowserWindow({
    width: 1120,
    height: 780,
    title: 'Electron FPS Test — default Chromium',
    webPreferences: {
      preload: path.join(__dirname, 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false
    }
  })

  ipcMain.handle('host-state', () => hostState(window))
  window.loadFile('index.html')
})

app.on('window-all-closed', () => app.quit())
