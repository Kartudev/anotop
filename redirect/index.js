// anotop.app y www -> jugar.anotop.app, conservando ruta y query.
// El host de destino es fijo (no es una redirección abierta). Las barras del
// principio se reducen a una: «//evil.example» llegaría a jugar.anotop.app como
// ruta, pero así ninguna redirección posterior la puede leer como otro host.
const TARGET = "https://jugar.anotop.app";

export default {
  fetch(request) {
    const url = new URL(request.url);
    const path = "/" + url.pathname.replace(/^\/+/, "");
    return new Response(null, {
      status: 301,
      headers: {
        location: `${TARGET}${path}${url.search}`,
        "strict-transport-security": "max-age=31536000",
        "cache-control": "public, max-age=3600",
      },
    });
  },
};
