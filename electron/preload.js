const { contextBridge, ipcRenderer } = require('electron/renderer')

contextBridge.exposeInMainWorld('electronTest', {
  hostState: () => ipcRenderer.invoke('host-state')
})

