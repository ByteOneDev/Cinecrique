import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig({
  base: "./",
  build: {
    // macOS 13.0 embeds WebKit 16.0: keep the syntax it can parse.
    target: ["es2022", "safari16"],
    cssTarget: ["safari16"],
    outDir: "web-dist",
    emptyOutDir: true,
  },
  optimizeDeps: {
    include: ["react", "react-dom/client"],
  },
  server: {
    host: "0.0.0.0",
    allowedHosts: ["terminal.local"],
    warmup: {
      clientFiles: ["./source/web/main.jsx"],
    },
  },
  plugins: [react()],
});
