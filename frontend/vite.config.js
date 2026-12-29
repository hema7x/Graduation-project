import process from 'node:process'
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

const backend = process.env.BACKEND_URL ?? 'http://localhost:8088'

export default defineConfig({
  plugins: [react(), tailwindcss()],
  server: {
    proxy: Object.fromEntries(['/api', '/uploads'].map((path) => [path, {
      target: backend,
      changeOrigin: true,
      configure: (proxy) => {
        proxy.on('proxyReq', (req) => req.removeHeader('origin'))
        proxy.on('proxyRes', (res) => { delete res.headers['www-authenticate'] })
      },
    }])),
  },
})
