import { execSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

const { version } = JSON.parse(readFileSync(new URL("./package.json", import.meta.url), "utf8"));

// Commit du build, suffixé de « -dirty » s'il reste des modifications non commitées.
// Absent si le build tourne hors d'un dépôt git : on affiche alors la seule version.
function commitCourant() {
  try {
    return execSync("git describe --always --dirty", { stdio: ["ignore", "pipe", "ignore"] })
      .toString()
      .trim();
  } catch {
    return null;
  }
}

const commit = commitCourant();

export default defineConfig({
  plugins: [react()],
  define: {
    __APP_VERSION__: JSON.stringify(commit ? `${version} · ${commit}` : version),
  },
});
