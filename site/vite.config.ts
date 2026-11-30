import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { defineConfig, runnerImport, type Plugin } from "vite-plus";
import solid from "@solidjs/vite-plugin";
import { highlight } from "./highlight";

// Use the library source in this repository, so the site always matches main.
const alias = {
  "@nakanoaas/uuid58": fileURLToPath(
    new URL("../js/src/index.ts", import.meta.url),
  ),
};

/** The spec's version, from the "*Version:* x.y.z" line of its source. */
function specVersion(): string {
  const source = fileURLToPath(new URL("../spec/Spec.lean", import.meta.url));
  const version = /\*Version:\*\s*(\S+)/.exec(
    readFileSync(source, "utf8"),
  )?.[1];
  if (!version) throw new Error("No version in spec/Spec.lean");
  return version;
}

const define = { __SPEC_VERSION__: JSON.stringify(specVersion()) };

/**
 * Prerenders the app into index.html at build time, so the static content
 * shows without JavaScript. The client entry then hydrates it.
 */
function prerender(): Plugin {
  return {
    name: "uuid58:prerender",
    apply: "build",
    async transformIndexHtml(html, ctx) {
      if (ctx.path !== "/index.html") return;
      const { module } = await runnerImport<typeof import("./prerender.tsx")>(
        fileURLToPath(new URL("./prerender.tsx", import.meta.url)),
        {
          configFile: false,
          logLevel: "warn",
          define,
          plugins: [solid({ ssr: true }), highlight()],
          resolve: { alias },
        },
      );
      const { html: app, head } = module.prerender();
      const marker = '<div id="app"></div>';
      if (!html.includes(marker)) throw new Error(`Missing ${marker}`);
      return html
        .replace(marker, () => `<div id="app">${app}</div>`)
        .replace("</head>", () => `${head}</head>`);
    },
  };
}

export default defineConfig({
  plugins: [solid({ ssr: true }), highlight(), prerender()],
  base: "/uuid58/",
  // Only the version string reaches the client, not the whole spec.
  define,
  resolve: { alias },
  lint: {
    ignorePatterns: ["dist/**"],
    options: { typeAware: true, typeCheck: true },
  },
  fmt: {
    printWidth: 80,
    ignorePatterns: ["dist/**", "pnpm-lock.yaml"],
  },
});
