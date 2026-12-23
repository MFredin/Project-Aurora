import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import path from 'node:path'

// The Flutter reader app is the root at /Project-Aurora/.
// The portfolio website lives at /Project-Aurora/site/.
export default defineConfig(({ command }) => ({
  base: command === 'build' ? '/Project-Aurora/site/' : '/',
  plugins: [react(), tailwindcss()],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
}))
