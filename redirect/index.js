export default {
  fetch(request) {
    const url = new URL(request.url);
    return Response.redirect(`https://jugar.anotop.app${url.pathname}${url.search}`, 301);
  },
};
