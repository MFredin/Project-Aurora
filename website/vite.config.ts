import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import path from 'node:path'

// Website is the root of the GitHub Pages site at /Project-Aurora/.
// The Flutter web app (when it builds) lives at /Project-Aurora/app/.
export default defineConfig(({ command }) => ({
  base: command === 'build' ? '/Project-Aurora/' : '/',
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
}))
