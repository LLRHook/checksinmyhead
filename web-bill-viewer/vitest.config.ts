import path from "node:path";
import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    globals: true,
    environment: "node",
  },
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
      linkylib: path.resolve(__dirname, "node_modules/linkylib/src/index.ts"),
    },
  },
});
