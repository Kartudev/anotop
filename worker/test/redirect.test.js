// Worker anotop-redirect (redirect/index.js): no debe ser una redirección abierta.
import { describe, it, expect } from "vitest";
import redirect from "../../redirect/index.js";

const go = (url) => redirect.fetch(new Request(url));

describe("redirección anotop.app -> jugar.anotop.app", () => {
  it("conserva ruta y query", async () => {
    const res = await go("https://anotop.app/privacidad.html?a=1");
    expect(res.status).toBe(301);
    expect(res.headers.get("location")).toBe("https://jugar.anotop.app/privacidad.html?a=1");
  });

  it("siempre al mismo host, aunque la ruta empiece por // o \\\\", async () => {
    for (const path of ["//evil.example/x", "///evil.example", "/%2F%2Fevil.example", "/\\\\evil.example", "/@evil.example"]) {
      const loc = (await go("https://www.anotop.app" + path)).headers.get("location");
      const u = new URL(loc);
      expect(u.host).toBe("jugar.anotop.app");
      expect(loc.startsWith("https://jugar.anotop.app/")).toBe(true);
      expect(loc.slice("https://jugar.anotop.app".length)).not.toMatch(/^\/\//);
    }
  });
});
